import AppKit
import XCTest
@testable import SkydiveWindow

/// Test processes rarely get to the front, so being key is simulated.
private final class KeyableWindow: DesktopWindow {
    var isKey = true
    override var isKeyWindow: Bool { isKey }
}

@MainActor
final class DesktopWindowTests: XCTestCase {
    private var screen: GuestScreen!
    private var window: KeyableWindow!

    override func setUp() async throws {
        NSApplication.shared.setActivationPolicy(.regular)
        screen = GuestScreen(frame: NSRect(x: 0, y: 0, width: 400, height: 250))
        window = KeyableWindow(guestScreen: screen, contentRect: NSRect(x: 200, y: 200, width: 400, height: 300))
        window.contentView?.addSubview(screen)
        window.makeKeyAndOrderFront(nil)
    }

    override func tearDown() async throws {
        window.orderOut(nil)
    }

    // MARK: Synthetic events

    private let onScreen = NSPoint(x: 200, y: 100)
    private let besideScreen = NSPoint(x: 200, y: 280)

    private func mouse(_ type: NSEvent.EventType, at point: NSPoint, clicks: Int = 1) -> NSEvent {
        NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)!
    }

    private func key(_ characters: String, _ modifiers: NSEvent.ModifierFlags = []) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: characters, charactersIgnoringModifiers: characters,
            isARepeat: false, keyCode: 0)!
    }

    private func click(at point: NSPoint, clicks: Int = 1) {
        window.sendEvent(mouse(.leftMouseDown, at: point, clicks: clicks))
        window.sendEvent(mouse(.leftMouseUp, at: point, clicks: clicks))
    }

    func testTheScreenIsOutOfReachUnlessControlling() {
        XCTAssertNil(screen.hitTest(onScreen))
        XCTAssertFalse(screen.acceptsFirstResponder)
        window.takeControl()
        XCTAssertNotNil(screen.hitTest(onScreen))
        XCTAssertTrue(window.firstResponder === screen)
        window.releaseControl()
        XCTAssertNil(screen.hitTest(onScreen))
        XCTAssertFalse(window.firstResponder === screen)
    }

    func testDoubleClickOnTheScreenAsksForControl() {
        var requests = 0
        window.onControlRequest = { requests += 1 }
        click(at: onScreen)
        click(at: besideScreen, clicks: 2)
        XCTAssertEqual(requests, 0)
        click(at: onScreen, clicks: 2)
        XCTAssertEqual(requests, 1)
    }

    func testControlWaitsUntilTheWindowIsKey() {
        window.isKey = false
        window.takeControl()
        XCTAssertEqual(window.inputMode, .watching)
        window.isKey = true
        window.becomeKey()
        XCTAssertEqual(window.inputMode, .controlling)
    }

    func testLeavingTheWindowHandsBack() {
        window.takeControl()
        window.resignKey()
        XCTAssertEqual(window.inputMode, .watching)
    }

    func testMinimizingHandsBack() {
        window.takeControl()
        // Really minimizing takes a run loop. Tests/EndToEnd/Isolation does it.
        NotificationCenter.default.post(name: NSWindow.willMiniaturizeNotification, object: window)
        XCTAssertEqual(window.inputMode, .watching)
    }

    func testShortcutsGoToTheDesktopWhileControllingExceptTheOneThatHandsBack() {
        XCTAssertFalse(window.performKeyEquivalent(with: key("q", .command)))
        window.takeControl()
        XCTAssertTrue(window.performKeyEquivalent(with: key("q", .command)))
        XCTAssertEqual(window.inputMode, .controlling)
        XCTAssertTrue(window.performKeyEquivalent(with: key("h", [.control, .option, .command])))
        XCTAssertEqual(window.inputMode, .watching)
    }

    func testNothingToControlWhileTheScreenIsHidden() {
        screen.isHidden = true
        window.takeControl()
        XCTAssertEqual(window.inputMode, .watching)
    }
}
