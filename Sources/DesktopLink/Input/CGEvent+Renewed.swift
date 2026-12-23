import CoreGraphics

extension CGEvent {
    /// The same input as a new event, for the login session of the program that asks.
    ///
    /// An event that comes from another session still says where it was meant for: the window, the program, the
    /// session. Posted again as it is, macOS looks for those here and takes the pointer to be in the corner of
    /// the screen afterwards.
    func renewed() -> CGEvent {
        let event: CGEvent?
        let fields: [CGEventField]
        switch type {
        case .keyDown, .keyUp, .flagsChanged:
            let key = CGKeyCode(getIntegerValueField(.keyboardEventKeycode))
            event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: type != .keyUp)
            event?.type = type
            event?.copyText(from: self)
            fields = [.keyboardEventAutorepeat]
        case .scrollWheel:
            event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: 0, wheel2: 0, wheel3: 0)
            event?.location = location
            fields = [
                .scrollWheelEventIsContinuous, .scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
                .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2,
                .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2,
                .scrollWheelEventScrollPhase, .scrollWheelEventMomentumPhase,
            ]
        case .mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
             .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged:
            event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: .left)
            fields = [.mouseEventButtonNumber, .mouseEventClickState, .mouseEventDeltaX, .mouseEventDeltaY]
        default:
            return self
        }
        guard let event else { return self }
        // The mark by which agents know their own events goes along.
        for field in fields + [.eventSourceUserData] { event.setIntegerValueField(field, value: getIntegerValueField(field)) }
        event.flags = flags
        return event
    }

    /// The characters the sender's keyboard layout gives, whatever the layout here.
    private func copyText(from event: CGEvent) {
        guard event.type != .flagsChanged else { return }
        var text = [UniChar](repeating: 0, count: 16)
        var length = 0
        event.keyboardGetUnicodeString(maxStringLength: text.count, actualStringLength: &length, unicodeString: &text)
        if length > 0 { keyboardSetUnicodeString(stringLength: length, unicodeString: text) }
    }
}
