// Temporary: a Screen Sharing client that also moves the real pointer, told so on UDP port 5999 ("X Y BUTTONS" or "save NAME").
// client PASSWORD SECONDS PICTURE ENCODING...   compiled together with Sources/DesktopLink
import AppKit

@main enum Main {
    static func main() throws {
        let a = CommandLine.arguments
        let began = Date()
        func attempt() throws -> (LocalSocket, ScreenSize) {
            while true {
                let socket = try LocalSocket(port: 5900)
                do { return (socket, try ScreenLogin(account: "skydive-window", password: a[1]).perform(on: socket)) }
                catch LinkError.silent { print("SILENT after \(Int(Date().timeIntervalSince(began))) s, again"); fflush(stdout) }
            }
        }
        let (socket, size) = try attempt()
        print("logged in after \(Int(Date().timeIntervalSince(began))) s"); fflush(stdout)
        var message = Data([2, 0]); message.append(bigEndian: UInt16(a.count - 4))
        for e in a[4...] { message.append(bigEndian: Int32(e)!) }
        var whole = Data(); for v in [0, 0, size.width, size.height] { whole.append(bigEndian: UInt16(v)) }
        message.append(Data([9, 0, 0, 1])); message.append(bigEndian: UInt32(0)); message.append(whole); message.append(Data([3, 0]) + whole)
        try socket.write(message)
        var pixels = Data(count: size.width * size.height * 4), raw = 0
        let start = Date(), end = start.addingTimeInterval(Double(a[2])!)
        func say(_ s: String) { print(String(format: "%5.2f ", Date().timeIntervalSince(start)) + s); fflush(stdout) }
        func save(_ name: String) {
            let p = CGDataProvider(data: pixels as CFData)!
            let f = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
            let i = CGImage(width: size.width, height: size.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: f, provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
            try! NSBitmapImageRep(cgImage: i).representation(using: .jpeg, properties: [.compressionFactor: 0.7])!.write(to: URL(fileURLWithPath: a[3] + "/" + name + ".jpg"))
        }
        Thread.detachNewThread { Thread.sleep(until: end); say("raw rectangles: \(raw)"); exit(0) }
        Thread.detachNewThread {
            let u = Darwin.socket(AF_INET, SOCK_DGRAM, 0)
            var here = sockaddr_in(); here.sin_family = sa_family_t(AF_INET); here.sin_port = in_port_t(5999).bigEndian; here.sin_addr.s_addr = inet_addr("127.0.0.1")
            _ = withUnsafePointer(to: &here) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(u, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
            var buffer = [UInt8](repeating: 0, count: 200), told = 0
            while true {
                let n = recv(u, &buffer, 200, 0); guard n > 0 else { continue }
                let words = String(decoding: buffer[0..<n], as: UTF8.self).split(separator: " ").map(String.init)
                if words[0] == "save" { save(words[1]); say("saved \(words[1]), pointer messages: \(told)"); continue }
                told += 1; var m = Data([5, UInt8(words[2])!]); for w in words.prefix(2) { m.append(bigEndian: UInt16(w)!) }
                try? socket.write(m)
            }
        }
        while true {
            let type: UInt8 = try socket.readInteger()
            if type == 3 { _ = try socket.read(3); _ = try socket.read(Int(try socket.readInteger(UInt32.self))); continue }
            guard type == 0 else { say("message \(type)"); continue }
            _ = try socket.read(1)
            for _ in 0..<(try socket.readInteger(UInt16.self)) {
                let h = try socket.read(12); let v = (0..<4).map { Int(h.integer(at: $0 * 2, as: UInt16.self)) }; let e: Int32 = h.integer(at: 8)
                switch e {
                case 0:
                    raw += 1; let d = try socket.read(v[2] * v[3] * 4)
                    for r in 0..<v[3] { let t = ((v[1] + r) * size.width + v[0]) * 4, s = r * v[2] * 4; pixels.replaceSubrange(t..<t + v[2] * 4, with: d[s..<s + v[2] * 4]) }
                case 0x450:
                    let id: UInt32 = try socket.readInteger(), n: UInt32 = try socket.readInteger(); let d = try socket.read(Int(n))
                    say("shape \(v) id \(id) bytes \(n) \([UInt8](d.prefix(8)))")
                case 0x44c: say("position \(v)")
                case -232: say("standard position \(v)")
                case -239: _ = try socket.read(v[2] * v[3] * 4 + (v[2] + 7) / 8 * v[3]); say("standard shape \(v)")
                case -314: let k: Int32 = try socket.readInteger(); _ = try socket.read(v[2] * v[3] * 4); say("standard shape with alpha \(v) \(k)")
                default: say("unknown \(e) \(v)"); exit(1)
                }
            }
        }
    }
}
