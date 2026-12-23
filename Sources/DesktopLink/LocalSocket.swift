import Foundation

public enum LinkError: Error, Equatable {
    /// Nobody answers: Screen Sharing is off, or the agent's login session has not started yet.
    case notListening
    /// It listens but has not said anything for too long.
    case silent
    /// Screen Sharing answers but was not turned on in System Settings, so macOS gives it no picture.
    case screenNotShared
    case accessDenied
    case closed
    case unexpected(String)
}

/// A connection to another process on this Mac. Never leaves the machine.
final class LocalSocket {
    let descriptor: Int32

    init(descriptor: Int32) {
        self.descriptor = descriptor
        var on: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    /// Whether a program listens there. Asks macOS and not the program, which would take it for a visitor.
    static func isTaken(port: UInt16) -> Bool {
        var address = sockaddr_in(port: port)
        let visitor = LocalSocket(descriptor: socket(AF_INET, SOCK_STREAM, 0))
        return withSocketAddress(&address) { bind(visitor.descriptor, $0, $1) } != 0 && errno == EADDRINUSE
    }

    convenience init(port: UInt16) throws {
        var address = sockaddr_in(port: port)
        self.init(descriptor: socket(AF_INET, SOCK_STREAM, 0))
        guard withSocketAddress(&address, { connect(descriptor, $0, $1) }) == 0 else { throw LinkError.notListening }
        var on: Int32 = 1
        setsockopt(descriptor, IPPROTO_TCP, TCP_NODELAY, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    convenience init(path: String) throws {
        var address = sockaddr_un(path: path)
        self.init(descriptor: socket(AF_UNIX, SOCK_STREAM, 0))
        guard withSocketAddress(&address, { connect(descriptor, $0, $1) }) == 0 else { throw LinkError.notListening }
    }

    deinit { close(descriptor) }

    /// Ends the conversation for both sides. Whoever is waiting in `read` gets `LinkError.closed`.
    func shutDown() { shutdown(descriptor, SHUT_RDWR) }

    /// The other side reads to the end and can still answer, or close.
    func finishWriting() { shutdown(descriptor, SHUT_WR) }

    /// The account the other end runs in. Only known for connections through a path.
    var peerUserID: uid_t? {
        var user = uid_t(), group = gid_t()
        return getpeereid(descriptor, &user, &group) == 0 ? user : nil
    }

    /// How many seconds `read` waits before it throws `LinkError.silent`. Zero, as at first: without a limit.
    func limitWaiting(to seconds: Int) {
        var limit = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &limit, socklen_t(MemoryLayout<timeval>.size))
    }

    func read(into buffer: UnsafeMutableRawBufferPointer) throws {
        var done = 0
        while done < buffer.count {
            let count = Darwin.read(descriptor, buffer.baseAddress! + done, buffer.count - done)
            if count < 0, errno == EINTR { continue }
            if count < 0, errno == EAGAIN { throw LinkError.silent }
            guard count > 0 else { throw LinkError.closed }
            done += count
        }
    }

    func read(_ count: Int) throws -> Data {
        var data = Data(count: count)
        try data.withUnsafeMutableBytes { try read(into: $0) }
        return data
    }

    func readInteger<Integer: FixedWidthInteger>(_: Integer.Type = Integer.self) throws -> Integer {
        var value = Integer.zero
        try withUnsafeMutableBytes(of: &value) { try read(into: $0) }
        return Integer(bigEndian: value)
    }

    func write(_ data: Data) throws {
        try data.withUnsafeBytes { bytes in
            var done = 0
            while done < bytes.count {
                let count = Darwin.write(descriptor, bytes.baseAddress! + done, bytes.count - done)
                if count < 0, errno == EINTR { continue }
                guard count > 0 else { throw LinkError.closed }
                done += count
            }
        }
    }
}

// MARK: Addresses

func withSocketAddress<Address, Result>(_ address: inout Address, _ body: (UnsafePointer<sockaddr>, socklen_t) -> Result) -> Result {
    withUnsafePointer(to: &address) { pointer in
        pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { body($0, socklen_t(MemoryLayout<Address>.size)) }
    }
}

extension sockaddr_in {
    init(port: UInt16) {
        self.init()
        sin_family = sa_family_t(AF_INET)
        sin_port = port.bigEndian
        sin_addr.s_addr = UInt32(INADDR_LOOPBACK).bigEndian
    }
}

extension sockaddr_un {
    init(path: String) {
        self.init()
        sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &sun_path) { field in
            precondition(path.utf8.count < field.count, "too long for a socket")
            field.copyBytes(from: path.utf8)
        }
    }
}

extension Data {
    mutating func append<Integer: FixedWidthInteger>(bigEndian value: Integer) {
        Swift.withUnsafeBytes(of: value.bigEndian) { append(contentsOf: $0) }
    }

    /// The big-endian integer at `offset`.
    func integer<Integer: FixedWidthInteger>(at offset: Int, as _: Integer.Type = Integer.self) -> Integer {
        dropFirst(offset).prefix(MemoryLayout<Integer>.size).reduce(0) { $0 << 8 | Integer($1) }
    }
}
