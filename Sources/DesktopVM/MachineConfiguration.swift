import DesktopCore
import Foundation
import Virtualization

#if !arch(arm64)
#error("macOS virtual machines need Apple silicon: build on an M-series Mac.")
#endif

/// Turns the desktop's files into a virtual Mac.
///
/// The desktop gets devices of its own: display, keyboard and trackpad. Input the agent creates inside
/// moves the virtual pointer only, because the two macOS copies share no window server.
enum MachineConfiguration {
    static func make(bundle: DesktopBundle, manifest: MachineManifest, sharedFolder: SharedFolder) throws -> VZVirtualMachineConfiguration {
        let configuration = VZVirtualMachineConfiguration()
        configuration.bootLoader = VZMacOSBootLoader()
        configuration.platform = try platform(bundle: bundle, manifest: manifest)
        configuration.cpuCount = manifest.cpuCount
        configuration.memorySize = manifest.memoryBytes
        configuration.storageDevices = [
            VZVirtioBlockDeviceConfiguration(attachment: try VZDiskImageStorageDeviceAttachment(url: bundle.disk, readOnly: false))
        ]
        configuration.networkDevices = [try network(macAddress: manifest.macAddress)]
        addDevices(to: configuration, microphone: manifest.microphone, sharedFolder: sharedFolder)
        try configuration.validate()
        return configuration
    }

    static func addDevices(to configuration: VZVirtualMachineConfiguration, microphone: Bool, sharedFolder: SharedFolder) {
        configuration.graphicsDevices = [display()]
        configuration.keyboards = [VZMacKeyboardConfiguration()]
        configuration.pointingDevices = [VZMacTrackpadConfiguration()]
        configuration.audioDevices = [sound(microphone: microphone)]
        configuration.directorySharingDevices = [share(sharedFolder)]
    }

    private static func platform(bundle: DesktopBundle, manifest: MachineManifest) throws -> VZMacPlatformConfiguration {
        guard let hardwareModel = VZMacHardwareModel(dataRepresentation: manifest.hardwareModel), hardwareModel.isSupported,
            let machineIdentifier = VZMacMachineIdentifier(dataRepresentation: manifest.machineIdentifier)
        else { throw DesktopError.unsupportedMachine }
        let platform = VZMacPlatformConfiguration()
        platform.hardwareModel = hardwareModel
        platform.machineIdentifier = machineIdentifier
        platform.auxiliaryStorage = VZMacAuxiliaryStorage(url: bundle.auxiliaryStorage)
        return platform
    }

    private static func network(macAddress: String) throws -> VZVirtioNetworkDeviceConfiguration {
        guard let address = VZMACAddress(string: macAddress) else { throw DesktopError.unsupportedMachine }
        let network = VZVirtioNetworkDeviceConfiguration()
        network.macAddress = address
        network.attachment = VZNATNetworkDeviceAttachment()
        return network
    }

    /// A fixed, non-Retina screen: resizing the window never moves things under the agent's pointer,
    /// and there are fewer pixels to draw than on a Retina display.
    private static func display() -> VZMacGraphicsDeviceConfiguration {
        let graphics = VZMacGraphicsDeviceConfiguration()
        graphics.displays = [
            VZMacGraphicsDisplayConfiguration(widthInPixels: 1920, heightInPixels: 1200, pixelsPerInch: 80)
        ]
        return graphics
    }

    private static func sound(microphone: Bool) -> VZVirtioSoundDeviceConfiguration {
        let output = VZVirtioSoundDeviceOutputStreamConfiguration()
        output.sink = VZHostAudioOutputStreamSink()
        let sound = VZVirtioSoundDeviceConfiguration()
        sound.streams = [output]
        if microphone {
            let input = VZVirtioSoundDeviceInputStreamConfiguration()
            input.source = VZHostAudioInputStreamSource()
            sound.streams.append(input)
        }
        return sound
    }

    private static func share(_ folder: SharedFolder) -> VZVirtioFileSystemDeviceConfiguration {
        let device = VZVirtioFileSystemDeviceConfiguration(tag: VZVirtioFileSystemDeviceConfiguration.macOSGuestAutomountTag)
        device.share = VZSingleDirectoryShare(directory: VZSharedDirectory(url: folder.url, readOnly: false))
        return device
    }
}
