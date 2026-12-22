import XCTest
@testable import DesktopCore

final class DesktopFilesTests: XCTestCase {
    private var directory: URL!
    private var bundle: DesktopBundle!
    private let manifest = MachineManifest(
        hardwareModel: Data([1]), machineIdentifier: Data([2]), macAddress: "02:00:00:00:00:01",
        cpuCount: 4, memoryBytes: 8 * .gibibyte, microphone: false)

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        bundle = DesktopBundle(root: directory.appendingPathComponent("Desktop"))
        try bundle.prepareForCreation()
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    private func write(_ text: String, to url: URL) throws { try Data(text.utf8).write(to: url) }
    private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    func testInterruptedInstallIsNotADesktopAndKeepsTheDownload() throws {
        try write("half", to: bundle.disk)
        try write("image", to: bundle.restoreImage)
        XCTAssertFalse(bundle.isCreated)

        try bundle.prepareForCreation()

        XCTAssertFalse(exists(bundle.disk))
        XCTAssertTrue(exists(bundle.restoreImage))
    }

    func testFinishingCreationKeepsTheMachineAndDropsTheImage() throws {
        try write("image", to: bundle.restoreImage)
        try bundle.finishCreation(with: manifest)

        XCTAssertTrue(bundle.isCreated)
        XCTAssertEqual(try bundle.loadManifest(), manifest)
        XCTAssertFalse(exists(bundle.restoreImage))
    }

    func testHalfWrittenSessionIsNeverRestored() throws {
        try write("half", to: bundle.unfinishedSession)
        XCTAssertNil(bundle.sessionToRestore)
        try bundle.discardUnfinishedSession()
        XCTAssertFalse(exists(bundle.unfinishedSession))
    }

    func testNewSessionReplacesTheOldOneAndCanBeDiscarded() throws {
        for text in ["first", "second"] {
            try write(text, to: bundle.unfinishedSession)
            try bundle.commitSession()
        }
        let session = try XCTUnwrap(bundle.sessionToRestore)
        XCTAssertEqual(try String(contentsOf: session, encoding: .utf8), "second")

        try bundle.discardSession()
        XCTAssertNil(bundle.sessionToRestore)
    }

    func testSharedFolderAlwaysHoldsTheCurrentRunnableScript() throws {
        let script = directory.appendingPathComponent("Prepare.command")
        let folder = SharedFolder(url: directory.appendingPathComponent("Shared"))
        for text in ["old", "new"] {
            try write(text, to: script)
            try folder.prepare(guestScript: script)
        }
        let copy = folder.url.appendingPathComponent("Prepare.command")
        XCTAssertEqual(try String(contentsOf: copy, encoding: .utf8), "new")
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: copy.path))
    }
}
