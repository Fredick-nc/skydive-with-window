// Proves the app's central promise with a real virtual machine, the app's real window and the Mac's real
// pointer: a person moving over the window does not disturb the desktop inside, and minimizing does not pause it.
//
// The guest is a tiny Linux, because CI Macs that can run virtual machines are Intel and cannot host macOS.
// It takes the same path as macOS would: NSWindow, VZVirtualMachineView, virtual input device.
//
// Usage: EndToEnd <directory with vmlinuz and initrd>. Moves the pointer, so do not run it on a Mac in use.

import AppKit
import Virtualization

/// What the guest prints on its console.
final class GuestConsole: @unchecked Sendable {
    let pipe = Pipe()
    private let lock = NSLock()
    private var text = ""

    init() {
        pipe.fileHandleForReading.readabilityHandler = { [self] handle in
            let chunk = String(decoding: handle.availableData, as: UTF8.self)
            lock.withLock { text += chunk }
        }
    }

    private var beats: [Substring] { lock.withLock { text }.split(whereSeparator: \.isNewline).filter { $0.hasSuffix("events") } }
    var heartbeats: Int { beats.count }
    /// Input events that have reached the guest so far.
    var inputEvents: Int { beats.last.flatMap { Int($0.split(separator: " ")[1]) } ?? 0 }
}

@MainActor
func makeMachine(guest: URL, console: GuestConsole) throws -> VZVirtualMachine {
    let bootLoader = VZLinuxBootLoader(kernelURL: guest.appendingPathComponent("vmlinuz"))
    bootLoader.initialRamdiskURL = guest.appendingPathComponent("initrd")
    bootLoader.commandLine = "console=hvc0 quiet fbcon=nodefer"
    let serial = VZVirtioConsoleDeviceSerialPortConfiguration()
    serial.attachment = VZFileHandleSerialPortAttachment(fileHandleForReading: nil, fileHandleForWriting: console.pipe.fileHandleForWriting)
    let graphics = VZVirtioGraphicsDeviceConfiguration()
    graphics.scanouts = [VZVirtioGraphicsScanoutConfiguration(widthInPixels: 1280, heightInPixels: 800)]

    let configuration = VZVirtualMachineConfiguration()
    configuration.bootLoader = bootLoader
    configuration.cpuCount = 1 // CI Macs are virtual machines themselves and stall with more
    configuration.memorySize = 512 << 20
    configuration.serialPorts = [serial]
    configuration.graphicsDevices = [graphics]
    configuration.keyboards = [VZUSBKeyboardConfiguration()]
    configuration.pointingDevices = [VZUSBScreenCoordinatePointingDeviceConfiguration()]
    try configuration.validate()
    return VZVirtualMachine(configuration: configuration)
}

/// Starting a virtual machine on a CI Mac, itself one, fails now and then for no reason of ours.
@MainActor
func startMachine(guest: URL, console: GuestConsole) async throws -> VZVirtualMachine {
    for _ in 1...4 {
        let machine = try makeMachine(guest: guest, console: console)
        if (try? await machine.start()) != nil { return machine }
        try await wait(5)
    }
    let machine = try makeMachine(guest: guest, console: console)
    try await machine.start()
    return machine
}

@MainActor
func wait(_ seconds: TimeInterval, until done: () -> Bool = { false }) async throws {
    let end = Date(timeIntervalSinceNow: seconds)
    while !done(), Date() < end { try await Task.sleep(for: .milliseconds(20)) }
}

enum Key: CGKeyCode {
    case a = 0, h = 4, command = 55, shift = 56, option = 58, control = 59

    func press(_ isDown: Bool, flags: CGEventFlags = []) {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: rawValue, keyDown: isDown)
        event?.flags = flags
        event?.post(tap: .cghidEventTap)
    }
}

/// The Mac's own pointer, moved the way a hand on the mouse would.
@MainActor
struct Pointer {
    let window: NSWindow

    /// Sends one event at a place between the bottom left (0) and the top right (1) of the window's content.
    private func post(_ type: CGEventType, at fraction: Double, clicks: Int64 = 0) async throws {
        let frame = window.contentRect(forFrameRect: window.frame)
        let point = CGPoint(
            x: frame.minX + frame.width * fraction,
            y: NSScreen.screens[0].frame.height - (frame.minY + frame.height * fraction))
        let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
        event?.setIntegerValueField(.mouseEventClickState, value: clicks)
        event?.post(tap: .cghidEventTap)
        try await wait(0.03)
    }

    func crossWindow() async throws {
        for step in 0...20 { try await post(.mouseMoved, at: Double(step) / 20) }
        try await wait(1)
    }

    func click(times: Int64 = 1) async throws {
        try await post(.mouseMoved, at: 0.5)
        for count in 1...times {
            try await post(.leftMouseDown, at: 0.5, clicks: count)
            try await post(.leftMouseUp, at: 0.5, clicks: count)
        }
        try await wait(1)
    }
}

final class LoggedScreen: GuestScreen { // TEMPORARY
    var counts: [String: Int] = [:]
    func log(_ e: NSEvent, _ name: String = #function) {
        let key = "\((window as! DesktopWindow).inputMode) \(name) type=\(e.type.rawValue)"
        counts[key, default: 0] += 1
        if counts[key] == 1 { print("DEBUG \(key) in window=\(e.window != nil)\n" + Thread.callStackSymbols.prefix(14).map { "DEBUG   " + $0 }.joined(separator: "\n")) }
    }
    override func mouseMoved(with e: NSEvent) { log(e); super.mouseMoved(with: e) }
    override func mouseEntered(with e: NSEvent) { log(e); super.mouseEntered(with: e) }
    override func mouseExited(with e: NSEvent) { log(e); super.mouseExited(with: e) }
    override func cursorUpdate(with e: NSEvent) { log(e); super.cursorUpdate(with: e) }
    override func mouseDown(with e: NSEvent) { log(e); super.mouseDown(with: e) }
    override func mouseUp(with e: NSEvent) { log(e); super.mouseUp(with: e) }
    override func flagsChanged(with e: NSEvent) { log(e); super.flagsChanged(with: e) }
    override func keyDown(with e: NSEvent) { log(e); super.keyDown(with: e) }
    override func performKeyEquivalent(with e: NSEvent) -> Bool { log(e); return super.performKeyEquivalent(with: e) }
    override func updateTrackingAreas() { super.updateTrackingAreas(); print("DEBUG areas \(trackingAreas) subviews \(subviews.map { "\($0) \($0.frame) \($0.trackingAreas)" })") }
}

@MainActor
func isolationHolds(guest: URL) async throws -> Bool {
    var failures = 0
    func check(_ passed: Bool, _ what: String) {
        print(passed ? "ok      \(what)" : "FAILED  \(what)")
        if !passed { failures += 1 }
    }

    let console = GuestConsole()
    let screen = LoggedScreen(frame: NSRect(x: 0, y: 0, width: 640, height: 400))
    screen.virtualMachine = try await startMachine(guest: guest, console: console)
    let window = DesktopWindow(guestView: screen, contentRect: NSRect(x: 100, y: 100, width: 640, height: 400))
    window.contentView?.addSubview(screen)
    window.onControlRequest = { window.takeControl() }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()

    try await wait(90) { console.heartbeats > 0 }
    guard console.heartbeats > 0 else { print("the guest did not boot"); return false }

    let pointer = Pointer(window: window)
    /// How many input events reach the guest because of what the person does.
    func eventsReachingGuest(from action: () async throws -> Void) async throws -> Int {
        let before = console.inputEvents
        try await action()
        try await wait(2) // for the guest to say so
        return console.inputEvents - before
    }

    func useMouseAndKeyboard() async throws {
        try await pointer.crossWindow()
        try await pointer.click()
        Key.a.press(true)
        Key.a.press(false)
    }

    var events = try await eventsReachingGuest(from: useMouseAndKeyboard)
    check(events == 0, "watching: \(events) input events reach the guest")

    try await pointer.click(times: 2)
    check(window.inputMode == .controlling && window.isKeyWindow, "a double-click takes control")
    events = try await eventsReachingGuest { try await pointer.crossWindow() }
    check(events > 0, "controlling: \(events) pointer events reach the guest")

    let shortcut: CGEventFlags = [.maskControl, .maskAlternate, .maskCommand]
    Key.control.press(true, flags: .maskControl)
    Key.option.press(true, flags: [.maskControl, .maskAlternate])
    Key.command.press(true, flags: shortcut)
    Key.h.press(true, flags: shortcut)
    Key.h.press(false, flags: shortcut)
    try await wait(1)
    check(window.inputMode == .watching, "the shortcut hands control back")
    for key in [Key.command, .option, .control] { key.press(false) }

    window.takeControl()
    // A held key repeats until it is released.
    Key.shift.press(true, flags: .maskShift)
    events = try await eventsReachingGuest {}
    check(events > 0, "controlling: a held key repeats, \(events) events reach the guest")
    window.releaseControl()
    try await wait(1)
    events = try await eventsReachingGuest {}
    check(events == 0, "handing back lets go of the key, \(events) events reach the guest")
    Key.shift.press(false)

    events = try await eventsReachingGuest(from: useMouseAndKeyboard)
    check(events == 0, "watching again: \(events) input events reach the guest")

    try await pointer.click(times: 2)
    let wasControlling = window.inputMode == .controlling
    window.miniaturize(nil)
    try await wait(2)
    check(wasControlling && window.isMiniaturized && window.inputMode == .watching, "minimizing hands control back")
    print("DEBUG mini=\(window.isMiniaturized) mode=\(window.inputMode)")
    let before = console.heartbeats
    try await wait(3)
    check(console.heartbeats - before >= 4, "minimized: the guest keeps working, \(console.heartbeats - before) heartbeats in 3 s")

    print("DEBUG \(screen.counts)"); screen.updateTrackingAreas()
    return failures == 0
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    Task {
        do {
            exit(try await isolationHolds(guest: URL(fileURLWithPath: CommandLine.arguments[1])) ? 0 : 1)
        } catch {
            print(error)
            exit(2)
        }
    }
    app.run()
}
