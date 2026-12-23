// swift-tools-version: 6.0
import PackageDescription

let settings: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "SkydiveWindow",
    platforms: [.macOS(.v14)],
    targets: [
        // The agent's macOS account: creating it, removing it, where its files are.
        .target(name: "DesktopAccount", swiftSettings: settings),
        // The connection to the agent's login session: its screen comes here, input goes there.
        .target(name: "DesktopLink", swiftSettings: settings),
        // The AppKit app: window, session, menus.
        .executableTarget(name: "SkydiveWindow", dependencies: ["DesktopAccount", "DesktopLink"], swiftSettings: settings),
        .testTarget(name: "DesktopAccountTests", dependencies: ["DesktopAccount"], swiftSettings: settings),
        .testTarget(name: "DesktopLinkTests", dependencies: ["DesktopLink"], swiftSettings: settings),
        .testTarget(name: "SkydiveWindowTests", dependencies: ["SkydiveWindow"], swiftSettings: settings),
    ]
)
