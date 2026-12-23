import AppKit
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let session = DesktopSession()
    private let window: DesktopWindowController
    private let menu: DesktopMenu
    private var firstStart: AnyCancellable?
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    override init() {
        window = DesktopWindowController(session: session)
        menu = DesktopMenu(session: session, window: window)
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make(desktopMenu: menu.makeMenu(title: L("Desktop")))
        statusItem.button?.image = NSImage(systemSymbolName: "macwindow.on.rectangle", accessibilityDescription: "Skydive Window")
        statusItem.menu = menu.makeMenu()
        window.show()
        explainFirstSteps()
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(leaveScreen), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(returnToScreen), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        Task { await session.powerOn() }
    }

    @objc private func leaveScreen() { Task { await session.stepAside() } }
    @objc private func returnToScreen() { Task { await session.comeBack() } }

    /// Once, when the new desktop is there for the first time: it is empty, and Skydive is not signed in yet.
    private func explainFirstSteps() {
        guard !UserDefaults.standard.bool(forKey: "knowsFirstSteps") else { return }
        firstStart = session.$phase.first { $0 == .running }.receive(on: DispatchQueue.main).sink { _ in
            UserDefaults.standard.set(true, forKey: "knowsFirstSteps")
            Dialogs.showFirstSteps()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window.show()
        return false
    }

    /// The agent's programs stay where they are, stopped, and go on when the app is opened again.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task {
            await session.disconnect()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
