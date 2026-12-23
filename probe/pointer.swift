import AppKit
// pointer            -> where it is, and what kind of session this is
// pointer X Y        -> move it there the way agents do, then report
let s = (CGSessionCopyCurrentDictionary() as? [String: Any]) ?? [:]
func at() -> CGPoint { CGEvent(source: nil)!.location }
let before = at()
if CommandLine.arguments.count > 2, let x = Double(CommandLine.arguments[1]), let y = Double(CommandLine.arguments[2]) {
    CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)?.post(tap: .cghidEventTap)
    usleep(400_000)
    if CommandLine.arguments.last == "click" { for t in [CGEventType.leftMouseDown, .leftMouseUp] { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)?.post(tap: .cghidEventTap); usleep(120_000) } }
}
print("user=\(NSUserName()) onConsole=\(s["kCGSSessionOnConsoleKey"] ?? "-") canPost=\(CGPreflightPostEventAccess()) canCapture=\(CGPreflightScreenCaptureAccess()) screens=\(NSScreen.screens.map(\.frame)) before=\(before) after=\(at())")
