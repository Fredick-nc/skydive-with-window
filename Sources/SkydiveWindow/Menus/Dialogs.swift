import AppKit

/// The few moments that need a decision or an explanation.
@MainActor
enum Dialogs {
    static func showSetupGuide() {
        let steps = [
            L("Double-click the screen to take control, then follow macOS's own setup."),
            L("In Finder, open My Shared Files and run Prepare Skydive. It keeps this desktop awake."),
            L("The script then offers Skydive or Freefall. Install it, sign in and allow the permissions it asks for."),
            L("Give the agent its task, then hand back: switch to any other app and carry on with your work."),
        ]
        let alert = NSAlert()
        alert.messageText = L("Set up Skydive on its desktop")
        alert.informativeText = steps.enumerated().map { "\($0 + 1). \($1)" }.joined(separator: "\n\n")
        run(alert)
    }

    static func confirmForceOff() -> Bool {
        confirm(L("Turn the desktop off by force?"),
                L("Unsaved work on it is lost. If it still responds, use Shut Down in its Apple menu instead."),
                action: L("Turn Off"))
    }

    static func confirmQuitWhileCreating() -> Bool {
        confirm(L("Stop creating the desktop?"), L("What has been downloaded is kept for next time."), action: L("Stop and Quit"))
    }

    static func confirmQuitWithoutSaving(_ error: Error) -> Bool {
        confirm(L("The desktop could not be saved"),
                L("Quitting now turns it off by force. Reason: %@", error.localizedDescription),
                action: L("Turn Off and Quit"))
    }

    private static func confirm(_ message: String, _ details: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = details
        alert.addButton(withTitle: L("Cancel"))
        alert.addButton(withTitle: action).hasDestructiveAction = true
        return run(alert) == .alertSecondButtonReturn
    }

    /// Menu bar commands arrive while another app is in front, and its windows would cover the alert.
    @discardableResult
    private static func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        NSApp.comeForward()
        return alert.runModal()
    }
}
