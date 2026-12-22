// swift-tools-version: 6.0
import PackageDescription

let settings: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "SkydiveWindow",
    platforms: [.macOS(.v14)],
    targets: [
        // Rules and file layout. Foundation only, so it tests without a Mac desktop or a VM.
        .target(name: "DesktopCore", swiftSettings: settings),
        // Everything that talks to Virtualization.framework.
        .target(name: "DesktopVM", dependencies: ["DesktopCore"], swiftSettings: settings),
        // The AppKit app: window, input gate, menus.
        .executableTarget(name: "SkydiveWindow", dependencies: ["DesktopCore", "DesktopVM"], swiftSettings: settings),
        .testTarget(name: "DesktopCoreTests", dependencies: ["DesktopCore"], swiftSettings: settings),
        .testTarget(name: "DesktopVMTests", dependencies: ["DesktopVM"], swiftSettings: settings),
        .testTarget(name: "SkydiveWindowTests", dependencies: ["SkydiveWindow"], swiftSettings: settings),
    ]
)
