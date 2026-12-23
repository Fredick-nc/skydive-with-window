// Temporary: does the pointer of the agent's session stay where the agent puts it?
// pointer app | pointer run plain|again|remote
import AppKit
setvbuf(stdout, nil, _IOLBF, 0)
let a = CommandLine.arguments
func say(_ s: String) { print(String(format: "%.3f ", ProcessInfo.processInfo.systemUptime) + s) }
func at() -> String { let p = CGEvent(source: nil)!.location; return "\(Int(p.x)),\(Int(p.y))" }

final class Page: NSView {
    override var isFlipped: Bool { true }
    override func updateTrackingAreas() { trackingAreas.forEach(removeTrackingArea); addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)) }
    var moves = 0
    func note(_ n: String, _ e: NSEvent) { if moves > 0, n != "moved" { say("   app: \(moves) moves"); moves = 0 }; let p = e.locationInWindow; say("   app: \(n) at \(Int(p.x + 300)),\(Int(300 + 400 - p.y)) mouse \(at())") }
    override func mouseEntered(with e: NSEvent) { note("entered", e) }
    override func mouseExited(with e: NSEvent) { note("EXITED", e) }
    override func mouseMoved(with e: NSEvent) { moves += 1 }
    override func mouseDown(with e: NSEvent) { note("down", e) }
    override func mouseUp(with e: NSEvent) { note("up", e) }
    override func mouseDragged(with e: NSEvent) { moves += 1 }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
}
final class Menu: NSObject, NSMenuDelegate {
    @objc func chosen(_ i: NSMenuItem) { say("   app: CHOSE \(i.title)") }
    func menuWillOpen(_ m: NSMenu) { say("   app: menu opens") }
    func menuDidClose(_ m: NSMenu) { say("   app: menu closes") }
    func menu(_ m: NSMenu, willHighlight i: NSMenuItem?) { say("   app: highlights \(i?.title ?? "nothing")") }
}

if a[1] == "app" {
    let app = NSApplication.shared; app.setActivationPolicy(.regular)
    let menu = Menu(), bar = NSMenu(), first = NSMenuItem(), items = NSMenu()
    for t in ["One", "Two", "Three", "Four"] { items.addItem(withTitle: t, action: #selector(Menu.chosen), keyEquivalent: "").target = menu }
    items.delegate = menu; first.submenu = items; bar.addItem(first); app.mainMenu = bar
    let w = NSWindow(contentRect: NSRect(x: 300, y: NSScreen.main!.frame.height - 700, width: 900, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
    w.contentView = Page(); w.acceptsMouseMovedEvents = true; w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
    Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { _ in
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").forEach { say("   app: SETTINGS opened"); $0.forceTerminate() }
        if !app.isActive { app.activate(ignoringOtherApps: true) }
    }
    withExtendedLifetime(menu) { app.run() }
}
if a[1] == "cover" { // something else than the Apple menu under the corner
    let app = NSApplication.shared; app.setActivationPolicy(.accessory)
    let w = NSPanel(contentRect: NSRect(x: 0, y: NSScreen.main!.frame.height - 16, width: 13, height: 16), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    w.level = .screenSaver; w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]; w.isOpaque = false; w.backgroundColor = NSColor.black.withAlphaComponent(0.01); w.ignoresMouseEvents = false; w.hidesOnDeactivate = false
    w.orderFrontRegardless(); app.run()
}
let mode = a[2], count = Int(a[3])!, udp = socket(AF_INET, SOCK_DGRAM, 0)
var client = sockaddr_in(); client.sin_family = sa_family_t(AF_INET); client.sin_port = in_port_t(5999).bigEndian; client.sin_addr.s_addr = inet_addr("127.0.0.1")
func tell(_ s: String) { _ = withUnsafePointer(to: &client) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(udp, s, s.utf8.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } } }
typealias Legacy = @convention(c) (CGPoint, UInt32, UInt32, UInt32) -> Int32
let legacy = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGPostMouseEvent").map { unsafeBitCast($0, to: Legacy.self) }
var isHeld = false
func post(_ t: CGEventType, _ p: CGPoint) {
    if t == .leftMouseDown { isHeld = true }; if t == .leftMouseUp { isHeld = false }
    if mode == "screen" { tell("\(Int(p.x)) \(Int(p.y)) \(isHeld ? 1 : 0)"); return }
    if mode == "legacy" { _ = legacy?(p, 1, 1, isHeld ? 1 : 0); return }
    let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)
    // What the agent itself does. Here nobody hands it over, so it also moves the person's pointer.
    if mode.hasPrefix("both") { e?.post(tap: .cghidEventTap); usleep(1500) }
    e?.post(tap: mode == "annotated" ? .cgAnnotatedSessionEventTap : .cgSessionEventTap)
    if mode.hasSuffix("again"), t != .mouseMoved, t != .leftMouseDragged {
        CGEvent(mouseEventSource: nil, mouseType: isHeld ? .leftMouseDragged : .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cgSessionEventTap)
    }
}
func move(_ from: CGPoint, _ to: CGPoint, _ n: Int = 12) { for i in 1...n { let k = Double(i) / Double(n); post(.mouseMoved, CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)); usleep(16_000) } }
func click(_ p: CGPoint) { post(.leftMouseDown, p); usleep(50_000); post(.leftMouseUp, p) }
let start = CGPoint(x: 700, y: 500), title = CGPoint(x: 66, y: 12), item = CGPoint(x: 80, y: 64)
if mode.hasPrefix("free") { say("dissociated: \(CGAssociateMouseAndMouseCursorPosition(0).rawValue)") }
say("=== \(mode), starts at \(at())")
if mode == "legacy", legacy == nil { say("not there"); exit(0) }
var after: [String] = []
for n in 1...count {
    move(CGPoint(x: 800, y: 600), start); click(start); usleep(200_000); after.append(at())
    move(start, title); say("try \(n)"); click(title); usleep(400_000); move(title, item, 6); usleep(150_000); if n % 5 == 0 { tell("save \(mode)-\(n)") }; usleep(100_000); say("   clicks the item"); click(item); usleep(900_000)
    for down in [true, false] { CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: down)?.post(tap: .cgSessionEventTap) }; usleep(200_000)
}
say("after a click: \(after)")
