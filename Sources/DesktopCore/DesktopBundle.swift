import Foundation

/// The identity and hardware of the virtual Mac. A saved session only restores onto the same hardware,
/// so these values are fixed when the desktop is created.
public struct MachineManifest: Codable, Equatable, Sendable {
    public var hardwareModel: Data
    public var machineIdentifier: Data
    public var macAddress: String
    public var cpuCount: Int
    public var memoryBytes: UInt64
    /// Whether the desktop can hear the Mac's microphone, for Skydive's voice mode.
    public var microphone: Bool

    public init(
        hardwareModel: Data, machineIdentifier: Data, macAddress: String,
        cpuCount: Int, memoryBytes: UInt64, microphone: Bool
    ) {
        self.hardwareModel = hardwareModel
        self.machineIdentifier = machineIdentifier
        self.macAddress = macAddress
        self.cpuCount = cpuCount
        self.memoryBytes = memoryBytes
        self.microphone = microphone
    }
}

/// The desktop's files on disk. The manifest is written last, so its presence means the desktop is complete.
public struct DesktopBundle: Sendable {
    public let root: URL

    public init(root: URL) { self.root = root }

    public var disk: URL { root.appendingPathComponent("disk.img") }
    public var auxiliaryStorage: URL { root.appendingPathComponent("aux.img") }
    public var restoreImage: URL { root.appendingPathComponent("restore.ipsw") }
    public var downloadResumeData: URL { root.appendingPathComponent("restore.resume") }
    /// Where a session is written while it is being saved. It becomes `savedSession` only once complete.
    public var unfinishedSession: URL { root.appendingPathComponent("session.partial") }
    private var manifestFile: URL { root.appendingPathComponent("machine.json") }
    private var savedSession: URL { root.appendingPathComponent("session.vzsave") }

    public var isCreated: Bool { exists(manifestFile) }

    public func prepareForCreation() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        // Leftovers of an interrupted install. The downloaded image is kept: it is large and still good.
        for file in [disk, auxiliaryStorage, unfinishedSession, savedSession] { try remove(file) }
    }

    /// Marks the desktop as complete and drops the files only creation needed.
    public func finishCreation(with manifest: MachineManifest) throws {
        try save(manifest)
        for file in [restoreImage, downloadResumeData] { try remove(file) }
    }

    public func loadManifest() throws -> MachineManifest {
        try JSONDecoder().decode(MachineManifest.self, from: Data(contentsOf: manifestFile))
    }

    public func save(_ manifest: MachineManifest) throws {
        try JSONEncoder().encode(manifest).write(to: manifestFile, options: .atomic)
    }

    /// The session to pick up from, if the desktop was suspended.
    public var sessionToRestore: URL? { exists(savedSession) ? savedSession : nil }

    /// Clears what an interrupted save left behind.
    public func discardUnfinishedSession() throws { try remove(unfinishedSession) }

    public func commitSession() throws {
        try discardSession()
        try FileManager.default.moveItem(at: unfinishedSession, to: savedSession)
    }

    /// A session matches the disk only at the moment it was saved. Once the desktop runs again it is
    /// stale, and restoring it later would corrupt the disk.
    public func discardSession() throws { try remove(savedSession) }

    private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    private func remove(_ url: URL) throws {
        if exists(url) { try FileManager.default.removeItem(at: url) }
    }
}
