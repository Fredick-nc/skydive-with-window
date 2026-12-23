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
// A small copy of the guard and the relay, to try out orders.
func address(_ port: UInt16) -> sockaddr_in { var x = sockaddr_in(); x.sin_family = sa_family_t(AF_INET); x.sin_port = port.bigEndian; x.sin_addr.s_addr = inet_addr("127.0.0.1"); return x }
let udp = socket(AF_INET, SOCK_DGRAM, 0)
func send(_ d: Data) { var to = address(5998); _ = d.withUnsafeBytes { b in withUnsafePointer(to: &to) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sendto(udp, b.baseAddress, d.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } } } }
if a[1] == "strategy" { send(Data(a[2].utf8)); exit(0) }
if a[1] == "guard" {
    let tap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: .max, callback: { _, type, e, _ in
        guard type != .null, e.getIntegerValueField(.eventSourceUserID) == Int64(CommandLine.arguments[2])! else { return Unmanaged.passUnretained(e) }
        send(e.data! as Data); return nil
    }, userInfo: nil)!
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes); RunLoop.main.run()
}
if a[1] == "relay" {
    var here = address(5998); _ = withUnsafePointer(to: &here) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(udp, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
    var b = [UInt8](repeating: 0, count: 60000), strategy = "none", held = false
    while true {
        let n = recv(udp, &b, b.count, 0); guard n > 0 else { continue }
        if n < 20 { strategy = String(decoding: b[0..<n], as: UTF8.self); continue }
        guard let e = CGEvent(withDataAllocator: nil, data: Data(b[0..<n]) as CFData) else { continue }
        let before = at(), isMove = e.type == .mouseMoved || e.type == .leftMouseDragged
        func back() { CGEvent(mouseEventSource: nil, mouseType: held ? .leftMouseDragged : .mouseMoved, mouseCursorPosition: e.location, mouseButton: .left)?.post(tap: .cgSessionEventTap) }
        if isMove { e.post(tap: .cgSessionEventTap); continue }
        if strategy == "before" || strategy == "around" { back() }
        if strategy == "fresh" { CGEvent(mouseEventSource: nil, mouseType: e.type, mouseCursorPosition: e.location, mouseButton: .left)?.post(tap: .cgSessionEventTap) } else { e.post(tap: .cgSessionEventTap) }
        held = e.type == .leftMouseDown
        if strategy == "after" || strategy == "around" { back() }
        if strategy == "later" { usleep(4000); back() }
        if strategy == "warp" { CGWarpMouseCursorPosition(e.location) }
        let right = at(); usleep(3000); say("   relay: type \(e.type.rawValue) was \(before), then \(right), 3 ms later \(at())")
    }
}
let tap: CGEventTapLocation = a[2] == "hid" ? .cghidEventTap : .cgSessionEventTap
func post(_ t: CGEventType, _ p: CGPoint) { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: tap) }
let p = CGPoint(x: Double(a[3])!, y: Double(a[4])!)
say("=== \(a[2]) \(a[3]),\(a[4]) starts at \(at())")
for i in (0...10).reversed() { post(.mouseMoved, CGPoint(x: p.x + Double(i) * 6, y: p.y + Double(i) * 4)); usleep(16_000) }
usleep(300_000); say("moved: \(at())")
post(.leftMouseDown, p); usleep(70_000); say("held: \(at())"); post(.leftMouseUp, p)
for ms in [0, 20, 50, 100, 200, 400, 800] as [UInt32] { usleep(ms * 1000); say("up +\(ms): \(at())") }
