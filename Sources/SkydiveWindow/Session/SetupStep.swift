import AppKit
import ApplicationServices
import DesktopAccount
import DesktopLink

/// What has to be in place before the desktop can start, in this order.
enum SetupStep: CaseIterable, Identifiable {
    case moveToApplications
    case createAccount
    case allowControl
    case turnOnScreenSharing

    var id: Self { self }

    @MainActor
    var isDone: Bool {
        switch self {
        case .moveToApplications: Installation.isInPlace
        case .createAccount: AccountSetup.isDone
        case .allowControl: AXIsProcessTrusted()
        case .turnOnScreenSharing: ScreenConnection.isOffered
        }
    }

    /// Does the step, or opens the place where only the person can.
    @MainActor
    func perform() throws {
        switch self {
        case .moveToApplications:
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        case .createAccount:
            try AccountSetup.create(prompt: L("Skydive Window creates an account for the agent. It can only be used from this Mac."))
        case .allowControl:
            // Adds the app to the list, where the person switches it on.
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        case .turnOnScreenSharing:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Sharing-Settings.extension?Services_ScreenSharing")!)
        }
    }
}
