import XCTest
@testable import DesktopCore

final class HardwarePlanTests: XCTestCase {
    private let limits = HardwareLimits(cpuCount: 2...16, memoryBytes: (4 * .gibibyte)...(64 * .gibibyte))

    private func host(cpus: Int = 10, memory: UInt64 = 16, disk: UInt64 = 200) -> HostResources {
        HostResources(cpuCount: cpus, memoryBytes: memory * .gibibyte, freeDiskBytes: disk * .gibibyte)
    }

    func testTakesAtMostHalfOfTheMac() {
        let plan = HardwarePlan(host: host(cpus: 10, memory: 16), limits: limits)
        XCTAssertEqual(plan.cpuCount, 5)
        XCTAssertEqual(plan.memoryBytes, 8 * .gibibyte)
    }

    func testLargeMacDoesNotGiveAwayMoreThanTheDesktopNeeds() {
        XCTAssertEqual(HardwarePlan(host: host(memory: 64), limits: limits).memoryBytes, 8 * .gibibyte)
    }

    func testSmallMacStillGetsAWorkingDesktop() {
        let plan = HardwarePlan(host: host(cpus: 6, memory: 8), limits: limits)
        XCTAssertEqual(plan.cpuCount, 4)
        XCTAssertEqual(plan.memoryBytes, 4 * .gibibyte)
    }

    func testImageMinimumsWin() {
        let strict = HardwareLimits(cpuCount: 6...8, memoryBytes: (6 * .gibibyte)...(8 * .gibibyte))
        let plan = HardwarePlan(host: host(cpus: 8, memory: 8), limits: strict)
        XCTAssertEqual(plan.cpuCount, 6)
        XCTAssertEqual(plan.memoryBytes, 6 * .gibibyte)
    }

    func testHostChecks() {
        XCTAssertTrue(host(disk: 60).hasEnoughDisk)
        XCTAssertFalse(host(disk: 59).hasEnoughDisk)
        XCTAssertTrue(host(memory: 16).hasComfortableMemory)
        XCTAssertFalse(host(memory: 8).hasComfortableMemory)
    }
}

final class CreationStageTests: XCTestCase {
    func testFractionIsUnknownUntilTheSizeIsKnown() {
        XCTAssertNil(CreationStage.findingImage.fraction)
        XCTAssertNil(CreationStage.downloading(received: 10, total: -1).fraction)
        XCTAssertEqual(CreationStage.downloading(received: 5, total: 20).fraction, 0.25)
        XCTAssertEqual(CreationStage.installing(fraction: 1.2).fraction, 1)
    }
}
