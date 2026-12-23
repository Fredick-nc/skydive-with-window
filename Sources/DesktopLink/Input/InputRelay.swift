import CoreGraphics
import Foundation

/// Runs in the agent's login session and posts there what the app hands over: the events the agent meant for
/// its own desktop, and the person's while they are in control.
public final class InputRelay {
    private let path: String
    private let ownerID: uid_t
    private let programs = AgentPrograms()

    /// Only takes events from programs of `ownerID`, the person whose Mac this is.
    public init(path: String, ownerID: uid_t) {
        self.path = path
        self.ownerID = ownerID
    }

    public func run() throws -> Never {
        let listener = try listen()
        while true {
            // Without the app nobody keeps the agent's events away from the person, so the agent has to wait.
            programs.stop()
            guard isCalling(listener) else { continue }
            let caller = LocalSocket(descriptor: accept(listener, nil, nil))
            guard caller.peerUserID == ownerID else { continue }
            programs.goOn()
            serve(caller)
            // Stopped before the connection closes: that tells the app that it is safe to leave.
            programs.stop()
        }
    }

    private func serve(_ caller: LocalSocket) {
        while let message = try? InputMessage.receive(from: caller) {
            switch message {
            // At this level an event stays in the login session of the program that posts it.
            case .event(let event): event.renewed().post(tap: .cgSessionEventTap)
            case .logOut: programs.logOut()
            }
        }
    }

    private func listen() throws -> Int32 {
        unlink(path)
        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        var address = sockaddr_un(path: path)
        guard withSocketAddress(&address, { bind(listener, $0, $1) }) == 0, Darwin.listen(listener, 1) == 0,
              chmod(path, 0o666) == 0 // anyone may knock, `ownerID` decides who gets in
        else { throw LinkError.unexpected("socket \(errno)") }
        return listener
    }

    /// Waits up to a second.
    private func isCalling(_ listener: Int32) -> Bool {
        var request = pollfd(fd: listener, events: Int16(POLLIN), revents: 0)
        return poll(&request, 1, 1000) > 0
    }
}
