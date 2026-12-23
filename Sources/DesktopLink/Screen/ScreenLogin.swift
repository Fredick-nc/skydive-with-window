import CommonCrypto
import CryptoKit
import Foundation

public struct ScreenSize: Equatable, Sendable {
    public let width: Int
    public let height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }
}

/// Logs in to this Mac's Screen Sharing and asks for a login session of the account's own, next to the one
/// of the person who sits at the Mac.
///
/// The protocol is VNC (RFB) with two additions by Apple: signing in with a macOS account, and the question
/// whose screen to show. docs/design.md describes the messages.
struct ScreenLogin {
    static let port: UInt16 = 5900

    /// Apple's name for "sign in with a macOS account".
    private static let accountSecurity: UInt8 = 30
    /// A shared connection, and the client can answer the question whose screen to show.
    private static let clientInit: UInt8 = 0xC1
    private static let ownSession: UInt8 = 2

    /// macOS answers at once or, now and then since version 26, never. Then a new connection helps.
    private static let answerLimit = 20
    /// Logging an account in for the first time takes minutes on a slow Mac.
    private static let sessionLimit = 300

    let account: String
    let password: String

    func perform(on socket: LocalSocket) throws -> ScreenSize {
        socket.limitWaiting(to: Self.answerLimit)
        defer { socket.limitWaiting(to: 0) }
        _ = try socket.read(12)
        try socket.write(Data("RFB 003.889\n".utf8))
        let key = try signIn(on: socket)

        try socket.write(Data([Self.clientInit]))
        let size = ScreenSize(width: Int(try socket.readInteger(UInt16.self)), height: Int(try socket.readInteger(UInt16.self)))
        _ = try socket.read(16) // pixel format, which is set below
        let name = try socket.read(Int(try socket.readInteger(UInt32.self)))
        let flags = ServerFlags(rawValue: name.integer(at: 2))
        if flags.contains(.captureNotPermitted) { throw LinkError.screenNotShared }
        if flags.contains(.asksWhoseScreen) { try askForOwnSession(on: socket, key: key) }

        try socket.write(Self.pixelFormat + Self.encodings)
        return size
    }

    // MARK: Signing in

    /// Returns the key both sides have agreed on.
    private func signIn(on socket: LocalSocket) throws -> Data {
        let offered = try socket.read(Int(try socket.readInteger(UInt8.self)))
        guard offered.contains(Self.accountSecurity) else { throw LinkError.unexpected("sign-in methods \([UInt8](offered))") }
        try socket.write(Data([Self.accountSecurity]))

        var generator = Data()
        generator.append(bigEndian: try socket.readInteger(UInt16.self))
        let length = Int(try socket.readInteger(UInt16.self))
        let power = ModularPower(modulus: try socket.read(length))
        let serverKey = try socket.read(length)
        let secret = Data((0..<64).map { _ in UInt8.random(in: 0...255) })
        let key = Data(Insecure.MD5.hash(data: power(serverKey, secret)))

        try socket.write(try credentials(encryptedWith: key) + power(generator, secret))
        guard try socket.readInteger(UInt32.self) == 0 else { throw LinkError.accessDenied }
        return key
    }

    private func credentials(encryptedWith key: Data) throws -> Data {
        // The rest of each field is random, so that equal passwords do not look equal.
        let fields = [account, password].map { text -> Data in
            let bytes = Data(text.utf8.prefix(63)) + [0]
            return bytes + (bytes.count..<64).map { _ in UInt8.random(in: 0...255) }
        }
        return try Self.encrypt(fields[0] + fields[1], key: key)
    }

    static func encrypt(_ plain: Data, key: Data) throws -> Data {
        var result = Data(count: plain.count)
        let status = result.withUnsafeMutableBytes { output in
            plain.withUnsafeBytes { input in
                key.withUnsafeBytes { key in
                    CCCrypt(
                        CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionECBMode), key.baseAddress, key.count, nil,
                        input.baseAddress, input.count, output.baseAddress, output.count, nil)
                }
            }
        }
        guard status == kCCSuccess else { throw LinkError.unexpected("encryption \(status)") }
        return result
    }

    // MARK: Whose screen

    private struct ServerFlags: OptionSet {
        let rawValue: UInt32
        static let asksWhoseScreen = ServerFlags(rawValue: 0x04)
        static let captureNotPermitted = ServerFlags(rawValue: 0x08)
    }

    private func askForOwnSession(on socket: LocalSocket, key: Data) throws {
        _ = try socket.read(Int(try socket.readInteger(UInt16.self))) // who sits at the Mac, and what may be asked
        socket.limitWaiting(to: Self.sessionLimit)
        var request = Data()
        request.append(bigEndian: UInt16(2)) // version
        request.append(bigEndian: UInt32(0))
        request.append(contentsOf: [Self.ownSession, 0])
        request.append(Data("Skydive Window".utf8) + Data(count: 50)) // the client's name, in 64 bytes
        request.append(try credentials(encryptedWith: key))
        var message = Data()
        message.append(bigEndian: UInt16(request.count))
        try socket.write(message + request)

        let answer = try socket.read(Int(try socket.readInteger(UInt16.self)))
        guard answer.count > 2, answer[answer.startIndex + 2] == 0 else { throw LinkError.accessDenied }
    }

    // MARK: Picture format

    /// 32 bits per pixel, blue first: what Core Graphics shows without converting.
    private static let pixelFormat = Data([0, 0, 0, 0, 32, 24, 0, 1, 0, 255, 0, 255, 0, 255, 16, 8, 0, 0, 0, 0])
    /// Uncompressed only. The picture never leaves the Mac, so packing it would just cost time twice.
    private static let encodings = Data([2, 0, 0, 1, 0, 0, 0, 0])
}
