import AppKit

extension NSApplication {
    /// For commands given in the menu bar. macOS declines the newer `activate()` while another app is in front.
    func comeForward() { activate(ignoringOtherApps: true) }
}
