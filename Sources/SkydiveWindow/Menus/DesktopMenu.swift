import AppKit
import DesktopAccount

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
        let control = item(window.inputMode == .controlling ? L("Hand Back") : L("Take Control"), #selector(toggleControl), enabled: isRunning)
        control.keyEquivalent = DesktopScreen.controlShortcut.key
        control.keyEquivalentModifierMask = DesktopScreen.controlShortcut.modifiers
        menu.items = [
            item(status, nil, enabled: false),
            .separator(),
            item(L("Show Window"), #selector(showWindow)),
            control,
            item(L("Open Shared Folder"), #selector(openSharedFolder), enabled: AccountSetup.isDone),
            .separator(),
            item(L("First Steps…"), #selector(showFirstSteps)),
            item(L("Turn Off…"), #selector(turnOff), enabled: isRunning),
            item(L("Remove Desktop…"), #selector(removeDesktop), enabled: AccountSetup.isDone && session.phase != .starting),
            .separator(),
            item(L("Quit"), #selector(quit)),
        ]
    }

    private var status: String {
        switch session.phase {
        case .settingUp: L("Not set up yet")
        case .off: L("The desktop is off")
        case .starting: L("Starting the desktop…")
        case .running: window.inputMode == .controlling ? L("Running, you are in control") : L("Running on its own")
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

    @objc private func openSharedFolder() { NSWorkspace.shared.open(Installation.sharedFolder) }

    @objc private func showFirstSteps() { Dialogs.showFirstSteps() }

    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func turnOff() {
        guard Dialogs.confirmTurnOff() else { return }
        Task { await session.turnOff() }
    }

    @objc private func removeDesktop() {
        guard Dialogs.confirmRemoval() else { return }
        Task { await session.removeDesktop() }
    }
}
