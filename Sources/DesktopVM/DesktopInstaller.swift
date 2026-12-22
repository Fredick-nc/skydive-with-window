import DesktopCore
import Foundation
import Virtualization

/// Builds the desktop once: finds the newest macOS this Mac can host, downloads it and installs it.
@MainActor
public struct DesktopInstaller {
    private let bundle: DesktopBundle
    private let sharedFolder: SharedFolder
    private let host: HostResources
    private let microphone: Bool

    public init(bundle: DesktopBundle, sharedFolder: SharedFolder, host: HostResources, microphone: Bool) {
        self.bundle = bundle
        self.sharedFolder = sharedFolder
        self.host = host
        self.microphone = microphone
    }

    public func run(onStage: @escaping @MainActor (CreationStage) -> Void) async throws {
        try bundle.prepareForCreation()
        try await downloadImageIfNeeded(onStage: onStage)

        onStage(.installing(fraction: 0))
        let image = try await loadImage()
        guard let requirements = image.mostFeaturefulSupportedConfiguration else { throw DesktopError.unsupportedMachine }
        let manifest = makeManifest(for: requirements)
        try createStorage(for: requirements.hardwareModel)
        try await install(manifest, onStage: onStage)
        try bundle.finishCreation(with: manifest)
    }

    private func downloadImageIfNeeded(onStage: @escaping @MainActor (CreationStage) -> Void) async throws {
        guard !FileManager.default.fileExists(atPath: bundle.restoreImage.path) else { return }
        onStage(.findingImage)
        let latest = try await VZMacOSRestoreImage.latestSupported
        let downloader = RestoreImageDownloader(bundle: bundle) { received, total in
            Task { @MainActor in onStage(.downloading(received: received, total: total)) }
        }
        try await downloader.download(from: latest.url)
    }

    private func loadImage() async throws -> VZMacOSRestoreImage {
        do {
            return try await VZMacOSRestoreImage.image(from: bundle.restoreImage)
        } catch {
            // Damaged. Kept, it would make every further try fail the same way.
            try? FileManager.default.removeItem(at: bundle.restoreImage)
            throw error
        }
    }

    private func makeManifest(for requirements: VZMacOSConfigurationRequirements) -> MachineManifest {
        typealias Limits = VZVirtualMachineConfiguration
        let plan = HardwarePlan(host: host, limits: HardwareLimits(
            cpuCount: max(requirements.minimumSupportedCPUCount, Limits.minimumAllowedCPUCount)...Limits.maximumAllowedCPUCount,
            memoryBytes: max(requirements.minimumSupportedMemorySize, Limits.minimumAllowedMemorySize)...Limits.maximumAllowedMemorySize))
        return MachineManifest(
            hardwareModel: requirements.hardwareModel.dataRepresentation,
            machineIdentifier: VZMacMachineIdentifier().dataRepresentation,
            macAddress: VZMACAddress.randomLocallyAdministered().string,
            cpuCount: plan.cpuCount, memoryBytes: plan.memoryBytes, microphone: microphone)
    }

    private func createStorage(for hardwareModel: VZMacHardwareModel) throws {
        _ = try VZMacAuxiliaryStorage(creatingStorageAt: bundle.auxiliaryStorage, hardwareModel: hardwareModel)
        try Data().write(to: bundle.disk)
        let disk = try FileHandle(forWritingTo: bundle.disk)
        defer { try? disk.close() }
        try disk.truncate(atOffset: HardwarePlan.diskBytes)
    }

    private func install(_ manifest: MachineManifest, onStage: @escaping @MainActor (CreationStage) -> Void) async throws {
        let configuration = try MachineConfiguration.make(bundle: bundle, manifest: manifest, sharedFolder: sharedFolder)
        let machine = VZVirtualMachine(configuration: configuration)
        let installer = VZMacOSInstaller(virtualMachine: machine, restoringFromImageAt: bundle.restoreImage)
        let progress = installer.progress
        let observation = progress.observe(\.fractionCompleted) { progress, _ in
            let fraction = progress.fractionCompleted
            Task { @MainActor in onStage(.installing(fraction: fraction)) }
        }
        defer { observation.invalidate() }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                installer.install { continuation.resume(with: $0) }
            }
        } onCancel: {
            progress.cancel()
        }
        // The disk stays locked while this machine is alive, and the desktop is about to boot from it.
        if machine.canStop { try await machine.stop() }
    }
}
