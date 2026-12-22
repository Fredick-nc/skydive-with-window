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
    print("DEBUG \(label): canPost=\(CGPreflightPostEventAccess()) active=\(NSApp.isActive) key=\(window.isKeyWindow) visible=\(window.occlusionState.contains(.visible)) pointer=\(NSEvent.mouseLocation) frame=\(window.frame) under=\(NSWindow.windowNumber(at: NSEvent.mouseLocation, belowWindowWithWindowNumber: 0)) mine=\(window.windowNumber) events=\(seen) first=\(String(describing: window.firstResponder))")
    for w in (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]) ?? [] { print("DEBUG   window", w["kCGWindowOwnerName"] ?? "", w["kCGWindowLayer"] ?? "", w["kCGWindowBounds"] ?? "", w["kCGWindowName"] ?? "") }
    seen = [:]
}

@MainActor
func pumpEvents(for seconds: TimeInterval, until done: () -> Bool = { false }) {
    let end = Date(timeIntervalSinceNow: seconds)
    while !done(), Date() < end {
        if let event = NSApp.nextEvent(matching: .any, until: Date(timeIntervalSinceNow: 0.05), inMode: .default, dequeue: true) {
            seen[event.type.rawValue, default: 0] += 1
            NSApp.sendEvent(event)
        }
    }
}

/// Moves the Mac's own pointer diagonally across the window and clicks in the middle.
@MainActor
func usePointer(on window: NSWindow) {
    let frame = window.contentRect(forFrameRect: window.frame)
    let screenHeight = NSScreen.screens[0].frame.height
    func post(_ type: CGEventType, _ fraction: Double) {
        let point = CGPoint(x: frame.minX + frame.width * fraction, y: screenHeight - (frame.minY + frame.height * fraction))
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
        pumpEvents(for: 0.05)
    }
    for step in 0...20 { post(.mouseMoved, Double(step) / 20) }
    for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] { post(type, 0.5) }
    pumpEvents(for: 1)
}

@MainActor
func isolationHolds(guest: URL) throws -> Bool {
    var failures = 0
    func check(_ passed: Bool, _ what: String) {
        print(passed ? "ok      \(what)" : "FAILED  \(what)")
        if !passed { failures += 1 }
    }

    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    app.finishLaunching()

    let console = GuestConsole()
    let machine = try makeMachine(guest: guest, console: console)
    let screen = VZVirtualMachineView(frame: NSRect(x: 0, y: 0, width: 640, height: 400))
    screen.virtualMachine = machine
    let window = DesktopWindow(guestView: screen, contentRect: NSRect(x: 100, y: 100, width: 640, height: 400))
    window.contentView?.addSubview(screen)
    window.makeKeyAndOrderFront(nil)
    app.activate()

    machine.start { result in
        if case .failure(let error) = result { print("could not start the guest: \(error)"); exit(2) }
    }
    pumpEvents(for: 90) { console.count("READY") > 0 }
    guard console.count("READY") > 0 else { print("the guest did not boot"); exit(2) }

    usePointer(on: window)
    debug("watching", window)
    let whileWatching = console.count("INPUT")
    check(whileWatching == 0, "watching: the pointer passing over the window reaches the guest \(whileWatching) times")

    window.takeControl()
    usePointer(on: window)
    debug("controlling", window)
    let whileControlling = console.count("INPUT") - whileWatching
    check(whileControlling > 0, "controlling: the guest receives \(whileControlling) input events")

    window.miniaturize(nil)
    pumpEvents(for: 2)
    let heartbeats = console.count("ALIVE")
    pumpEvents(for: 3)
    check(window.isMiniaturized && console.count("ALIVE") - heartbeats >= 4,
          "minimized: the guest keeps working (\(console.count("ALIVE") - heartbeats) heartbeats in 3 s)")
    check(window.inputMode == .watching, "minimized: control went back to the guest")

    return failures == 0
}

let holds = try MainActor.assumeIsolated { try isolationHolds(guest: URL(fileURLWithPath: CommandLine.arguments[1])) }
exit(holds ? 0 : 1)
