// mouse where    prints the pointer's position
// mouse nudge    moves the pointer a little, the way a hand on the mouse would
import CoreGraphics
import Foundation

let start = CGEvent(source: nil)!.location
if CommandLine.arguments[1] == "nudge" {
    for step in 1...10 {
        CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
                mouseCursorPosition: CGPoint(x: start.x + CGFloat(step * 5), y: start.y), mouseButton: .left)?.post(tap: .cghidEventTap)
        usleep(20_000)
    }
} else {
    print(Int(start.x), Int(start.y))
}
