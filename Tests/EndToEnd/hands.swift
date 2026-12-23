// Stands in for a hand on the mouse and keyboard, the person's or the agent's: it posts to the login session's
// own hardware level, the way Skydive does.
//
// hands where                    prints the pointer's position
// hands move X Y                 moves it there
// hands move X Y hid             moves it there with IOHIDPostEvent, the other way Skydive offers
// hands click X Y [COUNT]        clicks there
// hands astray COUNT             clicks at COUNT places around 500,400 and prints where the pointer did not stay there
// hands sweep X Y SECONDS        moves to and fro there, as fast as a real hand
// hands type TEXT                types
// hands press KEYCODE [cmd]      presses one key
// hands window                   prints the position and size of the app's window, or nothing if it is not on screen
// hands picture move|click|sweep ...     the same, at the place in the app's window that shows this point of the desktop
// hands note FILE                shows a text field at 300,300 and keeps its content in FILE
import AppKit
import IOKit.hidsystem

let arguments = Array(CommandLine.arguments.dropFirst())
let desktop = CGSize(width: 1920, height: 1080)

func post(_ event: CGEvent?) {
    event?.post(tap: .cghidEventTap)
    usleep(30_000)
}

func mouse(_ type: CGEventType, _ point: CGPoint, clicks: Int = 0) {
    let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
    if clicks > 0 { event?.setIntegerValueField(.mouseEventClickState, value: Int64(clicks)) }
    post(event)
}

func moveWithIOHID(_ point: CGPoint) {
    var system = io_connect_t()
    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(kIOHIDSystemClass))
    IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &system)
    var data = NXEventData()
    IOHIDPostEvent(
        system, UInt32(NX_MOUSEMOVED), IOGPoint(x: Int16(point.x), y: Int16(point.y)), &data, UInt32(kNXEventDataVersion), 0,
        IOOptionBits(kIOHIDSetCursorPosition))
    usleep(500_000) // On a busy Mac the event is lost if its sender quits at once.
}

func click(_ point: CGPoint, count: Int) {
    mouse(.mouseMoved, point)
    for click in 1...count {
        mouse(.leftMouseDown, point, clicks: click)
        mouse(.leftMouseUp, point, clicks: click)
    }
}

func astray(_ count: Int) {
    for step in 0..<count {
        let point = CGPoint(x: 340 + step * 37 % 400, y: 350 + step * 23 % 110)
        click(point, count: 1)
        // A busy Mac takes its time to bring the pointer there. One that went astray does not come back.
        var place = CGPoint.zero, rest = 0
        for _ in 0..<100 where rest < 6 {
            usleep(50_000)
            place = CGEvent(source: nil)!.location
            rest = hypot(place.x - point.x, place.y - point.y) > 1 ? 0 : rest + 1
        }
        if rest < 6 { print("at \(place) instead of \(point)") }
    }
}

func press(_ key: CGKeyCode, _ flags: CGEventFlags = [], text: String? = nil) {
    for down in [true, false] {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
        event?.flags = flags
        if let text { event?.keyboardSetUnicodeString(stringLength: text.utf16.count, unicodeString: Array(text.utf16)) }
        post(event)
    }
}

func appWindow() -> CGRect? {
    let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    return windows.first { $0[kCGWindowOwnerName as String] as? String == "Skydive Window" && $0[kCGWindowLayer as String] as? Int == 0 }
        .flatMap { CGRect(dictionaryRepresentation: $0[kCGWindowBounds as String] as! CFDictionary) }
}

func perform(_ action: [String], at place: (CGPoint) -> CGPoint) {
    let target = CGPoint(x: Double(action[1])!, y: Double(action[2])!)
    switch action[0] {
    case "move" where action.last == "hid": moveWithIOHID(place(target))
    case "move": mouse(.mouseMoved, place(target))
    case "click": click(place(target), count: action.count > 3 ? Int(action[3])! : 1)
    case "sweep":
        let end = Date(timeIntervalSinceNow: Double(action[3])!)
        var step = 0.0
        while Date() < end {
            mouse(.mouseMoved, place(CGPoint(x: target.x + 150 * sin(step), y: target.y)))
            step += 0.2
        }
    default: print("unknown"); exit(1)
    }
}

final class Note: NSObject, NSTextFieldDelegate {
    let file: URL
    init(file: URL) { self.file = file }
    func controlTextDidChange(_ notification: Notification) {
        try? (notification.object as? NSTextField)?.stringValue.write(to: file, atomically: true, encoding: .utf8)
    }
}

func showNote(_ path: String) {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    let screen = NSScreen.main!.frame
    let window = NSWindow(contentRect: NSRect(x: 300, y: screen.height - 500, width: 500, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
    let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 500, height: 200))
    let note = Note(file: URL(fileURLWithPath: path))
    field.font = .systemFont(ofSize: 36)
    field.delegate = note
    window.title = "Note"
    window.contentView?.addSubview(field)
    window.level = .floating
    window.makeKeyAndOrderFront(nil)
    app.activate(ignoringOtherApps: true)
    withExtendedLifetime(note) { app.run() }
}

switch arguments[0] {
case "where":
    let point = CGEvent(source: nil)!.location
    print(Int(point.x), Int(point.y))
case "move", "click", "sweep": perform(arguments) { $0 }
case "astray": astray(Int(arguments[1])!)
case "type": for character in arguments[1] { press(0, text: String(character)) }
case "press": press(CGKeyCode(arguments[1])!, arguments.count > 2 ? .maskCommand : [])
case "window": if let frame = appWindow() { print(Int(frame.minX), Int(frame.minY), Int(frame.width), Int(frame.height)) }
case "picture":
    guard let frame = appWindow() else { print("no window"); exit(1) }
    let margin = 4.0 // the border around the picture
    let scale = (frame.width - 2 * margin) / desktop.width
    perform(Array(arguments.dropFirst())) {
        CGPoint(x: frame.minX + margin + $0.x * scale, y: frame.maxY - margin - (desktop.height - $0.y) * scale)
    }
case "note": showNote(arguments[1])
default: print("unknown"); exit(1)
}
