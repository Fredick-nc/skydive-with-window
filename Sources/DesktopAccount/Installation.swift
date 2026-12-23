import Foundation

/// Where things are on this Mac. The files in Resources/Setup name the same places.
public enum Installation {
    static let identifier = "io.github.fredick-nc.skydive-window"

    /// The agent's account has to be able to open the app too, so it cannot stay in someone's own folder.
    public static let app = URL(fileURLWithPath: "/Applications/Skydive Window.app")

    /// Where the app and the relay in the agent's login session meet. Only the agent's account can write there.
    public static let relaySocket = "/Library/Application Support/Skydive Window/relay/input"

    /// Both accounts can read and write everything in it.
    public static let sharedFolder = URL(fileURLWithPath: "/Users/Shared/Skydive Shared")

    public static var isInPlace: Bool { Bundle.main.bundleURL.standardizedFileURL == app }
}
