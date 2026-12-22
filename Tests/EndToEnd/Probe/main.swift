import AppKit
let how = CommandLine.arguments.dropFirst().first ?? "opened"
let out = FileHandle(forWritingAtPath: "/tmp/probe.log") ?? .standardError
_ = try? out.seekToEnd()
func say(_ s: String) { out.write(Data("PROBE \(how): \(s)\n".utf8)) }
MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    for n in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
        NotificationCenter.default.addObserver(forName: n, object: nil, queue: nil) { say($0.name.rawValue) }
    }
    NSEvent.addLocalMonitorForEvents(matching: .appKitDefined) { say("appKit \($0.subtype.rawValue)"); return $0 }
    let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 640, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
    @MainActor func state(_ s: String) { say("\(s): active=\(app.isActive) key=\(window.isKeyWindow) front=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "-")") }
    say("session \(CGSessionCopyCurrentDictionary() as Any)")
    Task { @MainActor in
        window.makeKeyAndOrderFront(nil)
        app.activate()
        try await Task.sleep(for: .seconds(2)); state("activate")
        for type in [CGEventType.leftMouseDown, .leftMouseUp] {
            CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: CGPoint(x: 400, y: NSScreen.screens[0].frame.height - 300), mouseButton: .left)?.post(tap: .cghidEventTap)
        }
        try await Task.sleep(for: .seconds(2)); state("click")
        app.activate(ignoringOtherApps: true)
        try await Task.sleep(for: .seconds(2)); state("ignoring")
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        try await Task.sleep(for: .seconds(2)); state("running app")
        exit(0)
    }
    app.run()
}
