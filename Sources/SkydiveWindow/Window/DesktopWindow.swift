import AppKit

/// Who the person's mouse and keyboard belong to while they are over the window.
enum InputMode {
    /// The agent works undisturbed: nothing the person does here reaches its desktop.
    case watching
    /// The person is operating the agent's desktop.
    case controlling
}

/// A window whose content is another computer's screen.
///
/// Skydive stops as soon as the pointer moves on its desktop, so a hand passing over this window must not
/// reach it. The window decides when the person is in control, the guest screen keeps everything else out.
class DesktopWindow: NSWindow {
    private let guestScreen: GuestScreen
    private(set) var inputMode = InputMode.watching
    private var takesControlOnceKey = false
    var onInputModeChange: ((InputMode) -> Void)?
    /// The person double-clicked the screen they were only watching.
    var onControlRequest: (() -> Void)?

    init(guestScreen: GuestScreen, contentRect: NSRect) {
        self.guestScreen = guestScreen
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
        makeFirstResponder(guestScreen)
    }

    @objc func releaseControl() {
        takesControlOnceKey = false
        setInputMode(.watching)
        makeFirstResponder(nil)
    }

    private func setInputMode(_ mode: InputMode) {
        guard mode != inputMode else { return }
        inputMode = mode
        guestScreen.acceptsInput = mode == .controlling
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

    private var isGuestVisible: Bool { !guestScreen.isHiddenOrHasHiddenAncestor }

    private func isOverGuest(_ event: NSEvent) -> Bool {
        isGuestVisible && guestScreen.bounds.contains(guestScreen.convert(event.locationInWindow, from: nil))
    }
}
