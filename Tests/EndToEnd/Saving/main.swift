// Quitting saves the desktop. The framework refuses that for some devices, so a new one must not slip in.
import DesktopCore
@testable import DesktopVM
import Foundation
import Virtualization

var failed = false
for microphone in [false, true] {
    let configuration = VZVirtualMachineConfiguration()
    configuration.bootLoader = VZMacOSBootLoader()
    configuration.platform = VZMacPlatformConfiguration()
    MachineConfiguration.addDevices(
        to: configuration, microphone: microphone, sharedFolder: SharedFolder(url: FileManager.default.temporaryDirectory))
    do {
        try configuration.validateSaveRestoreSupport()
        print("ok      a desktop with these devices can be saved, microphone: \(microphone)")
    } catch {
        print("FAILED  a desktop with these devices can be saved, microphone: \(microphone): \(error)")
        failed = true
    }
}
exit(failed ? 1 : 0)
