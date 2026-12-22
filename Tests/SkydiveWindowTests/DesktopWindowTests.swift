import AppKit
import XCTest
@testable import SkydiveWindow

/// Stands in for the agent's desktop: listens to the pointer everywhere, always, and records what arrives.
private final class ProbeScreen: NSView, GuestView {
    var received: [NSEvent.EventType] = []
    var keyReleases = 0

    func releaseKeys() { keyReleases += 1 }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways], owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        if received.isEmpty { print("DEBUG moved window=\(event.window as Any) at=\(event.locationInWindow)\n" + Thread.callStackSymbols.map { "DEBUG " + $0 }.joined(separator: "\n")) } // TEMPORARY
        received.append(event.type)
    }
    override func mouseEntered(with event: NSEvent) { received.append(event.type) }
    override func mouseExited(with event: NSEvent) { received.append(event.type) }
    override func cursorUpdate(with event: NSEvent) { received.append(event.type) }
    override func mouseDown(with event: NSEvent) { received.append(event.type) }
    override func mouseUp(with event: NSEvent) { received.append(event.type) }
    override func scrollWheel(with event: NSEvent) { received.append(event.type) }
    override func keyDown(with event: NSEvent) { received.append(event.type) }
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
        window.contentView?.addSubview(window.guestArea)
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

    func testWatchingKeepsClicksAndKeysFromTheAgent() {
        window.makeFirstResponder(probe)
        click(at: onScreen)
        window.sendEvent(key("a"))
        XCTAssertFalse(window.performKeyEquivalent(with: key("q", .command)))
        XCTAssertEqual(probe.received, [])
    }

    func testControllingPassesThem() {
        window.takeControl()
        click(at: onScreen)
        window.sendEvent(key("a"))
        XCTAssertEqual(probe.received, [.leftMouseDown, .leftMouseUp, .keyDown])
    }

    func testShortcutsGoToTheDesktopBeingControlledNotToThisApp() {
        window.takeControl()
        XCTAssertTrue(window.performKeyEquivalent(with: key("q", .command)))
        XCTAssertEqual(probe.received, [.keyDown])
    }

    func testDoubleClickOnTheScreenAsksForControl() {
        var requests = 0
        window.onControlRequest = { requests += 1 }
        click(at: onScreen)
        click(at: besideScreen, clicks: 2)
        XCTAssertEqual(requests, 0)
        click(at: onScreen, clicks: 2)
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(probe.received, [])
    }

    func testLeavingTheWindowHandsBack() {
        window.takeControl()
        XCTAssertEqual(window.inputMode, .controlling)
        window.resignKey()
        XCTAssertEqual(window.inputMode, .watching)
        XCTAssertFalse(window.firstResponder === probe)
        XCTAssertEqual(probe.keyReleases, 1, "keys still held must not stay down over there")
    }

    func testControlWaitsUntilTheWindowIsKey() {
        window.isKey = false
        window.takeControl()
        XCTAssertEqual(window.inputMode, .watching)
        window.isKey = true
        window.becomeKey()
        XCTAssertEqual(window.inputMode, .controlling)
    }

    func testOneShortcutIsLeftForHandingBack() {
        window.takeControl()
        XCTAssertFalse(window.performKeyEquivalent(with: key("h", [.control, .option, .command])))
        XCTAssertEqual(probe.received, [])
    }

    func testNothingToControlWhileTheScreenIsHidden() {
        probe.isHidden = true
        window.takeControl()
        XCTAssertEqual(window.inputMode, .watching)
    }

    // MARK: Real pointer

    /// Moves the Mac's real pointer, so it only runs where nobody is using it (CI sets the variable).
    func testRealPointerPassingOverTheWindowReachesTheAgentOnlyWhileControlling() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LIVE_POINTER_TESTS"] == "1", "moves the real pointer")
        NSApp.finishLaunching()
        NSApp.activate()
        pumpEvents()

        sweepPointerAcrossScreen()
        XCTAssertEqual(probe.received.map(\.rawValue), [], "watching")

        window.makeKeyAndOrderFront(nil)
        window.takeControl()
        sweepPointerAcrossScreen()
        XCTAssertTrue(probe.received.contains(.mouseMoved), "controlling, received \(probe.received)")
    }

    private func sweepPointerAcrossScreen() {
        let height = NSScreen.screens[0].frame.height
        for step in stride(from: -40.0, through: 440, by: 20) {
            let point = window.convertPoint(toScreen: NSPoint(x: step, y: 100))
            CGEvent(mouseEventSource: nil, mouseType: .mouseMoved,
                    mouseCursorPosition: CGPoint(x: point.x, y: height - point.y), mouseButton: .left)?.post(tap: .cghidEventTap)
            pumpEvents(for: 0.02)
        }
        pumpEvents()
    }

    private func pumpEvents(for seconds: TimeInterval = 0.3) {
        let end = Date(timeIntervalSinceNow: seconds)
        while let event = NSApp.nextEvent(matching: .any, until: end, inMode: .default, dequeue: true) { NSApp.sendEvent(event) }
    }
}
