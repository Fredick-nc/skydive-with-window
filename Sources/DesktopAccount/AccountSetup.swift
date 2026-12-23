import Foundation

/// Creates and removes everything the agent's desktop consists of. Both need an administrator once, and
/// both can be repeated safely.
@MainActor
public enum AccountSetup {
    public static var isDone: Bool { AgentAccount.userID != nil && AgentAccount.password != nil }

    /// `prompt` is what macOS shows when it asks for the administrator's password.
    public static func create(prompt: String) throws {
        let password = AgentAccount.password ?? AgentAccount.newPassword()
        try AdministratorScript(name: "create-desktop").run([AgentAccount.name, password, "\(getuid())"], prompt: prompt)
        try AgentAccount.save(password: password)
    }

    public static func remove(prompt: String) throws {
        try AdministratorScript(name: "remove-desktop").run([AgentAccount.name], prompt: prompt)
        AgentAccount.forgetPassword()
    }
}

public enum SetupError: Error {
    case cancelled
    case failed(String)
}

/// A script in the app's resources that runs as root, after macOS has asked for an administrator's password.
@MainActor
struct AdministratorScript {
    private static let userCancelled = -128

    let name: String

    func run(_ arguments: [String], prompt: String) throws {
        guard let script = Bundle.main.url(forResource: name, withExtension: "sh") else { throw CocoaError(.fileNoSuchFile) }
        let command = (["/bin/sh", script.path] + arguments).map(Self.quotedForShell).joined(separator: " ")
        let source = "do shell script \(Self.quoted(command)) with prompt \(Self.quoted(prompt)) with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        guard let error else { return }
        if error[NSAppleScript.errorNumber] as? Int == Self.userCancelled { throw SetupError.cancelled }
        throw SetupError.failed(error[NSAppleScript.errorMessage] as? String ?? "\(error)")
    }

    static func quotedForShell(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: #"'\''"#) + "'" }

    static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: #"\"#, with: #"\\"#).replacingOccurrences(of: "\"", with: #"\""#) + "\""
    }
}
