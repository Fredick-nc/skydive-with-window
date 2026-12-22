import AppKit
import DesktopCore

/// The desktop's commands, shown both in the menu bar extra and in the app's main menu.
/// Rebuilt on every opening, so titles and availability always match the current phase.
@MainActor
final class DesktopMenu: NSObject, NSMenuDelegate {
    private let session: DesktopSession
    private let window: DesktopWindowController

    init(session: DesktopSession, window: DesktopWindowController) {
        self.session = session
        self.window = window
    }

    func makeMenu(title: String = "") -> NSMenu {
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        menu.delegate = self
        return menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let isRunning = session.phase == .running
        let microphone = item(L("Microphone"), #selector(toggleMicrophone), enabled: session.canChangeMicrophone)
        microphone.state = session.microphone ? .on : .off
        let control = item(window.inputMode == .controlling ? L("Hand Back") : L("Take Control"), #selector(toggleControl), enabled: isRunning)
        control.keyEquivalent = DesktopWindow.controlShortcut.key
        control.keyEquivalentModifierMask = DesktopWindow.controlShortcut.modifiers
        microphone.toolTip = L("Can be changed after shutting the desktop down from its Apple menu.")
        menu.items = [
            item(status, nil, enabled: false),
            .separator(),
            item(L("Show Window"), #selector(showWindow)),
            control,
            item(L("Open Shared Folder"), #selector(openSharedFolder), enabled: session.phase != .notCreated),
            .separator(),
            item(L("First-Time Setup…"), #selector(showSetupGuide)),
            microphone,
            item(L("Turn Off by Force…"), #selector(forceOff), enabled: isRunning),
            .separator(),
            item(L("Quit"), #selector(quit)),
        ]
    }

    private var status: String {
        switch session.phase {
        case .notCreated: L("No desktop yet")
        case .creating: L("Creating the desktop")
        case .off: L("The desktop is off")
        case .starting: L("Starting the desktop…")
        case .running: window.inputMode == .controlling ? L("Running, you are in control") : L("Running on its own")
        case .suspending: L("Saving the desktop…")
        case .failed: L("Something went wrong")
        }
    }

    private func item(_ title: String, _ action: Selector?, enabled: Bool = true) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.isEnabled = enabled
        return item
    }

    // MARK: Actions

    @objc private func showWindow() { window.show() }

    @objc private func toggleControl() { window.toggleControl() }

    @objc private func openSharedFolder() { NSWorkspace.shared.open(session.sharedFolder.url) }

    @objc private func showSetupGuide() { Dialogs.showSetupGuide() }

    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func forceOff() {
        guard Dialogs.confirmForceOff() else { return }
        Task { await session.forceOff() }
    }

    @objc private func toggleMicrophone() {
        do { try session.setMicrophone(!session.microphone) } catch { NSApp.presentError(error) }
    }
}
