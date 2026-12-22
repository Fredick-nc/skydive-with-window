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
/// Skydive stops as soon as the pointer moves on its desktop, so a hand passing over this window would
/// interrupt it. Every event AppKit delivers to a view passes `sendEvent` first, tracking areas included,
/// which makes this the one place where the two desktops are kept apart.
final class DesktopWindow: NSWindow {
    private let guestView: NSView
    private(set) var inputMode = InputMode.watching
    var onInputModeChange: ((InputMode) -> Void)?
    /// The person double-clicked the screen they were only watching.
    var onControlRequest: (() -> Void)?

    init(guestView: NSView, contentRect: NSRect) {
        self.guestView = guestView
        super.init(
            contentRect: contentRect, styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
    }

    func takeControl() {
        guard isGuestVisible else { return }
        setInputMode(.controlling)
        makeFirstResponder(guestView)
    }

    func releaseControl() {
        setInputMode(.watching)
        makeFirstResponder(nil)
    }

    private func setInputMode(_ mode: InputMode) {
        guard mode != inputMode else { return }
        inputMode = mode
        onInputModeChange?(mode)
    }

    /// Turning to another app, another window or minimizing hands the desktop back to the agent.
    override func resignKey() {
        super.resignKey()
        releaseControl()
    }

    override func sendEvent(_ event: NSEvent) {
        guard inputMode == .watching, isAimedAtGuest(event) else { return super.sendEvent(event) }
        switch event.type {
        case .leftMouseDown:
            makeKeyAndOrderFront(nil)
        case .leftMouseUp where event.clickCount == 2:
            onControlRequest?()
        default:
            break
        }
    }

    /// While controlling, shortcuts such as ⌘Q belong to the desktop on screen, not to this app's menu.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // The guest screen would take the shortcut if asked, so while watching nobody asks it.
        guard inputMode == .controlling else { return isGuestVisible ? false : super.performKeyEquivalent(with: event) }
        if !super.performKeyEquivalent(with: event) { guestView.keyDown(with: event) }
        return true
    }

    private var isGuestVisible: Bool { !guestView.isHiddenOrHasHiddenAncestor }

    private func isAimedAtGuest(_ event: NSEvent) -> Bool {
        guard isGuestVisible else { return false }
        switch event.type {
        case .keyDown, .keyUp, .flagsChanged:
            return belongsToGuest(firstResponder)
        case .mouseEntered, .mouseExited, .cursorUpdate:
            return belongsToGuest(event.trackingArea?.owner)
        case .appKitDefined, .systemDefined, .applicationDefined, .periodic:
            return false
        default:
            return guestView.bounds.contains(guestView.convert(event.locationInWindow, from: nil))
        }
    }

    private func belongsToGuest(_ object: Any?) -> Bool {
        (object as? NSView)?.isDescendant(of: guestView) ?? false
    }
}
