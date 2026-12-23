import CoreGraphics
import Foundation

/// A live copy of the screen of another login session on this Mac.
public final class ScreenConnection: @unchecked Sendable {
    public let size: ScreenSize

    private let socket: LocalSocket
    private let picture: Picture
    private let writes = DispatchQueue(label: "screen requests")

    /// Whether Screen Sharing is on.
    public static var isOffered: Bool { (try? LocalSocket(port: ScreenLogin.port)) != nil }

    /// Signs in. Blocks until the login session exists, which takes some seconds the first time.
    public init(account: String, password: String) throws {
        let socket = try LocalSocket(port: ScreenLogin.port)
        let size = try ScreenLogin(account: account, password: password).perform(on: socket)
        self.socket = socket
        self.size = size
        picture = Picture(size: size)
    }

    /// Starts the stream of changes. Both handlers are called on a background thread.
    public func start(onChange: @escaping () -> Void, onEnd: @escaping (Error) -> Void) {
        let thread = Thread { [socket, picture] in
            do {
                while true { if try Self.readMessage(from: socket, into: picture) { onChange() } }
            } catch {
                onEnd(error)
            }
        }
        thread.name = "screen"
        thread.start()
        setPaused(false)
    }

    /// While paused the Mac does not even capture the screen. What happens on it goes on.
    public func setPaused(_ isPaused: Bool) {
        var message = Data([9, 0, 0, 1]) // push changes by yourself, version 1
        message.append(bigEndian: isPaused ? UInt32.max : 0) // microseconds between them, or never
        message.append(wholeScreen)
        if !isPaused { message.append(Data([3, 0]) + wholeScreen) } // and everything once, now
        writes.async { [socket, message] in try? socket.write(message) }
    }

    public func currentPicture() -> CGImage? { picture.image() }

    public func close() { socket.shutDown() }

    private var wholeScreen: Data {
        var area = Data()
        for value in [0, 0, size.width, size.height] { area.append(bigEndian: UInt16(value)) }
        return area
    }

    // MARK: Messages

    /// Whether the message changed the picture.
    private static func readMessage(from socket: LocalSocket, into picture: Picture) throws -> Bool {
        switch try socket.readInteger(UInt8.self) {
        case 0:
            _ = try socket.read(1)
            for _ in 0..<(try socket.readInteger(UInt16.self)) { try picture.readRectangle(from: socket) }
            return true
        case 2: // a beep
            return false
        case 3: // the clipboard, which each account keeps to itself
            _ = try socket.read(3)
            _ = try socket.read(Int(try socket.readInteger(UInt32.self)))
            return false
        case let type:
            throw LinkError.unexpected("message \(type)")
        }
    }
}

/// The pixels, written by the reading thread and shown by the main one.
private final class Picture {
    private static let bytesPerPixel = 4

    private let size: ScreenSize
    private var pixels: Data
    private let lock = NSLock()

    init(size: ScreenSize) {
        self.size = size
        pixels = Data(count: size.width * size.height * Self.bytesPerPixel)
    }

    func readRectangle(from socket: LocalSocket) throws {
        let header = try socket.read(12)
        let (x, y, width, height) = (field(header, 0), field(header, 1), field(header, 2), field(header, 3))
        let encoding: Int32 = header.integer(at: 8)
        guard encoding == 0, x + width <= size.width, y + height <= size.height else {
            throw LinkError.unexpected("rectangle \([UInt8](header))")
        }
        // Received first and copied after, so that showing the picture never waits for the other side.
        let received = try socket.read(width * height * Self.bytesPerPixel)
        lock.withLock {
            let rowLength = width * Self.bytesPerPixel
            for row in 0..<height {
                let target = ((y + row) * size.width + x) * Self.bytesPerPixel
                let source = received.startIndex + row * rowLength
                pixels.replaceSubrange(target..<target + rowLength, with: received[source..<source + rowLength])
            }
        }
    }

    func image() -> CGImage? {
        // A copy of the pixels is only made when they change while the image is still in use.
        guard let provider = CGDataProvider(data: lock.withLock { pixels } as CFData) else { return nil }
        let format = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        return CGImage(
            width: size.width, height: size.height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: size.width * Self.bytesPerPixel, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: format,
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    private func field(_ header: Data, _ index: Int) -> Int { Int(header.integer(at: index * 2, as: UInt16.self)) }
}
