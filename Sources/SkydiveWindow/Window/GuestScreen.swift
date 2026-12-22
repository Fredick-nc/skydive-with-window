import Virtualization

/// The desktop's screen, and the gate in front of it.
///
/// The gate has to be here and not in the window: Virtualization.framework reads the keyboard with an event
/// monitor, before the window gets to see it.
final class GuestScreen: VZVirtualMachineView {
    /// Hands control back, and is the one shortcut that never gets through. The menu takes control with it.
    static let controlShortcut = (key: "h", modifiers: NSEvent.ModifierFlags([.control, .option, .command]))

    private static let capsLock: UInt16 = 57
    private var pressedKeys: Set<UInt16> = []
    private var usedModifiers: Set<UInt16> = []
    /// Where the left and the right button were last seen held down.
    private var leftHeld: NSEvent?
    private var rightHeld: NSEvent?

    /// Whether the person's mouse and keyboard reach the desktop.
    var acceptsInput = false {
        didSet {
            capturesSystemKeys = acceptsInput
            if !acceptsInput { releaseEverything() }
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { acceptsInput ? super.hitTest(point) : nil }
    override var acceptsFirstResponder: Bool { acceptsInput && super.acceptsFirstResponder }

    // MARK: Pointer
    // The view that got a click gets the rest of the drag too, wherever `hitTest` points by then.

    override func mouseDown(with event: NSEvent) { if acceptsInput { leftHeld = event; super.mouseDown(with: event) } }
    override func mouseDragged(with event: NSEvent) { if acceptsInput { leftHeld = event; super.mouseDragged(with: event) } }
    override func mouseUp(with event: NSEvent) { if acceptsInput { leftHeld = nil; super.mouseUp(with: event) } }
    override func rightMouseDown(with event: NSEvent) { if acceptsInput { rightHeld = event; super.rightMouseDown(with: event) } }
    override func rightMouseDragged(with event: NSEvent) { if acceptsInput { rightHeld = event; super.rightMouseDragged(with: event) } }
    override func rightMouseUp(with event: NSEvent) { if acceptsInput { rightHeld = nil; super.rightMouseUp(with: event) } }
    override func otherMouseDragged(with event: NSEvent) { if acceptsInput { super.otherMouseDragged(with: event) } }
    override func mouseEntered(with event: NSEvent) { if acceptsInput { super.mouseEntered(with: event) } }
    override func mouseMoved(with event: NSEvent) { if acceptsInput { super.mouseMoved(with: event) } }
    override func mouseExited(with event: NSEvent) { if acceptsInput { super.mouseExited(with: event) } }
    override func cursorUpdate(with event: NSEvent) { if acceptsInput { super.cursorUpdate(with: event) } }
    /// A trackpad goes on scrolling for a while after the fingers have left it.
    override func scrollWheel(with event: NSEvent) { if acceptsInput { super.scrollWheel(with: event) } }

    // MARK: Keyboard

    /// While controlling, shortcuts such as ⌘Q belong to the desktop on screen, not to this app's menu.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard acceptsInput else { return false }
        keyDown(with: event)
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard acceptsInput else { return }
        if isControlShortcut(event) {
            window?.tryToPerform(#selector(DesktopWindow.releaseControl), with: nil)
            return
        }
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

    private func isControlShortcut(_ event: NSEvent) -> Bool {
        event.charactersIgnoringModifiers?.lowercased() == Self.controlShortcut.key
            && event.modifierFlags.intersection([.control, .option, .command, .shift]) == Self.controlShortcut.modifiers
    }

    // MARK: Handing back

    /// Whatever is still held when control ends is let go over there. The agent would go on with it held down.
    private func releaseEverything() {
        if let leftHeld { super.mouseUp(with: release(of: leftHeld, .leftMouseUp)) }
        if let rightHeld { super.rightMouseUp(with: release(of: rightHeld, .rightMouseUp)) }
        leftHeld = nil
        rightHeld = nil
        for key in pressedKeys { super.keyUp(with: release(of: key, .keyUp)) }
        for key in usedModifiers { super.flagsChanged(with: release(of: key, .flagsChanged)) }
        pressedKeys = []
        usedModifiers = []
    }

    private func release(of button: NSEvent, _ type: NSEvent.EventType) -> NSEvent {
        NSEvent.mouseEvent(
            with: type, location: button.locationInWindow, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: button.windowNumber, context: nil, eventNumber: button.eventNumber, clickCount: 1, pressure: 0)!
    }

    private func release(of key: UInt16, _ type: NSEvent.EventType) -> NSEvent {
        NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window?.windowNumber ?? 0, context: nil, characters: "", charactersIgnoringModifiers: "",
            isARepeat: false, keyCode: key)!
    }
}
