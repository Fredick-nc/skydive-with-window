// Temporary: when does the agent's pointer still jump to the corner?
// jump watch | jump run click|type|process COUNT
import AppKit
setvbuf(stdout, nil, _IOLBF, 0)
let a = CommandLine.arguments
func say(_ s: String) { print(String(format: "%.3f ", ProcessInfo.processInfo.systemUptime) + s) }
func at() -> CGPoint { CGEvent(source: nil)!.location }
func text(_ p: CGPoint) -> String { "\(Int(p.x)),\(Int(p.y))" }
var ring: [String] = [], more = 0, reports = 0
func note(_ s: String) {
    let line = String(format: "%.3f ", ProcessInfo.processInfo.systemUptime) + s
    if more > 0 { print(line); more -= 1 } else { ring.append(line); if ring.count > 24 { ring.removeFirst() } }
}
var last = CGPoint.zero
func look() {
    let now = at(); guard now != last else { return }
    note("   location \(text(last)) -> \(text(now))"); last = now
    if now.x <= 10, now.y <= 10, more == 0, reports < 12 { reports += 1; print("*** jump \(reports)"); ring.forEach { print($0) }; ring = []; more = 14 }
}
if a[1] == "watch" {
    let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly, eventsOfInterest: CGEventMask.max, callback: { _, type, e, _ in
        note("   tap: type \(type.rawValue) at \(text(e.location)) key \(e.getIntegerValueField(.keyboardEventKeycode)) pid \(e.getIntegerValueField(.eventSourceUnixProcessID)) uid \(e.getIntegerValueField(.eventSourceUserID)) now \(text(at()))")
        look(); return Unmanaged.passUnretained(e)
    }, userInfo: nil)
    guard let tap else { say("no tap"); exit(1) }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    Timer.scheduledTimer(withTimeInterval: 0.002, repeats: true) { _ in look() }
    RunLoop.main.run()
}
func post(_ e: CGEvent?) { e?.post(tap: .cghidEventTap); usleep(30_000) }
func mouse(_ t: CGEventType, _ p: CGPoint) { post(CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)) }
if a[1] == "where" { print(text(at())); exit(0) }
let phase = a[2], count = Int(a[3])!
var jumps: [String: Int] = [:], back = 0
for n in 0..<count {
    let p = CGPoint(x: 340 + n * 37 % 400, y: 350 + n * 23 % 110)
    var moment: String?
    func look(_ step: String) { let now = at(); if moment == nil, abs(now.x - p.x) > 1 || abs(now.y - p.y) > 1 { moment = "\(step) \(text(now))"; say("\(phase) \(n): after \(step) at \(text(now)) instead of \(text(p))") } }
    mouse(.mouseMoved, p); usleep(60_000); look("move")
    mouse(.leftMouseDown, p); look("down"); mouse(.leftMouseUp, p); look("up")
    if phase == "type" { for c in ["a", "你", "k", " "] { for down in [true, false] {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down); e?.flags = []; e?.keyboardSetUnicodeString(stringLength: c.utf16.count, unicodeString: Array(c.utf16)); post(e); look("key")
    } } }
    if phase == "process" { let c = Process(); c.executableURL = URL(fileURLWithPath: a[0]); c.arguments = ["where"]; try? c.run(); c.waitUntilExit(); look("process") }
    for _ in 0..<12 { usleep(25_000); look("waiting") }
    if let moment { jumps[moment, default: 0] += 1; if abs(at().x - p.x) <= 1 { back += 1 } }
}
say("== \(phase): \(jumps.values.reduce(0, +)) of \(count) jumped \(jumps), \(back) came back by themselves")
