import CoreGraphics

/// Posts mouse and keyboard events in the login session of the program that uses it.
///
/// Whenever the agent posts an event at the hardware level, macOS forgets where the pointer of the agent's own
/// session is and takes it to be in the corner of the screen. Only a movement brings it back, a click does not.
/// So a movement to where the pointer belongs goes ahead of every other event.
final class SessionInput {
    private var pointer: CGPoint?
    private var movement = CGEventType.mouseMoved

    func post(_ event: CGEvent) {
        let isAt = CGEvent(source: nil)?.location
        for event in complete(event, pointerIsAt: isAt) {
            // At this level an event stays in the login session of the program that posts it.
            event.post(tap: .cgSessionEventTap)
        }
    }

    /// The event, and ahead of it what brings the pointer back.
    func complete(_ event: CGEvent, pointerIsAt isAt: CGPoint?) -> [CGEvent] {
        var events = [event]
        if event.isFromMouse { pointer = event.location }
        if !event.isMovement, let pointer, pointer != isAt,
           let back = CGEvent(mouseEventSource: nil, mouseType: movement, mouseCursorPosition: pointer, mouseButton: .left) {
            // Agents take a movement without their mark for the person's.
            back.setIntegerValueField(.eventSourceUserData, value: event.getIntegerValueField(.eventSourceUserData))
            back.flags = event.flags
            events.insert(back, at: 0)
        }
        switch event.type {
        case .leftMouseDown: movement = .leftMouseDragged
        case .rightMouseDown: movement = .rightMouseDragged
        case .otherMouseDown: movement = .otherMouseDragged
        case .leftMouseUp, .rightMouseUp, .otherMouseUp: movement = .mouseMoved
        default: break
        }
        return events
    }
}

extension CGEvent {
    public var isFromMouse: Bool {
        switch type {
        case .keyDown, .keyUp, .flagsChanged: false
        default: true
        }
    }

    fileprivate var isMovement: Bool {
        switch type {
        case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged: true
        default: false
        }
    }
}
