import CoreGraphics
import Foundation

/// What the app sends to the relay in the agent's login session.
enum InputMessage {
    case event(CGEvent)
    case logOut

    private enum Kind: UInt8 { case event = 1, logOut }

    /// The mark by which agents know their own events. `CGEvent.data` leaves it out.
    private static let mark = CGEventField.eventSourceUserData

    func send(to socket: LocalSocket) throws {
        switch self {
        case .event(let event):
            guard let data = event.data as Data? else { return }
            var message = Data([Kind.event.rawValue])
            message.append(bigEndian: event.getIntegerValueField(Self.mark))
            message.append(bigEndian: UInt32(data.count))
            try socket.write(message + data)
        case .logOut:
            try socket.write(Data([Kind.logOut.rawValue]))
        }
    }

    static func receive(from socket: LocalSocket) throws -> InputMessage {
        switch Kind(rawValue: try socket.readInteger()) {
        case .event:
            let mark = try socket.readInteger(Int64.self)
            let data = try socket.read(Int(try socket.readInteger(UInt32.self)))
            guard let event = CGEvent(withDataAllocator: nil, data: data as CFData) else { throw LinkError.unexpected("event") }
            event.setIntegerValueField(Self.mark, value: mark)
            return .event(event)
        case .logOut:
            return .logOut
        case nil:
            throw LinkError.unexpected("input message")
        }
    }
}
