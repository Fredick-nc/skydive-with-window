// Temporary: what moves the pointer of the agent's session to the corner after a click?
// path listen | path act hid|session X Y
import AppKit
setvbuf(stdout, nil, _IOLBF, 0)
let a = CommandLine.arguments
func say(_ s: String) { print(String(format: "%.3f ", ProcessInfo.processInfo.systemUptime) + s) }
func at() -> String { let p = CGEvent(source: nil)!.location; return "\(Int(p.x)),\(Int(p.y))" }
if a[1] == "listen" {
    let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly, eventsOfInterest: CGEventMask.max, callback: { _, type, e, _ in
        say("   tap: type \(type.rawValue) at \(Int(e.location.x)),\(Int(e.location.y)) delta \(e.getIntegerValueField(.mouseEventDeltaX)),\(e.getIntegerValueField(.mouseEventDeltaY)) pid \(e.getIntegerValueField(.eventSourceUnixProcessID)) now \(at())")
        return Unmanaged.passUnretained(e)
    }, userInfo: nil)
    guard let tap else { say("no tap"); exit(1) }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    var last = ""
    Timer.scheduledTimer(withTimeInterval: 0.004, repeats: true) { _ in let now = at(); if now != last { say("   location \(last) -> \(now)"); last = now } }
    RunLoop.main.run()
}
let tap: CGEventTapLocation = a[2] == "hid" ? .cghidEventTap : .cgSessionEventTap
func post(_ t: CGEventType, _ p: CGPoint) { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: tap) }
let p = CGPoint(x: Double(a[3])!, y: Double(a[4])!)
say("=== \(a[2]) \(a[3]),\(a[4]) starts at \(at())")
for i in (0...10).reversed() { post(.mouseMoved, CGPoint(x: p.x + Double(i) * 6, y: p.y + Double(i) * 4)); usleep(16_000) }
usleep(300_000); say("moved: \(at())")
post(.leftMouseDown, p); usleep(70_000); say("held: \(at())"); post(.leftMouseUp, p)
for ms in [0, 20, 50, 100, 200, 400, 800] as [UInt32] { usleep(ms * 1000); say("up +\(ms): \(at())") }
