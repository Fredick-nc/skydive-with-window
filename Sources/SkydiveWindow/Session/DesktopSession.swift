import AVFoundation
import Combine
import DesktopCore
import DesktopVM
import Foundation

/// The single owner of the desktop's life. The window and the menus read `phase` and call these actions.
@MainActor
final class DesktopSession: ObservableObject {
    @Published private(set) var phase: DesktopPhase
    private(set) var machine: DesktopMachine?
    let sharedFolder: SharedFolder

    private let bundle: DesktopBundle
    private var creation: Task<Void, Never>?
    /// Keeps App Nap from slowing the desktop down while its window is minimized or covered.
    private var activity: NSObjectProtocol?

    init(bundle: DesktopBundle, sharedFolder: SharedFolder) {
        self.bundle = bundle
        self.sharedFolder = sharedFolder
        phase = bundle.isCreated ? .off : .notCreated
    }

    // MARK: Creating

    var host: HostResources {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let free = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
        // An image that is already here does not need its space again.
        let downloaded = try? bundle.restoreImage.resourceValues(forKeys: [.fileSizeKey]).fileSize
        return HostResources(
            cpuCount: ProcessInfo.processInfo.activeProcessorCount,
            memoryBytes: ProcessInfo.processInfo.physicalMemory,
            freeDiskBytes: UInt64(max(0, free ?? 0)) + UInt64(downloaded ?? 0))
    }

    func create(microphone: Bool) {
        // Creating starts from an empty disk, so it must never run over a desktop that already exists.
        guard creation == nil, !bundle.isCreated else { return }
        phase = .creating(.findingImage)
        beginActivity()
        creation = Task {
            defer { creation = nil }
            do {
                try prepareSharedFolder()
                let installer = DesktopInstaller(bundle: bundle, sharedFolder: sharedFolder, host: host, microphone: microphone)
                try await installer.run { [weak self] stage in
                    guard let self, case .creating = phase else { return }
                    phase = .creating(stage)
                }
                await powerOn()
            } catch {
                endActivity()
                phase = Task.isCancelled ? .notCreated : .failed(describe(error))
            }
        }
    }

    /// Returns once the partial download is safely on disk, ready to be continued later.
    func cancelCreation() async {
        creation?.cancel()
        await creation?.value
    }

    // MARK: Running

    func powerOn() async {
        phase = .starting
        beginActivity()
        do {
            try prepareSharedFolder()
            if try bundle.loadManifest().microphone { _ = await AVCaptureDevice.requestAccess(for: .audio) }
            let machine = try DesktopMachine(bundle: bundle, sharedFolder: sharedFolder)
            machine.onStop = { [weak self] error in self?.turnedOff(error) }
            try await machine.start()
            self.machine = machine
            phase = .running
        } catch {
            turnedOff(error)
        }
    }

    func suspend() async throws {
        guard let machine, phase == .running else { return }
        phase = .suspending
        do {
            try await machine.suspend()
            turnedOff(nil)
        } catch {
            phase = .running
            throw error
        }
    }

    func forceOff() async {
        guard let machine else { return }
        do {
            try await machine.forceStop()
            turnedOff(nil)
        } catch {
            turnedOff(error)
        }
    }

    /// Back to the last state that makes sense, for the Retry button.
    func retry() async {
        if bundle.isCreated { await powerOn() } else { phase = .notCreated }
    }

    private func turnedOff(_ error: Error?) {
        machine = nil
        endActivity()
        phase = error.map { .failed(describe($0)) } ?? .off
    }

    // MARK: Microphone

    /// The microphone is part of the virtual hardware, so it can only change while the desktop is shut down.
    /// A suspended session still expects the old hardware.
    var canChangeMicrophone: Bool { phase == .off && bundle.sessionToRestore == nil }

    var microphone: Bool { (try? bundle.loadManifest().microphone) ?? false }

    func setMicrophone(_ enabled: Bool) throws {
        var manifest = try bundle.loadManifest()
        manifest.microphone = enabled
        try bundle.save(manifest)
    }

    // MARK: Helpers

    private func prepareSharedFolder() throws {
        guard let script = Bundle.main.url(forResource: "Prepare Skydive", withExtension: "command") else {
            throw CocoaError(.fileNoSuchFile)
        }
        try sharedFolder.prepare(guestScript: script)
    }

    private func beginActivity() {
        guard activity == nil else { return }
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep, reason: "The agent's desktop is running")
    }

    private func endActivity() {
        activity.map(ProcessInfo.processInfo.endActivity)
        activity = nil
    }

    private func describe(_ error: Error) -> String {
        switch error as? DesktopError {
        case .unsupportedMachine: return L("This version of macOS cannot run the desktop. Update macOS and try again.")
        case .downloadFailed(let status): return L("Apple's server answered with an error (%d). Try again later.", status)
        case nil: return error.localizedDescription
        }
    }
}
