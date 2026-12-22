import DesktopCore
import Foundation
import os
import Virtualization

/// The running desktop: boots it, suspends it to disk and picks it up again.
@MainActor
public final class DesktopMachine: NSObject, @preconcurrency VZVirtualMachineDelegate {
    public private(set) var virtualMachine: VZVirtualMachine
    /// The desktop was shut down from inside, or crashed with the given error.
    public var onStop: ((Error?) -> Void)?

    private let bundle: DesktopBundle
    private let configuration: VZVirtualMachineConfiguration
    private let log = Logger(subsystem: "skydive-window", category: "machine")

    public init(bundle: DesktopBundle, sharedFolder: SharedFolder) throws {
        self.bundle = bundle
        configuration = try MachineConfiguration.make(
            bundle: bundle, manifest: bundle.loadManifest(), sharedFolder: sharedFolder)
        virtualMachine = VZVirtualMachine(configuration: configuration)
        super.init()
        virtualMachine.delegate = self
    }

    /// Continues the suspended session if there is one, else boots.
    public func start() async throws {
        if let session = bundle.sessionToRestore {
            do {
                try await virtualMachine.restoreMachineStateFrom(url: session)
                try bundle.discardSession()
                try await virtualMachine.resume()
                return
            } catch {
                // For example after a macOS update. The disk is intact, so a normal boot still works.
                log.error("could not restore the session, booting instead: \(error, privacy: .public)")
                try bundle.discardSession()
                virtualMachine = VZVirtualMachine(configuration: configuration)
                virtualMachine.delegate = self
            }
        }
        try await virtualMachine.start()
    }

    /// Writes the whole session to disk and turns the machine off. If saving fails the desktop keeps running.
    public func suspend() async throws {
        try configuration.validateSaveRestoreSupport()
        try bundle.discardUnfinishedSession()
        try await virtualMachine.pause()
        do {
            try await virtualMachine.saveMachineStateTo(url: bundle.unfinishedSession)
            try bundle.commitSession()
        } catch {
            try? bundle.discardUnfinishedSession()
            try await virtualMachine.resume()
            throw error
        }
        try await virtualMachine.stop()
    }

    /// Like holding the power button.
    public func forceStop() async throws {
        try await virtualMachine.stop()
    }

    public func guestDidStop(_ virtualMachine: VZVirtualMachine) { onStop?(nil) }

    public func virtualMachine(_ virtualMachine: VZVirtualMachine, didStopWithError error: Error) { onStop?(error) }
}
