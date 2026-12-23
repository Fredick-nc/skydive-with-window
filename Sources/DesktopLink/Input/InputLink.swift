import CoreGraphics
import Foundation

/// The app's end of the way into the agent's login session. The other end is `InputRelay`.
///
/// While the link is open the agent's programs run, and when it closes they are stopped. So open it only
/// while an `InputGuard` stands.
public final class InputLink: @unchecked Sendable {
    private let path: String
    private let relayUserID: uid_t
    /// Keeps the order, and keeps a slow reader from holding up the thread the events come from.
    private let queue = DispatchQueue(label: "input link", qos: .userInteractive)
    private var socket: LocalSocket?
    private let openings = DispatchGroup()

    public init(path: String, relayUserID: uid_t) {
        self.path = path
        self.relayUserID = relayUserID
    }

    /// `onEnd` is called on a background thread once the link has ended, for whatever reason.
    public func open(onEnd: @escaping () -> Void) throws {
        let socket = try LocalSocket(path: path)
        guard socket.peerUserID == relayUserID else { throw LinkError.accessDenied }
        queue.sync { self.socket = socket }
        openings.enter()
        let thread = Thread { [openings] in
            // The relay never says anything, so this returns when it closes the connection.
            _ = try? socket.read(1)
            openings.leave()
            onEnd()
        }
        thread.name = "input link"
        thread.start()
    }

    /// Events are dropped while the link is closed.
    public func send(_ event: CGEvent) { send(.event(event)) }

    /// Ends the agent's login session with everything in it.
    public func logOut() { send(.logOut) }

    /// Returns once the agent's programs have stopped.
    public func close() async {
        queue.async { [self] in
            socket?.finishWriting()
            socket = nil
        }
        await withCheckedContinuation { stopped in openings.notify(queue: queue) { stopped.resume() } }
    }

    private func send(_ message: InputMessage) {
        queue.async { [self] in
            if let socket { try? message.send(to: socket) }
        }
    }
}
