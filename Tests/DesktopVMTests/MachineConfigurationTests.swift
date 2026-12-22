import DesktopCore
import Virtualization
import XCTest
@testable import DesktopVM

final class MachineConfigurationTests: XCTestCase {
    /// Quitting saves the desktop. The framework refuses that for some devices, so a new one must not slip in.
    func testDesktopWithTheseDevicesCanBeSaved() throws {
        for microphone in [false, true] {
            let configuration = VZVirtualMachineConfiguration()
            configuration.bootLoader = VZMacOSBootLoader()
            configuration.platform = VZMacPlatformConfiguration()
            MachineConfiguration.addDevices(
                to: configuration, microphone: microphone, sharedFolder: SharedFolder(url: FileManager.default.temporaryDirectory))
            XCTAssertNoThrow(try configuration.validateSaveRestoreSupport(), "microphone: \(microphone)")
        }
    }
}
