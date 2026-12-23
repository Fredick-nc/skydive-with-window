import CoreGraphics
import Foundation

/// Keeps the mouse and keyboard events of another account away from the person at the Mac.
///
/// An event that a program posts at the hardware level always goes to the login session on the Mac's own
/// screen, even if the program runs in a different one. So the agent, on its desktop, would move the person's
/// pointer. Such events tell which account or program they come from. The guard takes them out before they have any effect
/// and passes them on, to be posted again where they belong.
public final class InputGuard: @unchecked Sendable {
    private let userID: uid_t
    private let handOver: (CGEvent) -> Void
    private var tap: CFMachPort?

    /// `handOver` is called on the guard's own thread and must not block: every event on this Mac passes there.
    public init(against userID: uid_t, handOver: @escaping (CGEvent) -> Void) {
        self.userID = userID
        self.handOver = handOver
    }

    /// Returns false without the Accessibility permission.
    public func start() -> Bool {
        let tap = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: .max,
            callback: { _, type, event, context in
                let inputGuard = Unmanaged<InputGuard>.fromOpaque(context!).takeUnretainedValue()
                return inputGuard.letsPass(type, event) ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return false }
        self.tap = tap

        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        let thread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            // Ends when the tap is invalidated: a run loop without sources returns.
            CFRunLoopRun()
        }
        thread.name = "input guard"
        thread.qualityOfService = .userInteractive
        thread.start()
        return true
    }

    /// False once the person has taken the permission back.
    public var isStanding: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

    public func stop() {
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
    }

    private func letsPass(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput, let tap {
            CGEvent.tapEnable(tap: tap, enable: true)
            return true
        }
        // Posting to one login session leaves such an event without content here. Handing it over would post again.
        guard type != .null, isFromOtherAccount(event) else { return true }
        handOver(event)
        return false
    }

    private func isFromOtherAccount(_ event: CGEvent) -> Bool {
        let sender = event.getIntegerValueField(.eventSourceUserID)
        if sender == Int64(userID) { return true }
        // An event posted with IOHIDPostEvent only tells the program. One of a real mouse tells neither.
        let program = pid_t(event.getIntegerValueField(.eventSourceUnixProcessID))
        return sender == 0 && program != 0 && owner(of: program) == userID
    }

    private func owner(of program: pid_t) -> uid_t? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, program]
        return sysctl(&name, 4, &info, &size, nil, 0) == 0 && size > 0 ? info.kp_eproc.e_ucred.cr_uid : nil
    }
}

extension CGEvent {
    /// Whether it says where the pointer is.
    public var isFromMouse: Bool {
        switch type {
        case .keyDown, .keyUp, .flagsChanged: false
        default: true
        }
    }
}
