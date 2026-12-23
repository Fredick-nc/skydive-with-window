import AppKit
// pointer [hid|session|warp X Y] -> where this session's pointer is, before and after posting a move
// pointer guard|forward SECONDS  -> stop moves that other programs post at the HID level; forward: post them to this session
let s = (CGSessionCopyCurrentDictionary() as? [String: Any]) ?? [:], a = CommandLine.arguments
func at() -> String { let p = CGEvent(source: nil)!.location; return "\(Int(p.x)),\(Int(p.y))" }
if a.count == 3 {
    let tap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: 1 << CGEventType.mouseMoved.rawValue, callback: { _, _, event, _ in
        let pid = event.getIntegerValueField(.eventSourceUnixProcessID), uid = event.getIntegerValueField(.eventSourceUserID)
        print("guard saw pid=\(pid) uid=\(uid) at \(event.location)"); fflush(stdout); if pid == 0 { return Unmanaged.passUnretained(event) }
        if CommandLine.arguments[1] == "forward" { event.copy()?.post(tap: .cgSessionEventTap) }; return nil
    }, userInfo: nil)
    guard let tap else { print("no tap"); exit(1) }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    print("guard on"); fflush(stdout); RunLoop.main.run(until: Date(timeIntervalSinceNow: Double(a[2])!)); exit(0)
}
let before = at()
if a.count == 4 {
    let p = CGPoint(x: Double(a[2])!, y: Double(a[3])!)
    if a[1] == "warp" { CGWarpMouseCursorPosition(p) } else {
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?.post(tap: a[1] == "hid" ? .cghidEventTap : .cgSessionEventTap)
    }
    usleep(500_000)
}
print("\(NSUserName()) console=\(s["kCGSSessionOnConsoleKey"] ?? "-") post=\(CGPreflightPostEventAccess()) \(a.dropFirst().joined(separator: " ")) [\(before) -> \(at())]")
