import AppKit
let how = CommandLine.arguments[1]
func say(_ s: String) { print("PROBE \(how): \(s)"); fflush(stdout) }
final class Guest: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { how == "hittest" ? nil : super.hitTest(point) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { say("GUEST got the click") }
}
final class Window: NSWindow {
    override func sendEvent(_ event: NSEvent) {
        guard [.leftMouseDown, .leftMouseUp].contains(event.type), how != "hittest", how != "ignoring" else { return super.sendEvent(event) }
        guard event.type == .leftMouseDown else { return }
        if how == "activate" { NSApp.activate() }
        if how == "force" { NSApp.activate(ignoringOtherApps: true) }
        makeKeyAndOrderFront(nil)
    }
}
MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let window = Window(contentRect: NSRect(x: 100, y: 100, width: 640, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
    window.contentView?.addSubview(Guest(frame: NSRect(x: 0, y: 0, width: 640, height: 400)))
    @MainActor func state(_ s: String) { say("\(s): active=\(app.isActive) key=\(window.isKeyWindow) front=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "-")") }
    Task { @MainActor in
        window.makeKeyAndOrderFront(nil)
        if how == "ignoring" { app.activate(ignoringOtherApps: true) } else { app.activate() }
        try await Task.sleep(for: .seconds(1)); state("start")
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: CGPoint(x: 400, y: NSScreen.screens[0].frame.height - 300), mouseButton: .left)?.post(tap: .cghidEventTap)
        }
        try await Task.sleep(for: .seconds(1)); state("click")
        exit(0)
    }
    app.run()
}
