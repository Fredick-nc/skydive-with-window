import AppKit

/// Who the person's mouse and keyboard belong to while they are over the window.
enum InputMode {
    /// The agent works undisturbed: nothing the person does here reaches its desktop.
    case watching
    /// The person is operating the agent's desktop.
    case controlling
}

/// The view that shows the other computer's screen.
@MainActor
protocol GuestView: NSView {
    /// Whether the person's mouse and keyboard reach the other computer.
    var acceptsInput: Bool { get set }
}

/// A window whose content is another computer's screen.
///
/// Skydive stops as soon as the pointer moves on its desktop, so a hand passing over this window must not
/// reach it. The window decides when the person is in control, the guest view keeps everything else out.
class DesktopWindow: NSWindow {
    /// Takes control and hands it back. While controlling, the one shortcut the desktop on screen does not get.
    static let controlShortcut = (key: "h", modifiers: NSEvent.ModifierFlags([.control, .option, .command]))

    private let guestView: any GuestView
    private(set) var inputMode = InputMode.watching
    private var takesControlOnceKey = false
    var onInputModeChange: ((InputMode) -> Void)?
    /// The person double-clicked the screen they were only watching.
    var onControlRequest: (() -> Void)?

    init(guestView: any GuestView, contentRect: NSRect) {
        self.guestView = guestView
        super.init(
            contentRect: contentRect, styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        // A window can stay key in the Dock.
        NotificationCenter.default.addObserver(
            self, selector: #selector(releaseControl), name: NSWindow.willMiniaturizeNotification, object: self)
    }

    /// Control ends when the window stops being key, so it only starts once the window is.
    func takeControl() {
        guard isGuestVisible else { return }
        guard isKeyWindow else {
            takesControlOnceKey = true
            return makeKeyAndOrderFront(nil)
        }
        takesControlOnceKey = false
        setInputMode(.controlling)
        makeFirstResponder(guestView)
    }

    @objc func releaseControl() {
        takesControlOnceKey = false
        setInputMode(.watching)
        makeFirstResponder(nil)
    }

    private func setInputMode(_ mode: InputMode) {
        guard mode != inputMode else { return }
        inputMode = mode
        guestView.acceptsInput = mode == .controlling
        onInputModeChange?(mode)
    }

    override func becomeKey() {
        super.becomeKey()
        if takesControlOnceKey { takeControl() }
    }

    /// Turning to another app or another window hands the desktop back to the agent.
    override func resignKey() {
        super.resignKey()
        releaseControl()
    }

    override func sendEvent(_ event: NSEvent) {
        super.sendEvent(event)
        if inputMode == .watching, event.type == .leftMouseUp, event.clickCount == 2, isOverGuest(event) {
            onControlRequest?()
        }
    }

    /// While controlling, shortcuts such as ⌘Q belong to the desktop on screen, not to this app's menu.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard inputMode == .controlling else { return super.performKeyEquivalent(with: event) }
        if isControlShortcut(event) {
            releaseControl()
            return true
        }
        if !super.performKeyEquivalent(with: event) { guestView.keyDown(with: event) }
        return true
    }

    private var isGuestVisible: Bool { !guestView.isHiddenOrHasHiddenAncestor }

    private func isOverGuest(_ event: NSEvent) -> Bool {
        isGuestVisible && guestView.bounds.contains(guestView.convert(event.locationInWindow, from: nil))
    }

    private func isControlShortcut(_ event: NSEvent) -> Bool {
        event.charactersIgnoringModifiers?.lowercased() == Self.controlShortcut.key
            && event.modifierFlags.intersection([.control, .option, .command, .shift]) == Self.controlShortcut.modifiers
    }
}
