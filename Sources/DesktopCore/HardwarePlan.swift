/// What the Mac has to give.
public struct HostResources: Equatable, Sendable {
    public var cpuCount: Int
    public var memoryBytes: UInt64
    public var freeDiskBytes: UInt64

    public init(cpuCount: Int, memoryBytes: UInt64, freeDiskBytes: UInt64) {
        self.cpuCount = cpuCount
        self.memoryBytes = memoryBytes
        self.freeDiskBytes = freeDiskBytes
    }

    /// The restore image, the installed system and room to work in all have to fit.
    public static let requiredDiskBytes: UInt64 = 60 * .gibibyte
    /// Below this, two copies of macOS compete for memory and both feel slow.
    public static let comfortableMemoryBytes: UInt64 = 16 * .gibibyte

    public var hasEnoughDisk: Bool { freeDiskBytes >= Self.requiredDiskBytes }
    public var hasComfortableMemory: Bool { memoryBytes >= Self.comfortableMemoryBytes }
}

/// What the virtual machine may be given: framework limits combined with the macOS image's minimums.
public struct HardwareLimits: Equatable, Sendable {
    public var cpuCount: ClosedRange<Int>
    public var memoryBytes: ClosedRange<UInt64>

    public init(cpuCount: ClosedRange<Int>, memoryBytes: ClosedRange<UInt64>) {
        self.cpuCount = cpuCount
        self.memoryBytes = memoryBytes
    }
}

/// The desktop's share of the Mac: at most half, so the person's own work stays smooth.
public struct HardwarePlan: Equatable, Sendable {
    /// Sparse, so it only takes the space the desktop really uses.
    public static let diskBytes: UInt64 = 80 * .gibibyte

    public let cpuCount: Int
    public let memoryBytes: UInt64

    public init(host: HostResources, limits: HardwareLimits) {
        // macOS guests are known to stall with fewer than four cores.
        cpuCount = max(4, host.cpuCount / 2).clamped(to: limits.cpuCount)
        memoryBytes = min(host.memoryBytes / 2, 8 * .gibibyte).clamped(to: limits.memoryBytes)
    }
}

extension UInt64 {
    public static let gibibyte: UInt64 = 1 << 30
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
