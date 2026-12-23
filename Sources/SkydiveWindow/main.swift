import AppKit
import DesktopAccount
import DesktopLink

/// The same program runs twice: as the app, and in the agent's login session as the relay that the app talks to.
/// So the Accessibility permission, which macOS gives to a program, has to be given only once.
if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--relay", let owner = uid_t(CommandLine.arguments[2]) {
    try InputRelay(path: Installation.relaySocket, ownerID: owner).run()
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    // The app holds its delegate weakly.
    withExtendedLifetime(delegate) { app.run() }
}
