import CoreGraphics
import Foundation

/// What the app sends to the relay in the agent's login session.
enum InputMessage {
    case event(CGEvent)
    case logOut

    private enum Kind: UInt8 { case event = 1, logOut }

    /// Agents tell their own events from a person's by these, and `CGEvent.data` leaves them out.
    private static let originFields: [CGEventField] = [.eventSourceUserData, .eventSourceUnixProcessID]

    func send(to socket: LocalSocket) throws {
        switch self {
        case .event(let event):
            guard let data = event.data as Data? else { return }
            var message = Data([Kind.event.rawValue])
            for field in Self.originFields { message.append(bigEndian: event.getIntegerValueField(field)) }
            message.append(bigEndian: UInt32(data.count))
            try socket.write(message + data)
        case .logOut:
            try socket.write(Data([Kind.logOut.rawValue]))
        }
    }

    static func receive(from socket: LocalSocket) throws -> InputMessage {
        switch Kind(rawValue: try socket.readInteger()) {
        case .event:
            let origin = try Self.originFields.map { ($0, try socket.readInteger(Int64.self)) }
            let data = try socket.read(Int(try socket.readInteger(UInt32.self)))
            guard let event = CGEvent(withDataAllocator: nil, data: data as CFData) else { throw LinkError.unexpected("event") }
            for (field, value) in origin { event.setIntegerValueField(field, value: value) }
            return .event(event)
        case .logOut:
            return .logOut
        case nil:
            throw LinkError.unexpected("input message")
        }
    }
}
