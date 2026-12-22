/// What the agent's desktop is doing right now. The UI is a function of this value.
public enum DesktopPhase: Equatable, Sendable {
    case notCreated
    case creating(CreationStage)
    case off
    case starting
    case running
    case suspending
    case failed(String)
}

/// One step of building the desktop. Creation runs once and takes a while, so each step reports progress.
public enum CreationStage: Equatable, Sendable {
    case findingImage
    case downloading(received: Int64, total: Int64)
    case installing(fraction: Double)

    /// Progress of this stage from 0 to 1, or nil while it cannot be measured.
    public var fraction: Double? {
        switch self {
        case .findingImage:
            return nil
        case .downloading(let received, let total):
            return total > 0 ? min(1, Double(received) / Double(total)) : nil
        case .installing(let fraction):
            return min(1, max(0, fraction))
        }
    }
}
