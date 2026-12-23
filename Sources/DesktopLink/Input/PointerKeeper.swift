import CoreGraphics

/// Keeps the pointer of this login session where the last event put it.
///
/// Whenever a program here moves the pointer the way a mouse does, macOS puts it in the corner of the screen,
/// because the mouse belongs to the session on the Mac's own screen. The event that the relay posts moves it to
/// the right place, but now and then macOS is the later one of the two.
struct PointerKeeper {
    private var place: CGEvent?
    private var checksLeft = 0

    /// How many milliseconds after the last event the next check is due. -1 when there is nothing to check.
    var pause: Int32 { checksLeft > 0 ? 10 : -1 }

    mutating func follow(_ event: CGEvent) {
        guard event.isFromMouse else { return }
        place = event
        checksLeft = 10
    }

    mutating func check() {
        guard checksLeft > 0, let place, let now = CGEvent(source: nil)?.location else { return }
        checksLeft -= 1
        if hypot(now.x - place.location.x, now.y - place.location.y) > 1 { place.moveToSamePlace()?.post(tap: .cgSessionEventTap) }
    }
}

extension CGEvent {
    /// Moves the pointer to where this event happened and changes nothing else: a button stays down.
    func moveToSamePlace() -> CGEvent? {
        let move: CGEventType = switch type {
        case .leftMouseDown, .leftMouseDragged: .leftMouseDragged
        case .rightMouseDown, .rightMouseDragged: .rightMouseDragged
        case .otherMouseDown, .otherMouseDragged: .otherMouseDragged
        default: .mouseMoved
        }
        guard let event = CGEvent(mouseEventSource: nil, mouseType: move, mouseCursorPosition: location, mouseButton: .left)
        else { return nil }
        // Without its mark an agent takes it for the person's.
        for field in [CGEventField.mouseEventButtonNumber, .eventSourceUserData] {
            event.setIntegerValueField(field, value: getIntegerValueField(field))
        }
        event.flags = flags
        return event
    }
}
