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

    func count(_ word: String) -> Int {
        lock.withLock { text.components(separatedBy: word).count - 1 }
    }
}

@MainActor
func makeMachine(guest: URL, console: GuestConsole) throws -> VZVirtualMachine {
    let bootLoader = VZLinuxBootLoader(kernelURL: guest.appendingPathComponent("vmlinuz"))
    bootLoader.initialRamdiskURL = guest.appendingPathComponent("initrd")
    bootLoader.commandLine = "console=hvc0 quiet"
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

@MainActor var seen: [UInt: Int] = [:]
@MainActor func debug(_ label: String, _ window: NSWindow) {
    print("DEBUG \(label): canPost=\(CGPreflightPostEventAccess()) policy=\(NSApp.activationPolicy().rawValue) active=\(NSApp.isActive) front=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "") key=\(window.isKeyWindow) pointer=\(NSEvent.mouseLocation) frame=\(window.frame) events=\(seen) first=\(String(describing: window.firstResponder))")
    seen = [:]
}

@MainActor
func wait(_ seconds: TimeInterval, until done: () -> Bool = { false }) async throws {
    let end = Date(timeIntervalSinceNow: seconds)
    while !done(), Date() < end { try await Task.sleep(for: .milliseconds(20)) }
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

@MainActor
func isolationHolds(guest: URL) async throws -> Bool {
    var failures = 0
    func check(_ passed: Bool, _ what: String) {
        print(passed ? "ok      \(what)" : "FAILED  \(what)")
        if !passed { failures += 1 }
    }

    let console = GuestConsole()
    let machine = try makeMachine(guest: guest, console: console)
    let screen = VZVirtualMachineView(frame: NSRect(x: 0, y: 0, width: 640, height: 400))
    screen.virtualMachine = machine
    let window = DesktopWindow(guestView: screen, contentRect: NSRect(x: 100, y: 100, width: 640, height: 400))
    window.contentView?.addSubview(screen)
    window.onControlRequest = { window.takeControl() }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()

    try await machine.start()
    try await wait(90) { console.count("READY") > 0 }
    guard console.count("READY") > 0 else { print("the guest did not boot"); return false }

    let pointer = Pointer(window: window)
    try await pointer.crossWindow()
    try await pointer.click()
    debug("watching", window)
    check(console.count("INPUT") == 0, "watching: \(console.count("INPUT")) input events reach the guest")

    try await pointer.click(times: 2)
    debug("double", window)
    check(window.inputMode == .controlling && window.isKeyWindow, "a double-click takes control")
    try await pointer.crossWindow()
    try await pointer.click()
    debug("controlling", window)
    check(console.count("INPUT") > 0, "controlling: \(console.count("INPUT")) input events reach the guest")

    window.miniaturize(nil)
    try await wait(2)
    check(window.isMiniaturized && window.inputMode == .watching, "minimizing hands control back")
    let heartbeats = console.count("ALIVE")
    try await wait(3)
    check(console.count("ALIVE") - heartbeats >= 4, "minimized: the guest keeps working, \(console.count("ALIVE") - heartbeats) heartbeats in 3 s")

    return failures == 0
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    NSEvent.addLocalMonitorForEvents(matching: .any) { event in MainActor.assumeIsolated { seen[event.type.rawValue, default: 0] += 1 }; return event }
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
