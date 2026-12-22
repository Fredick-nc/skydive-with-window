import Virtualization

/// The desktop's screen, and the gate in front of it.
///
/// The gate has to be here and not in the window: Virtualization.framework reads the keyboard before the window
/// gets to see it, and AppKit hands pointer movements straight to the view that tracks them.
class GuestScreen: VZVirtualMachineView, GuestView {
    private static let capsLock: UInt16 = 57
    private var pressedKeys: Set<UInt16> = []
    private var usedModifiers: Set<UInt16> = []

    var acceptsInput = false {
        didSet {
            capturesSystemKeys = acceptsInput
            if !acceptsInput { releaseKeys() }
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { acceptsInput ? super.hitTest(point) : nil }
    override var acceptsFirstResponder: Bool { acceptsInput && super.acceptsFirstResponder }

    // MARK: Pointer

    override func mouseEntered(with event: NSEvent) { if acceptsInput { super.mouseEntered(with: event) } }
    override func mouseMoved(with event: NSEvent) { if acceptsInput { super.mouseMoved(with: event) } }
    override func mouseExited(with event: NSEvent) { if acceptsInput { super.mouseExited(with: event) } }
    override func cursorUpdate(with event: NSEvent) { if acceptsInput { super.cursorUpdate(with: event) } }
    /// A trackpad goes on scrolling for a while after the fingers have left it.
    override func scrollWheel(with event: NSEvent) { if acceptsInput { super.scrollWheel(with: event) } }

    // MARK: Keyboard

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        acceptsInput && super.performKeyEquivalent(with: event)
    }

    override func keyDown(with event: NSEvent) {
        guard acceptsInput else { return }
        pressedKeys.insert(event.keyCode)
        super.keyDown(with: event)
    }

    override func keyUp(with event: NSEvent) {
        guard acceptsInput else { return }
        pressedKeys.remove(event.keyCode)
        super.keyUp(with: event)
    }

    override func flagsChanged(with event: NSEvent) {
        guard acceptsInput else { return }
        // Caps Lock is not held but switched.
        if event.keyCode != Self.capsLock { usedModifiers.insert(event.keyCode) }
        super.flagsChanged(with: event)
    }

    /// Keys still held when control ends are released over there. The agent would go on typing with them down.
    private func releaseKeys() {
        for key in pressedKeys { super.keyUp(with: release(of: key, .keyUp)) }
        for key in usedModifiers { super.flagsChanged(with: release(of: key, .flagsChanged)) }
        pressedKeys = []
        usedModifiers = []
    }

    private func release(of key: UInt16, _ type: NSEvent.EventType) -> NSEvent {
        NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window?.windowNumber ?? 0, context: nil, characters: "", charactersIgnoringModifiers: "",
            isARepeat: false, keyCode: key)!
    }
}
