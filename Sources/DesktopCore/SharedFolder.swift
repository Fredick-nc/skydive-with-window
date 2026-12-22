import Foundation

/// The one folder both desktops can see. macOS mounts it in the guest as "My Shared Files".
public struct SharedFolder: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// Creates the folder and refreshes the guest setup script inside it.
    public func prepare(guestScript: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at: url, withIntermediateDirectories: true)
        let destination = url.appendingPathComponent(guestScript.lastPathComponent)
        if files.fileExists(atPath: destination.path) { try files.removeItem(at: destination) }
        try files.copyItem(at: guestScript, to: destination)
        try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: destination.path)
    }
}
