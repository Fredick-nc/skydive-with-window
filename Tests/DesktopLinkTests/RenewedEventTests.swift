import AppKit
import XCTest
@testable import DesktopLink

final class RenewedEventTests: XCTestCase {
    func testAClickSaysTheSameButNotWhoItWasFor() throws {
        let click = try XCTUnwrap(CGEvent(
            mouseEventSource: nil, mouseType: .otherMouseDown, mouseCursorPosition: CGPoint(x: 5, y: 6), mouseButton: .center))
        click.setIntegerValueField(.mouseEventClickState, value: 2)
        click.setIntegerValueField(.mouseEventWindowUnderMousePointer, value: 77)
        click.setIntegerValueField(.eventSourceUserData, value: 4242)
        click.flags = .maskShift
        let renewed = click.renewed()
        XCTAssertEqual(renewed.type, .otherMouseDown)
        XCTAssertEqual(renewed.location, CGPoint(x: 5, y: 6))
        XCTAssertEqual(renewed.getIntegerValueField(.mouseEventButtonNumber), 2)
        XCTAssertEqual(renewed.getIntegerValueField(.mouseEventClickState), 2)
        XCTAssertEqual(renewed.getIntegerValueField(.mouseEventWindowUnderMousePointer), 0)
        XCTAssertEqual(renewed.getIntegerValueField(.eventSourceUserData), 4242, "without its mark an agent takes it for the person's")
        XCTAssertTrue(renewed.flags.contains(.maskShift))
    }

    func testBringingThePointerBackKeepsTheButtonDown() throws {
        for (type, move) in [(CGEventType.mouseMoved, CGEventType.mouseMoved), (.leftMouseUp, .mouseMoved), (.rightMouseDown, .rightMouseDragged)] {
            let event = try XCTUnwrap(CGEvent(
                mouseEventSource: nil, mouseType: type, mouseCursorPosition: CGPoint(x: 5, y: 6), mouseButton: .right))
            event.setIntegerValueField(.eventSourceUserData, value: 4242)
            let back = try XCTUnwrap(event.moveToSamePlace())
            XCTAssertEqual(back.type, move)
            XCTAssertEqual(back.location, CGPoint(x: 5, y: 6))
            XCTAssertEqual(back.getIntegerValueField(.eventSourceUserData), 4242, "without its mark an agent takes it for the person's")
        }
    }

    func testTextStaysAsTyped() throws {
        let key = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: 8, keyDown: true))
        key.keyboardSetUnicodeString(stringLength: 1, unicodeString: Array("ç".utf16))
        let renewed = key.renewed()
        XCTAssertEqual(renewed.getIntegerValueField(.keyboardEventKeycode), 8)
        XCTAssertEqual(NSEvent(cgEvent: renewed)?.characters, "ç")
    }

    func testScrollingGoesAsFar() throws {
        let scroll = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: -12, wheel2: 5, wheel3: 0))
        let renewed = scroll.renewed()
        for field in [CGEventField.scrollWheelEventPointDeltaAxis1, .scrollWheelEventPointDeltaAxis2, .scrollWheelEventIsContinuous] {
            XCTAssertEqual(renewed.getIntegerValueField(field), scroll.getIntegerValueField(field))
        }
    }
}
