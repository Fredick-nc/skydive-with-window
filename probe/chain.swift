import AppKit
import Carbon
import IOKit.hidsystem
// chain guard S UID | relay S keep|plain | listen S | act | secure S | iohid X Y
let a = CommandLine.arguments, port: UInt16 = 47123
setvbuf(stdout, nil, _IONBF, 0); signal(SIGPIPE, SIG_IGN)
func text(_ e: CGEvent) -> String { var n = 0; var c = [UniChar](repeating: 0, count: 8); e.keyboardGetUnicodeString(maxStringLength: 8, actualStringLength: &n, unicodeString: &c); return String(utf16CodeUnits: c, count: n) }
func show(_ who: String, _ e: CGEvent) {
    let k = e.type == .keyDown || e.type == .keyUp
    print("\(who) type=\(e.type.rawValue) at=\(Int(e.location.x)),\(Int(e.location.y)) pid=\(e.getIntegerValueField(.eventSourceUnixProcessID)) uid=\(e.getIntegerValueField(.eventSourceUserID)) tag=\(e.getIntegerValueField(.eventSourceUserData)) clicks=\(k ? 0 : e.getIntegerValueField(.mouseEventClickState)) scroll=\(e.type == .scrollWheel ? e.getIntegerValueField(.scrollWheelEventDeltaAxis1) : 0) flags=\(e.flags.rawValue) \(k ? "key=\(e.getIntegerValueField(.keyboardEventKeycode)) text=\(text(e))" : "")")
}
var sock: Int32 = -1
func address() -> sockaddr_in { var s = sockaddr_in(); s.sin_family = sa_family_t(AF_INET); s.sin_port = port.bigEndian; s.sin_addr.s_addr = inet_addr("127.0.0.1"); return s }
func readN(_ fd: Int32, _ n: Int) -> Data? { var d = Data(count: n), g = 0; while g < n { let r = d.withUnsafeMutableBytes { read(fd, $0.baseAddress! + g, n - g) }; if r <= 0 { return nil }; g += r }; return d }
func run(_ s: String) { RunLoop.main.run(until: Date(timeIntervalSinceNow: Double(s)!)) }
func tap(_ where_: CGEventTapLocation, _ o: CGEventTapOptions, _ f: @escaping CGEventTapCallBack) {
    guard let t = CGEvent.tapCreate(tap: where_, place: .headInsertEventTap, options: o, eventsOfInterest: ~0, callback: f, userInfo: nil) else { print("no tap"); exit(1) }
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, t, 0), .commonModes)
}
switch a[1] {
case "guard":
    sock = socket(AF_INET, SOCK_STREAM, 0); var s = address()
    let r = withUnsafePointer(to: &s) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
    print("connected", r)
    tap(.cghidEventTap, .defaultTap) { _, _, e, _ in
        guard e.getIntegerValueField(.eventSourceUserID) == Int64(CommandLine.arguments[3])! else { show("guard passes", e); return Unmanaged.passUnretained(e) }
        show("guard", e); let d = e.data! as Data; var n = UInt32(d.count).bigEndian
        var h = [e.getIntegerValueField(.eventSourceUserData), e.getIntegerValueField(.eventSourceUnixProcessID)]; write(sock, &h, 16); write(sock, &n, 4); d.withUnsafeBytes { _ = write(sock, $0.baseAddress!, d.count) }; return nil
    }
    run(a[2])
case "relay":
    let l = socket(AF_INET, SOCK_STREAM, 0); var s = address(), one: Int32 = 1; setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &one, 4)
    _ = withUnsafePointer(to: &s) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(l, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }; listen(l, 1); print("relay listening")
    let keep = a[3] == "keep"
    Thread { let c = accept(l, nil, nil); while let w = readN(c, 16), let h = readN(c, 4), let d = readN(c, Int(h.reduce(0) { $0 << 8 | UInt32($1) })) {
        guard let e = CGEvent(withDataAllocator: nil, data: d as CFData) else { print("not an event"); continue }
        let v = w.withUnsafeBytes { Array($0.bindMemory(to: Int64.self)) }; e.setIntegerValueField(.eventSourceUserData, value: v[0]); if keep { e.setIntegerValueField(.eventSourceUnixProcessID, value: v[1]) }
        e.post(tap: .cgSessionEventTap) } }.start()
    run(a[2])
case "listen":
    tap(.cgSessionEventTap, .listenOnly) { _, _, e, _ in show("heard", e); return Unmanaged.passUnretained(e) }; print("listening")
    tap(.cghidEventTap, .listenOnly) { _, _, e, _ in show("heard at the hardware level", e); return Unmanaged.passUnretained(e) }
    NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown]) { e in print("monitor", e.type.rawValue, e.cgEvent.map { "pid=\($0.getIntegerValueField(.eventSourceUnixProcessID)) tag=\($0.getIntegerValueField(.eventSourceUserData))" } ?? "-") }
    NSApplication.shared.setActivationPolicy(.accessory); DispatchQueue.main.asyncAfter(deadline: .now() + Double(a[2])!) { exit(0) }; NSApp.run()
case "act":
    let src = CGEventSource(stateID: .hidSystemState)!; src.userData = 4242
    func post(_ e: CGEvent?) { e?.post(tap: .cghidEventTap); usleep(120_000) }
    func mouse(_ t: CGEventType, _ x: Double, _ y: Double, _ n: Int64 = 0) { let e = CGEvent(mouseEventSource: src, mouseType: t, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)!; if n > 0 { e.setIntegerValueField(.mouseEventClickState, value: n) }; post(e) }
    let d = CGDisplayBounds(CGMainDisplayID()); print("acting pid=\(getpid()) display=\(Int(d.width))x\(Int(d.height)) at \(CGEvent(source: nil)!.location)")
    mouse(.mouseMoved, 200, 300); mouse(.mouseMoved, 3000, 2000); mouse(.leftMouseDown, 500, 500, 2); mouse(.leftMouseUp, 500, 500, 2); mouse(.leftMouseDragged, 510, 520)
    post(CGEvent(scrollWheelEvent2Source: src, units: .pixel, wheelCount: 1, wheel1: -40, wheel2: 0, wheel3: 0))
    let k = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true); post(k); post(CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false))
    let c = CGEvent(keyboardEventSource: src, virtualKey: 8, keyDown: true); c?.flags = .maskCommand; post(c)
    let u = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true); let s = Array("你好".utf16); u?.keyboardSetUnicodeString(stringLength: s.count, unicodeString: s); post(u)
    print("done, at \(CGEvent(source: nil)!.location)")
case "secure":
    NSApplication.shared.setActivationPolicy(.regular); NSApp.finishLaunching(); NSApp.activate(ignoringOtherApps: true)
    print("secure", EnableSecureEventInput(), IsSecureEventInputEnabled())
    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in print("USER'S APP GOT key \(e.keyCode) \(e.characters ?? "")"); return nil }
    let w = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false); w.makeKeyAndOrderFront(nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + Double(a[2])!) { print("still secure", IsSecureEventInputEnabled(), "active", NSApp.isActive); exit(0) }; NSApp.run()
case "iohid":
    var h = io_connect_t(); let s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass)); let r = IOServiceOpen(s, mach_task_self_, UInt32(kIOHIDParamConnectType), &h)
    var d = NXEventData(); let p = IOGPoint(x: Int16(a[2])!, y: Int16(a[3])!)
    let r2 = IOHIDPostEvent(h, UInt32(NX_MOUSEMOVED), p, &d, UInt32(kNXEventDataVersion), 0, IOOptionBits(kIOHIDSetCursorPosition)); usleep(400_000); print("iohid open=\(r) post=\(r2) at \(CGEvent(source: nil)!.location)")
default: print("at \(CGEvent(source: nil)!.location)")
}
