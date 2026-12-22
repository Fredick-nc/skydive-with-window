import AppKit
import XCTest
@testable import SkydiveWindow

/// Stands in for the agent's desktop. What really gets through to it is measured by Tests/EndToEnd/Isolation.
private final class ProbeScreen: NSView, GuestView {
    var acceptsInput = false
    var keys: [String?] = []

    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) { keys.append(event.characters) }
}

/// Test processes rarely get to the front, so being key is simulated.
private final class KeyableWindow: DesktopWindow {
    var isKey = true
    override var isKeyWindow: Bool { isKey }
}

@MainActor
final class DesktopWindowTests: XCTestCase {
    private var probe: ProbeScreen!
    private var window: KeyableWindow!

    override func setUp() async throws {
        NSApplication.shared.setActivationPolicy(.regular)
        probe = ProbeScreen(frame: NSRect(x: 0, y: 0, width: 400, height: 250))
        window = KeyableWindow(guestView: probe, contentRect: NSRect(x: 200, y: 200, width: 400, height: 300))
        window.contentView?.addSubview(probe)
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

    func testTheGateIsOpenOnlyWhileControlling() {
        XCTAssertFalse(probe.acceptsInput)
        window.takeControl()
        XCTAssertTrue(probe.acceptsInput)
        XCTAssertTrue(window.firstResponder === probe)
        window.releaseControl()
        XCTAssertFalse(probe.acceptsInput)
        XCTAssertFalse(window.firstResponder === probe)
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
        window.miniaturize(nil)
        XCTAssertEqual(window.inputMode, .watching)
    }

    func testShortcutsGoToTheDesktopBeingControlledExceptTheOneThatHandsBack() {
        XCTAssertFalse(window.performKeyEquivalent(with: key("q", .command)))
        XCTAssertEqual(probe.keys, [])
        window.takeControl()
        XCTAssertTrue(window.performKeyEquivalent(with: key("q", .command)))
        XCTAssertEqual(probe.keys, ["q"])
        XCTAssertTrue(window.performKeyEquivalent(with: key("h", [.control, .option, .command])))
        XCTAssertEqual(probe.keys, ["q"])
        XCTAssertEqual(window.inputMode, .watching)
    }

    func testNothingToControlWhileTheScreenIsHidden() {
        probe.isHidden = true
        window.takeControl()
        XCTAssertEqual(window.inputMode, .watching)
    }
}
