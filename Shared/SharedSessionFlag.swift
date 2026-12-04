import Foundation
import Security

/// Whether a session is running, shared from the app to the widget extension so the Control Center
/// button can show "on".
///
/// The extension can't read the app's storage (App Groups need a paid developer account), and
/// ActivityKit only lists an app's Live Activities to the app itself, so the extension sees none.
/// A keychain item in a shared access group works on a free account. Both targets list exactly
/// one group in `keychain-access-groups`, so items land in that shared group without naming it
/// (which would need the team id prefix).
nonisolated enum SharedSessionFlag {
    private static let service = "com.sainagamalla.lockedin.session"
    private static let account = "running"

    static var isRunning: Bool {
        get {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne,
            ]
            var result: AnyObject?
            guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
                  let data = result as? Data else { return false }
            return data == Data([1])
        }
        set {
            let match: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account,
            ]
            let value = Data([newValue ? 1 : 0])
            let update: [String: Any] = [kSecValueData as String: value]
            if SecItemUpdate(match as CFDictionary, update as CFDictionary) == errSecItemNotFound {
                var add = match
                add[kSecValueData as String] = value
                // Readable while the phone is locked, since Control Center works on the Lock Screen.
                add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
                SecItemAdd(add as CFDictionary, nil)
            }
        }
    }
}
