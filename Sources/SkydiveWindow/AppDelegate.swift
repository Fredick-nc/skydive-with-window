import AppKit
import Combine
import DesktopCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let session: DesktopSession
    private let window: DesktopWindowController
    private let menu: DesktopMenu
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var phaseObservation: AnyCancellable?

    override init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        session = DesktopSession(
            bundle: DesktopBundle(root: home.appendingPathComponent("Library/Application Support/Skydive Window/Desktop")),
            sharedFolder: SharedFolder(url: home.appendingPathComponent("Skydive Shared")))
        window = DesktopWindowController(session: session)
        menu = DesktopMenu(session: session, window: window)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make(desktopMenu: menu.makeMenu(title: L("Desktop")))
        statusItem.button?.image = NSImage(systemSymbolName: "macwindow.on.rectangle", accessibilityDescription: "Skydive Window")
        statusItem.menu = menu.makeMenu()
        window.show()
        explainSetupAfterCreation()
        if session.phase == .off { Task { await session.powerOn() } }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window.show()
        return false
    }

    /// Quitting suspends the desktop, so the agent's session is there again next time.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        switch session.phase {
        case .running:
            Task { sender.reply(toApplicationShouldTerminate: await suspendBeforeQuitting()) }
            return .terminateLater
        case .creating:
            guard Dialogs.confirmQuitWhileCreating() else { return .terminateCancel }
            Task {
                await session.cancelCreation()
                sender.reply(toApplicationShouldTerminate: true)
            }
            return .terminateLater
        case .suspending:
            // Already quitting. The request that started the saving will finish it.
            return .terminateCancel
        default:
            return .terminateNow
        }
    }

    private func suspendBeforeQuitting() async -> Bool {
        do {
            try await session.suspend()
            return true
        } catch {
            return Dialogs.confirmQuitWithoutSaving(error)
        }
    }

    /// The new desktop starts at macOS's own setup assistant, so this is when the steps are useful.
    private func explainSetupAfterCreation() {
        var wasJustCreated = false
        phaseObservation = session.$phase.receive(on: DispatchQueue.main).sink { phase in
            if case .creating = phase { wasJustCreated = true }
            guard phase == .running, wasJustCreated else { return }
            wasJustCreated = false
            Dialogs.showSetupGuide()
        }
    }
}
