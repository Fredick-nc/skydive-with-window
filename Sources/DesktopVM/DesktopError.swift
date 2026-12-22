/// Failures with a meaning of their own. Everything else surfaces as the system's error.
public enum DesktopError: Error, Equatable, Sendable {
    /// This Mac's macOS cannot run the virtual machine. Updating macOS usually fixes it.
    case unsupportedMachine
    case downloadFailed(httpStatus: Int)
}
