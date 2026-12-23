import AppKit
import DesktopLink
import XCTest
@testable import SkydiveWindow

/// Test processes rarely get to the front, so being key is simulated.
private final class KeyableWindow: DesktopWindow {
    var isKey = true
    override var isKeyWindow: Bool { isKey }
}

@MainActor
final class DesktopWindowTests: XCTestCase {
    private var screen: DesktopScreen!
    private var window: KeyableWindow!

    override func setUp() async throws {
        NSApplication.shared.setActivationPolicy(.regular)
        screen = DesktopScreen(frame: NSRect(x: 0, y: 0, width: 400, height: 250))
        window = KeyableWindow(desktopScreen: screen, contentRect: NSRect(x: 200, y: 200, width: 400, height: 300))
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
        // Really minimizing takes a run loop. Tests/EndToEnd does it.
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

    func testOnlyInputWhileControllingIsPassedOnAndNothingStaysHeldDown() {
        var passedOn: [CGEvent] = []
        screen.onInput = { passedOn.append($0) }
        screen.keyDown(with: key("a"))
        XCTAssertEqual(passedOn.count, 0)

        window.takeControl()
        screen.keyDown(with: key("a"))
        XCTAssertEqual(passedOn.map(\.type), [.keyDown])
        window.releaseControl()
        XCTAssertEqual(passedOn.map(\.type), [.keyDown, .keyUp])
        screen.keyUp(with: key("a"))
        XCTAssertEqual(passedOn.count, 2)
    }

    func testPointsOnThePictureAreFoundOnTheDesktop() {
        // Twice as wide as needed, so there is an empty stripe on both sides.
        let bounds = NSRect(x: 0, y: 0, width: 1920, height: 540)
        let find = { DesktopScreen.desktopPoint(at: $0, in: bounds, desktop: ScreenSize(width: 1920, height: 1080)) }
        XCTAssertEqual(find(NSPoint(x: 960, y: 270)), CGPoint(x: 960, y: 540))
        XCTAssertEqual(find(NSPoint(x: 480, y: 540)), CGPoint(x: 0, y: 0))
        XCTAssertEqual(find(NSPoint(x: 0, y: 0)), CGPoint(x: 0, y: 1079))
        XCTAssertEqual(find(NSPoint(x: 1920, y: 540)), CGPoint(x: 1919, y: 0))
        let place = DesktopScreen.viewPoint(at: CGPoint(x: 300, y: 200), in: bounds, desktop: ScreenSize(width: 1920, height: 1080))
        XCTAssertEqual(find(place), CGPoint(x: 300, y: 200))
    }
}
