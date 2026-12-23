import AppKit
// pointer [hid|session X Y] -> where this session's pointer is, before and after posting a move
let s = (CGSessionCopyCurrentDictionary() as? [String: Any]) ?? [:]
func at() -> String { let p = CGEvent(source: nil)!.location; return "\(Int(p.x)),\(Int(p.y))" }
let before = at(), a = CommandLine.arguments
if a.count > 3 {
    CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: Double(a[2])!, y: Double(a[3])!), mouseButton: .left)?.post(tap: a[1] == "hid" ? .cghidEventTap : .cgSessionEventTap)
    usleep(500_000)
}
print("\(NSUserName()) console=\(s["kCGSSessionOnConsoleKey"] ?? "-") loggedIn=\(s["kCGSessionLoginDoneKey"] ?? "-") post=\(CGPreflightPostEventAccess()) \(a.dropFirst().joined(separator: " ")) [\(before) -> \(at())]")
