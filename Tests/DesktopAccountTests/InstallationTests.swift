import XCTest
@testable import DesktopAccount

/// The setup files run without the app, so they have to repeat what it knows.
@MainActor
final class InstallationTests: XCTestCase {
    private let setup = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/Setup")

    func testTheRelayRunsTheInstalledApp() throws {
        let relay = try propertyList("\(Installation.identifier).relay.plist")
        let arguments = try XCTUnwrap(relay["ProgramArguments"] as? [String])
        XCTAssertEqual(arguments.first, Installation.app.path + "/Contents/MacOS/SkydiveWindow")
        XCTAssertEqual(arguments[1], "--relay")
        XCTAssertEqual(relay["Label"] as? String, "\(Installation.identifier).relay")
    }

    func testTheFirewallLoadsTheRules() throws {
        let firewall = try propertyList("\(Installation.identifier).firewall.plist")
        let rules = try XCTUnwrap((firewall["ProgramArguments"] as? [String])?.last)
        XCTAssertTrue(FileManager.default.fileExists(atPath: setup.appendingPathComponent(URL(fileURLWithPath: rules).lastPathComponent).path))
        XCTAssertEqual(firewall["Label"] as? String, "\(Installation.identifier).firewall")
    }

    func testTheScriptUsesTheSamePlaces() throws {
        let script = try String(contentsOf: setup.appendingPathComponent("create-desktop.sh"), encoding: .utf8)
        for place in [Installation.identifier, Installation.sharedFolder.path, "/Library/Application Support/Skydive Window"] {
            XCTAssertTrue(script.contains(place), place)
        }
        XCTAssertEqual(Installation.relaySocket, "/Library/Application Support/Skydive Window/relay/input")
    }

    func testQuotingSurvivesTheShellAndAppleScript() throws {
        let difficult = #"it's "a" \ $HOME `x`"#
        let shell = Process()
        let output = Pipe()
        shell.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        let command = "printf %s " + AdministratorScript.quotedForShell(difficult)
        shell.arguments = ["-e", "do shell script " + AdministratorScript.quoted(command)]
        shell.standardOutput = output
        try shell.run()
        let result = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        XCTAssertEqual(result, difficult + "\n")
    }

    private func propertyList(_ name: String) throws -> [String: Any] {
        let data = try Data(contentsOf: setup.appendingPathComponent(name))
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }
}
