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
    /// Lets go of every key the person still holds down over there.
    func releaseKeys()
}

/// A window whose content is another computer's screen.
///
/// Skydive stops as soon as the pointer moves on its desktop, so a hand passing over this window would
/// interrupt it. Every event AppKit delivers to a view passes `sendEvent` first, tracking areas included,
/// which makes this the place where the two desktops are kept apart.
class DesktopWindow: NSWindow {
    /// Takes control and hands it back. While controlling, the one shortcut the desktop on screen does not get.
    static let controlShortcut = (key: "h", modifiers: NSEvent.ModifierFlags([.control, .option, .command]))

    /// Where the guest screen belongs in the window. It fills this area.
    let guestArea: NSView
    private let guestView: any GuestView
    private(set) var inputMode = InputMode.watching
    private var takesControlOnceKey = false
    var onInputModeChange: ((InputMode) -> Void)?
    /// The person double-clicked the screen they were only watching.
    var onControlRequest: (() -> Void)?

    init(guestView: any GuestView, contentRect: NSRect) {
        self.guestView = guestView
        let area = GuestArea(frame: guestView.frame)
        guestArea = area
        super.init(
            contentRect: contentRect, styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        area.isClickable = { [unowned self] in inputMode == .controlling }
        guestView.frame = area.bounds
        guestView.autoresizingMask = [.width, .height]
        area.addSubview(guestView)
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

    func releaseControl() {
        takesControlOnceKey = false
        guestView.releaseKeys()
        setInputMode(.watching)
        makeFirstResponder(nil)
    }

    private func setInputMode(_ mode: InputMode) {
        guard mode != inputMode else { return }
        inputMode = mode
        onInputModeChange?(mode)
    }

    override func becomeKey() {
        super.becomeKey()
        if takesControlOnceKey { takeControl() }
    }

    /// Turning to another app, another window or minimizing hands the desktop back to the agent.
    override func resignKey() {
        super.resignKey()
        releaseControl()
    }

    override func sendEvent(_ event: NSEvent) {
        guard inputMode == .watching, isAimedAtGuest(event) else { return super.sendEvent(event) }
        switch event.type {
        case .leftMouseDown, .leftMouseUp:
            // A click brings the app to the front only if AppKit gets to handle it. The guest area lets it
            // pass by the guest.
            super.sendEvent(event)
            if event.type == .leftMouseUp, event.clickCount == 2 { onControlRequest?() }
        default:
            break
        }
    }

    /// While controlling, shortcuts such as ⌘Q belong to the desktop on screen, not to this app's menu.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // The guest screen would take the shortcut if asked, so while watching nobody asks it.
        guard inputMode == .controlling else { return isGuestVisible ? false : super.performKeyEquivalent(with: event) }
        // Left to the menu, which hands back.
        if isControlShortcut(event) { return false }
        if !super.performKeyEquivalent(with: event) { guestView.keyDown(with: event) }
        return true
    }

    private var isGuestVisible: Bool { !guestView.isHiddenOrHasHiddenAncestor }

    private func isControlShortcut(_ event: NSEvent) -> Bool {
        event.charactersIgnoringModifiers?.lowercased() == Self.controlShortcut.key
            && event.modifierFlags.intersection([.control, .option, .command, .shift]) == Self.controlShortcut.modifiers
    }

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

/// Holds the guest screen, and is as good as absent for clicks while the person only watches.
private final class GuestArea: NSView {
    var isClickable: () -> Bool = { false }

    override func hitTest(_ point: NSPoint) -> NSView? { isClickable() ? super.hitTest(point) : nil }
}
