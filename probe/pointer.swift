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
final class Menu: NSObject { @objc func chosen(_ i: NSMenuItem) { say("   app: CHOSE \(i.title)") } }

if a[1] == "app" {
    let app = NSApplication.shared; app.setActivationPolicy(.regular)
    let menu = Menu(), bar = NSMenu(), first = NSMenuItem(), items = NSMenu()
    for t in ["One", "Two", "Three", "Four"] { items.addItem(withTitle: t, action: #selector(Menu.chosen), keyEquivalent: "").target = menu }
    first.submenu = items; bar.addItem(first); app.mainMenu = bar
    let w = NSWindow(contentRect: NSRect(x: 300, y: NSScreen.main!.frame.height - 700, width: 900, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
    w.contentView = Page(); w.acceptsMouseMovedEvents = true; w.makeKeyAndOrderFront(nil); app.activate(ignoringOtherApps: true)
    withExtendedLifetime(menu) { app.run() }
}
let mode = a[2], udp = socket(AF_INET, SOCK_DGRAM, 0)
var client = sockaddr_in(); client.sin_family = sa_family_t(AF_INET); client.sin_port = in_port_t(5999).bigEndian; client.sin_addr.s_addr = inet_addr("127.0.0.1")
func tell(_ s: String) { _ = withUnsafePointer(to: &client) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(udp, s, s.utf8.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } } }
func post(_ t: CGEventType, _ p: CGPoint) {
    CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cgSessionEventTap)
    if mode == "remote", t == .mouseMoved || t == .leftMouseUp { tell("\(Int(p.x)) \(Int(p.y))") }
    if mode == "again", t == .leftMouseUp { CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cgSessionEventTap) }
}
func move(_ from: CGPoint, _ to: CGPoint, _ t: CGEventType = .mouseMoved) { for i in 1...20 { let k = Double(i) / 20; post(t, CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)); usleep(16_000) } }
func click(_ p: CGPoint) { post(.leftMouseDown, p); say("down \(at())"); usleep(60_000); say("held \(at())"); post(.leftMouseUp, p); for ms in [0, 20, 100, 400] as [UInt32] { usleep(ms * 1000); say("up +\(ms) \(at())") } }
let p1 = CGPoint(x: 400, y: 420), p2 = CGPoint(x: 1000, y: 500), title = CGPoint(x: 66, y: 12), item = CGPoint(x: 80, y: 64)
say("=== \(mode), starts at \(at())")
move(CGPoint(x: 900, y: 600), p1); usleep(300_000); say("moved to 400,420: \(at())"); sleep(1); say("a second later: \(at())")
click(p1); tell("save \(mode)-clicked"); usleep(300_000)
move(p1, p2); usleep(300_000); say("moved to 1000,500: \(at())")
say("--- drag to 600,450"); post(.leftMouseDown, p2); move(p2, CGPoint(x: 600, y: 450), .leftMouseDragged); say("dragged \(at())"); post(.leftMouseUp, CGPoint(x: 600, y: 450)); usleep(300_000); say("dropped \(at())")
say("--- menu"); move(CGPoint(x: 600, y: 450), title); click(title); usleep(500_000); say("menu open? \(at())"); tell("save \(mode)-menu"); usleep(300_000)
move(title, item); usleep(300_000); tell("save \(mode)-item"); usleep(300_000); click(item); usleep(500_000)
