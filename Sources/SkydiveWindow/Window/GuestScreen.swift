import Virtualization

/// The desktop's screen. Knows which keys are down over there, because a release that happens after control
/// was handed back never arrives, and the agent would go on typing with Shift or Command held.
class GuestScreen: VZVirtualMachineView, GuestView {
    private static let capsLock: UInt16 = 57
    private var pressedKeys: Set<UInt16> = []
    private var usedModifiers: Set<UInt16> = []

    override func keyDown(with event: NSEvent) {
        pressedKeys.insert(event.keyCode)
        super.keyDown(with: event)
    }

    override func keyUp(with event: NSEvent) {
        pressedKeys.remove(event.keyCode)
        super.keyUp(with: event)
    }

    override func flagsChanged(with event: NSEvent) {
        // Caps Lock is not held but switched.
        if event.keyCode != Self.capsLock { usedModifiers.insert(event.keyCode) }
        super.flagsChanged(with: event)
    }

    func releaseKeys() {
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
