import AppKit
// stage wallpaper FILE | window | place X Y W H | editor plan|mine | act plan|mine
let a = CommandLine.arguments
func post(_ e: CGEvent?) { e?.post(tap: .cghidEventTap) }
func glide(_ to: CGPoint, _ s: Double, _ t: CGEventType = .mouseMoved) {
    let from = CGEvent(source: nil)!.location, n = Int(s * 60)
    for i in 1...max(n, 1) { let k = Double(i) / Double(max(n, 1)), e = k * k * (3 - 2 * k)
        post(CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: CGPoint(x: from.x + (to.x - from.x) * e, y: from.y + (to.y - from.y) * e - sin(k * .pi) * 24), mouseButton: .left)); usleep(16_000) }
}
func click(_ p: CGPoint) { for t in [CGEventType.leftMouseDown, .leftMouseUp] { post(CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)); usleep(70_000) } }
func type(_ s: String, _ d: UInt32) { for c in s { for down in [true, false] { let e = CGEvent(keyboardEventSource: nil, virtualKey: c == "\n" ? 36 : 0, keyDown: down); if c != "\n" { e?.keyboardSetUnicodeString(stringLength: String(c).utf16.count, unicodeString: Array(String(c).utf16)) }; post(e); usleep(9_000) }; usleep(d) } }
func appWindow() -> (Int, CGRect)? {
    (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []).first { $0[kCGWindowOwnerName as String] as? String == "Skydive Window" && $0[kCGWindowLayer as String] as? Int == 0 }.map { ($0[kCGWindowNumber as String] as! Int, CGRect(dictionaryRepresentation: $0[kCGWindowBounds as String] as! CFDictionary)!) }
}
/// The arrow everywhere, so that both pointers are easy to follow.
final class Page: NSTextView { override func resetCursorRects() { addCursorRect(bounds, cursor: .arrow) }; override func cursorUpdate(with e: NSEvent) { NSCursor.arrow.set() }; override func mouseMoved(with e: NSEvent) { NSCursor.arrow.set() } }
func enlargeCursor(_ k: Float) {
    let lib = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW)
    typealias Main = @convention(c) () -> Int32; typealias Set = @convention(c) (Int32, Float) -> Int32
    guard let m = dlsym(lib, "SLSMainConnectionID"), let c = dlsym(lib, "SLSSetCursorScale") else { print("no cursor scale"); return }
    print("cursor", unsafeBitCast(c, to: Set.self)(unsafeBitCast(m, to: Main.self)(), k))
}
func editor(_ mine: Bool) {
    let app = NSApplication.shared; app.setActivationPolicy(.regular); let h = NSScreen.main!.frame.height
    let size = mine ? NSSize(width: 640, height: 760) : NSSize(width: 860, height: 640), at = mine ? NSPoint(x: 60, y: h - 110 - 760) : NSPoint(x: 420, y: h - 160 - 640)
    let w = NSWindow(contentRect: NSRect(origin: at, size: size), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    w.title = mine ? "我的周报" : "京都三日行程"
    let v = NSView(frame: NSRect(origin: .zero, size: size)); v.wantsLayer = true; v.layer?.backgroundColor = NSColor.textBackgroundColor.cgColor; w.contentView = v
    let head = NSTextField(labelWithString: mine ? "本周总结" : "京都三日行程"); head.font = .boldSystemFont(ofSize: mine ? 30 : 38); head.frame = NSRect(x: 34, y: size.height - 80, width: 600, height: 50); v.addSubview(head)
    if !mine { for (i, t) in ["伏见稻荷大社(清晨人少)", "清水寺 → 二年坂", "锦市场午餐", "岚山竹林,傍晚"].enumerated() {
        let b = NSButton(checkboxWithTitle: "  " + t, target: nil, action: nil); b.font = .systemFont(ofSize: 26); b.frame = NSRect(x: 34, y: size.height - 150 - CGFloat(i) * 58, width: 700, height: 40); b.controlSize = .large; v.addSubview(b) } }
    let tv = Page(frame: NSRect(x: 28, y: 20, width: size.width - 56, height: mine ? size.height - 120 : 190)); tv.font = .systemFont(ofSize: mine ? 22 : 26); tv.isRichText = false; tv.drawsBackground = false; v.addSubview(tv)
    w.makeKeyAndOrderFront(nil); w.makeFirstResponder(tv); app.activate(ignoringOtherApps: true); app.run()
}
switch a[1] {
case "wallpaper": try? NSWorkspace.shared.setDesktopImageURL(URL(fileURLWithPath: a[2]), for: NSScreen.main!, options: [:]); RunLoop.main.run(until: Date(timeIntervalSinceNow: 2))
case "cursor": _ = NSApplication.shared; enlargeCursor(Float(a[2])!); RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
case "window": print(appWindow()?.0 ?? 0)
case "place":
    let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "io.github.fredick-nc.skydive-window").first!.processIdentifier
    var ws: CFTypeRef?; AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &ws); let w = (ws as! [AXUIElement])[0]
    var p = CGPoint(x: Double(a[2])!, y: Double(a[3])!), s = CGSize(width: Double(a[4])!, height: Double(a[4])! * 9 / 16 + 52)
    AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &p)!); AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &s)!)
case "editor": editor(a[2] == "mine")
case "act":
    if a[2] == "control" { // the person takes over for a moment
        let r = appWindow()!.1; let at = { (x: Double, y: Double) in CGPoint(x: r.minX + 4 + (r.width - 8) * x / 1920, y: r.maxY - 4 - (r.width - 8) * 9 / 16 + (r.width - 8) * y / 1920) }
        glide(at(1250, 820), 1); usleep(400_000)
        for n in 1...2 { for t in [CGEventType.leftMouseDown, .leftMouseUp] { let e = CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: at(1250, 820), mouseButton: .left); e?.setIntegerValueField(.mouseEventClickState, value: Int64(n)); post(e); usleep(50_000) } }
        usleep(900_000); glide(at(980, 700), 0.8); click(at(980, 700)); type("\n我来补一条:记得带伞", 110_000); usleep(500_000)
        glide(CGPoint(x: 380, y: 520), 1.2); click(CGPoint(x: 380, y: 520)); usleep(500_000); type("5. 确认出行计划 ✓", 80_000); glide(CGPoint(x: 600, y: 700), 0.8)
    } else if a[2] == "mine" {
        glide(CGPoint(x: 300, y: 330), 0.8); click(CGPoint(x: 300, y: 330)); type("1. 完成了登录页改版\n2. 修复 3 个崩溃问题\n", 60_000); glide(CGPoint(x: 560, y: 700), 1); glide(CGPoint(x: 240, y: 760), 0.9); type("3. 下周:上线数据看板\n4. 周五和设计对一遍交互\n", 60_000); glide(CGPoint(x: 640, y: 480), 1.2); glide(CGPoint(x: 380, y: 620), 1)
    } else {
        for i in 0..<4 { let p = CGPoint(x: 466, y: 160 + 130 + Double(i) * 58); glide(p, 0.9); click(p); usleep(250_000) }
        glide(CGPoint(x: 700, y: 660), 0.9); click(CGPoint(x: 700, y: 660)); type("酒店:河原町附近,两晚\n交通:巴士一日券 ×2\n已订:10 月 12 日 14:05 新干线", 90_000); glide(CGPoint(x: 1100, y: 420), 1.2)
    }
default: break
}
