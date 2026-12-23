import Foundation
import Security

/// The macOS account whose desktop the agent works on. An ordinary account without administrator rights.
public enum AgentAccount {
    public static let name = "skydive-window"

    /// Nil while the account does not exist.
    public static var userID: uid_t? { getpwnam(name)?.pointee.pw_uid }

    // MARK: Password

    /// Nobody has to know it: the app makes it up and keeps it in the person's keychain.
    public static var password: String? {
        var query = keychainItem
        query[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return (result as? Data).flatMap { String(data: $0, encoding: .utf8) }
    }

    /// Looking does not make macOS ask whether the app may read it.
    static var hasPassword: Bool { SecItemCopyMatching(keychainItem as CFDictionary, nil) == errSecSuccess }

    static func newPassword() -> String {
        // The random generator of the standard library is the system's cryptographic one.
        String((0..<24).map { _ in "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789".randomElement()! })
    }

    static func save(password: String) throws {
        forgetPassword()
        var item = keychainItem
        item[kSecValueData] = Data(password.utf8)
        item[kSecAttrLabel] = "Skydive Window"
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }

    static func forgetPassword() { SecItemDelete(keychainItem as CFDictionary) }

    private static var keychainItem: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: Installation.identifier, kSecAttrAccount: name]
    }
}
