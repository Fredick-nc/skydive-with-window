import AppKit
import DesktopLink

/// Shows the agent's desktop, and passes the person's input on to it, but only while they are in control.
final class DesktopScreen: NSView {
    /// Hands control back, and is the one shortcut that never gets through. The menu takes control with it.
    static let controlShortcut = (key: "h", modifiers: NSEvent.ModifierFlags([.control, .option, .command]))

    private static let capsLock: UInt16 = 57
    private static let shortestTimeBetweenPictures = 1.0 / 30

    /// Gets the person's events, placed where they belong on the agent's desktop.
    var onInput: ((CGEvent) -> Void)?

    private var desktop: ScreenConnection?
    private var isPictureDue = false
    /// Where the pointer on the agent's desktop is, once it has moved.
    private var pointer: CGPoint? { didSet { placePointerLayer() } }
    private let pointerLayer = AgentPointer.makeLayer()
    private var pressedKeys: Set<UInt16> = []
    private var usedModifiers: Set<UInt16> = []
    private var heldButtons: Set<CGMouseButton> = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        layer?.contentsGravity = .resizeAspect
        layer?.minificationFilter = .trilinear
        layer?.addSublayer(pointerLayer)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    // MARK: Picture

    func show(_ desktop: ScreenConnection?) {
        self.desktop = desktop
        needsDisplay = true
        placePointerLayer()
    }

    /// Many small changes come at once. They are shown together.
    func pictureChanged() {
        guard !isPictureDue else { return }
        isPictureDue = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.shortestTimeBetweenPictures) { [self] in
            isPictureDue = false
            needsDisplay = true
        }
    }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { layer?.contents = desktop?.currentPicture() }

    /// The agent has moved its pointer.
    func pointerMoved(to point: CGPoint) { pointer = point }

    override func layout() {
        super.layout()
        placePointerLayer()
    }

    private func placePointerLayer() {
        CATransaction.begin()
        defer { CATransaction.commit() }
        CATransaction.setDisableActions(true)
        // In control the person's own pointer is the one over there.
        pointerLayer.isHidden = pointer == nil || acceptsInput
        if let pointer, let desktop { pointerLayer.position = Self.viewPoint(at: pointer, in: bounds, desktop: desktop.size) }
    }

    // MARK: Control

    /// Whether the person's mouse and keyboard reach the desktop.
    var acceptsInput = false {
        didSet {
            if !acceptsInput { releaseEverything() }
            placePointerLayer()
        }
    }

    override func hitTest(_ point: NSPoint) -> NSView? { acceptsInput ? super.hitTest(point) : nil }
    override var acceptsFirstResponder: Bool { acceptsInput }

    // MARK: Pointer

    override func mouseMoved(with event: NSEvent) { passOn(event) }
    override func mouseDown(with event: NSEvent) { press(.left, with: event) }
    override func mouseDragged(with event: NSEvent) { passOn(event) }
    override func mouseUp(with event: NSEvent) { release(.left, with: event) }
    override func rightMouseDown(with event: NSEvent) { press(.right, with: event) }
    override func rightMouseDragged(with event: NSEvent) { passOn(event) }
    override func rightMouseUp(with event: NSEvent) { release(.right, with: event) }
    override func otherMouseDown(with event: NSEvent) { press(.center, with: event) }
    override func otherMouseDragged(with event: NSEvent) { passOn(event) }
    override func otherMouseUp(with event: NSEvent) { release(.center, with: event) }
    override func scrollWheel(with event: NSEvent) { passOn(event) }

    private func press(_ button: CGMouseButton, with event: NSEvent) {
        guard acceptsInput else { return }
        heldButtons.insert(button)
        passOn(event)
    }

    private func release(_ button: CGMouseButton, with event: NSEvent) {
        // Without control it has been let go of already.
        guard heldButtons.remove(button) != nil else { return }
        passOn(event)
    }

    /// The point on the agent's desktop, whose picture is centred and scaled to fit.
    static func desktopPoint(at point: NSPoint, in bounds: NSRect, desktop: ScreenSize) -> CGPoint {
        let (width, height, scale) = measures(of: desktop, in: bounds)
        return CGPoint(
            x: min(max((point.x - bounds.midX) / scale + width / 2, 0), width - 1),
            y: min(max((bounds.midY - point.y) / scale + height / 2, 0), height - 1))
    }

    /// The other way round.
    static func viewPoint(at point: CGPoint, in bounds: NSRect, desktop: ScreenSize) -> NSPoint {
        let (width, height, scale) = measures(of: desktop, in: bounds)
        return NSPoint(x: bounds.midX + (point.x - width / 2) * scale, y: bounds.midY - (point.y - height / 2) * scale)
    }

    private static func measures(of desktop: ScreenSize, in bounds: NSRect) -> (width: CGFloat, height: CGFloat, scale: CGFloat) {
        let (width, height) = (CGFloat(desktop.width), CGFloat(desktop.height))
        return (width, height, min(bounds.width / width, bounds.height / height))
    }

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
        passOn(event)
    }

    override func keyUp(with event: NSEvent) {
        pressedKeys.remove(event.keyCode)
        passOn(event)
    }

    override func flagsChanged(with event: NSEvent) {
        // Caps Lock is not held but switched.
        if event.keyCode != Self.capsLock { usedModifiers.insert(event.keyCode) }
        passOn(event)
    }

    private func isControlShortcut(_ event: NSEvent) -> Bool {
        event.charactersIgnoringModifiers?.lowercased() == Self.controlShortcut.key
            && event.modifierFlags.intersection([.control, .option, .command, .shift]) == Self.controlShortcut.modifiers
    }

    // MARK: Passing on

    private func passOn(_ event: NSEvent) {
        guard acceptsInput, let original = event.cgEvent else { return }
        switch event.type {
        case .keyDown, .keyUp, .flagsChanged: break
        default:
            guard let desktop else { return }
            pointer = Self.desktopPoint(at: convert(event.locationInWindow, from: nil), in: bounds, desktop: desktop.size)
        }
        if let event = original.forDesktop(at: pointer ?? .zero) { onInput?(event) }
    }

    /// Whatever is still held when control ends is let go over there. The agent would go on with it held down.
    private func releaseEverything() {
        for button in heldButtons {
            let type: CGEventType = button == .left ? .leftMouseUp : button == .right ? .rightMouseUp : .otherMouseUp
            send(CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: pointer ?? .zero, mouseButton: button))
        }
        for key in pressedKeys { send(CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false)) }
        for key in usedModifiers {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false)
            event?.type = .flagsChanged
            send(event)
        }
        heldButtons = []
        pressedKeys = []
        usedModifiers = []
    }

    private func send(_ event: CGEvent?) {
        guard let event else { return }
        event.flags = []
        onInput?(event)
    }
}
