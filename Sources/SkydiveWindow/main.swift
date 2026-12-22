import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.regular)
    // The app holds its delegate weakly.
    withExtendedLifetime(delegate) { app.run() }
}
