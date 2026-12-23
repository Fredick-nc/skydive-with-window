import CoreGraphics

extension CGEvent {
    var isFromMouse: Bool {
        switch type {
        case .keyDown, .keyUp, .flagsChanged: false
        default: true
        }
    }

    /// The same input for another desktop. It has to be a new event: this one says which window and which
    /// program on the person's desktop it was meant for, and macOS would look for them over there.
    func forDesktop(at location: CGPoint) -> CGEvent? {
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
            fields = [
                .scrollWheelEventIsContinuous, .scrollWheelEventDeltaAxis1, .scrollWheelEventDeltaAxis2,
                .scrollWheelEventFixedPtDeltaAxis1, .scrollWheelEventFixedPtDeltaAxis2,
                .scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2,
                .scrollWheelEventScrollPhase, .scrollWheelEventMomentumPhase,
            ]
        default:
            event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: location, mouseButton: .left)
            fields = [.mouseEventButtonNumber, .mouseEventClickState, .mouseEventDeltaX, .mouseEventDeltaY]
        }
        for field in fields { event?.setIntegerValueField(field, value: getIntegerValueField(field)) }
        event?.location = location
        event?.flags = flags
        return event
    }

    /// The characters the person's keyboard layout gives, whatever the layout over there.
    private func copyText(from event: CGEvent) {
        guard event.type != .flagsChanged else { return }
        var text = [UniChar](repeating: 0, count: 16)
        var length = 0
        event.keyboardGetUnicodeString(maxStringLength: text.count, actualStringLength: &length, unicodeString: &text)
        if length > 0 { keyboardSetUnicodeString(stringLength: length, unicodeString: text) }
    }
}
