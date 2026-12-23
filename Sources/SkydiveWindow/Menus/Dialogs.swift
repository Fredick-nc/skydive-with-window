import AppKit

/// The few moments that need a decision or an explanation.
@MainActor
enum Dialogs {
    static func showFirstSteps() {
        let steps = [
            L("Double-click the picture to take control of the agent's desktop."),
            L("Open ChatGPT there and sign in. It is a new account, so it does not know your sign-ins."),
            L("Set up Skydive and allow the permissions it asks for."),
            L("Give it its task, then switch to any other app. That hands control back, and you both carry on."),
        ]
        let alert = NSAlert()
        alert.messageText = L("Get Skydive to work on its desktop")
        alert.informativeText = steps.enumerated().map { "\($0 + 1). \($1)" }.joined(separator: "\n\n")
        run(alert)
    }

    static func confirmTurnOff() -> Bool {
        confirm(L("Turn the agent's desktop off?"), L("Everything open on it is closed, and unsaved work is lost."), action: L("Turn Off"))
    }

    static func confirmRemoval() -> Bool {
        confirm(L("Remove the agent's desktop?"),
                L("The agent's account is deleted with all its files. The shared folder stays. If nothing else needs Screen Sharing, turn it off in System Settings afterwards."),
                action: L("Remove"))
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
