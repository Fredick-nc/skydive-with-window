import AppKit

/// Who the person's mouse and keyboard belong to while they are over the window.
enum InputMode {
    /// The agent works undisturbed: nothing the person does here reaches its desktop.
    case watching
    /// The person is operating the agent's desktop.
    case controlling
}

/// A window onto the agent's desktop.
///
/// Skydive stops as soon as a person moves the pointer on its desktop, so a hand passing over this window must
/// not reach it. The window decides when the person is in control, the screen in it keeps everything else out.
class DesktopWindow: NSWindow {
    private let desktopScreen: DesktopScreen
    private(set) var inputMode = InputMode.watching
    private var takesControlOnceKey = false
    var onInputModeChange: ((InputMode) -> Void)?
    /// The person double-clicked the screen they were only watching.
    var onControlRequest: (() -> Void)?

    init(desktopScreen: DesktopScreen, contentRect: NSRect) {
        self.desktopScreen = desktopScreen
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
        guard isDesktopVisible else { return }
        guard isKeyWindow else {
            takesControlOnceKey = true
            return makeKeyAndOrderFront(nil)
        }
        takesControlOnceKey = false
        setInputMode(.controlling)
        makeFirstResponder(desktopScreen)
    }

    @objc func releaseControl() {
        takesControlOnceKey = false
        setInputMode(.watching)
        makeFirstResponder(nil)
    }

    private func setInputMode(_ mode: InputMode) {
        guard mode != inputMode else { return }
        inputMode = mode
        desktopScreen.acceptsInput = mode == .controlling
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
        if inputMode == .watching, event.type == .leftMouseUp, event.clickCount == 2, isOverDesktop(event) {
            onControlRequest?()
        }
    }

    private var isDesktopVisible: Bool { !desktopScreen.isHiddenOrHasHiddenAncestor }

    private func isOverDesktop(_ event: NSEvent) -> Bool {
        isDesktopVisible && desktopScreen.bounds.contains(desktopScreen.convert(event.locationInWindow, from: nil))
    }
}
