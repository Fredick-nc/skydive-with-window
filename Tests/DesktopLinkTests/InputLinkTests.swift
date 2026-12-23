import CoreGraphics
import XCTest
@testable import DesktopLink

final class InputLinkTests: XCTestCase {
    private let path = NSTemporaryDirectory() + "relay-\(getpid())"

    func testAnEventArrivesAsItWas() throws {
        let (sender, receiver) = try connectedPair()
        let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)!
        let text = Array("你好".utf16)
        event.keyboardSetUnicodeString(stringLength: text.count, unicodeString: text)
        event.flags = .maskShift
        event.setIntegerValueField(.eventSourceUserData, value: 4242)

        try InputMessage.event(event).send(to: sender)
        try InputMessage.logOut.send(to: sender)

        guard case .event(let received) = try InputMessage.receive(from: receiver) else { return XCTFail("not an event") }
        var length = 0
        var characters = [UniChar](repeating: 0, count: 8)
        received.keyboardGetUnicodeString(maxStringLength: 8, actualStringLength: &length, unicodeString: &characters)
        XCTAssertEqual(received.type, .keyDown)
        XCTAssertEqual(Array(characters.prefix(length)), text)
        XCTAssertTrue(received.flags.contains(.maskShift))
        XCTAssertEqual(received.getIntegerValueField(.eventSourceUserData), 4242, "Skydive recognizes its own events by this")
        guard case .logOut = try InputMessage.receive(from: receiver) else { return XCTFail("not the request to log out") }
    }

    func testThePointerIsBroughtBackAheadOfAClick() {
        let input = SessionInput()
        let (corner, place) = (CGPoint(x: 10, y: 10), CGPoint(x: 400, y: 300))
        func types(_ type: CGEventType, at isAt: CGPoint) -> [CGEventType] {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: place, mouseButton: .left)!
            event.setIntegerValueField(.eventSourceUserData, value: 4242)
            let events = input.complete(event, pointerIsAt: isAt)
            for event in events {
                XCTAssertEqual(event.location, place)
                XCTAssertEqual(event.getIntegerValueField(.eventSourceUserData), 4242, "without its mark an agent takes it for the person's")
            }
            return events.map(\.type)
        }
        XCTAssertEqual(types(.mouseMoved, at: corner), [.mouseMoved])
        XCTAssertEqual(types(.leftMouseDown, at: corner), [.mouseMoved, .leftMouseDown])
        XCTAssertEqual(types(.leftMouseUp, at: corner), [.leftMouseDragged, .leftMouseUp], "the button is still held")
        XCTAssertEqual(types(.leftMouseDown, at: place), [.leftMouseDown])

        let key = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: true)!
        XCTAssertEqual(input.complete(key, pointerIsAt: corner).map(\.location).first, place)
    }

    func testReadingEndsWhenTheOtherSideLeaves() throws {
        let (sender, receiver) = try connectedPair()
        sender.finishWriting()
        XCTAssertThrowsError(try InputMessage.receive(from: receiver)) { XCTAssertEqual($0 as? LinkError, .closed) }
    }

    func testWaitingForAnAnswerCanBeLimited() throws {
        let (sender, receiver) = try connectedPair()
        receiver.limitWaiting(to: 1)
        XCTAssertThrowsError(try receiver.read(1)) { XCTAssertEqual($0 as? LinkError, .silent) }
        receiver.limitWaiting(to: 0)
        try sender.write(Data([7]))
        XCTAssertEqual(try receiver.read(1), Data([7]))
    }

    func testTheLinkRefusesARelayOfAnotherAccount() throws {
        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        defer { close(listener); unlink(path) }
        unlink(path)
        var address = sockaddr_un(path: path)
        XCTAssertEqual(withSocketAddress(&address) { Darwin.bind(listener, $0, $1) }, 0)
        XCTAssertEqual(listen(listener, 1), 0)
        XCTAssertThrowsError(try InputLink(path: path, relayUserID: getuid() + 1).open {}) {
            XCTAssertEqual($0 as? LinkError, .accessDenied)
        }
    }

    func testNobodyListens() {
        XCTAssertThrowsError(try InputLink(path: path, relayUserID: getuid()).open {}) {
            XCTAssertEqual($0 as? LinkError, .notListening)
        }
    }

    private func connectedPair() throws -> (LocalSocket, LocalSocket) {
        var pair: [Int32] = [0, 0]
        XCTAssertEqual(socketpair(AF_UNIX, SOCK_STREAM, 0, &pair), 0)
        return (LocalSocket(descriptor: pair[0]), LocalSocket(descriptor: pair[1]))
    }
}
