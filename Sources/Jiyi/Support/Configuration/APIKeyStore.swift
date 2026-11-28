import Foundation
import Security

/// The AI API key lives in the login keychain, never in the preferences file:
/// a generic password under the bundle identifier. The app that writes it is
/// on the item's access list, and that list follows the signing certificate,
/// so rebuilt signed apps read it without a prompt.
enum APIKeyStore {
    private static var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Branding.bundleIdentifier,
            kSecAttrAccount as String: "ai.apiKey"
        ]
    }

    /// Empty when no key is stored or the keychain refuses.
    static func read() -> String {
        var request = query
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            if status != errSecItemNotFound {
                AppLogger.log("keychain read failed status=\(status)")
            }
            return ""
        }
        return String(decoding: data, as: UTF8.self)
    }

    /// Stores `key`; an empty key deletes the item so nothing is left behind.
    /// Returns false when the keychain refused.
    @discardableResult
    static func write(_ key: String) -> Bool {
        let status: OSStatus
        if key.isEmpty {
            let deleted = SecItemDelete(query as CFDictionary)
            status = deleted == errSecItemNotFound ? errSecSuccess : deleted
        } else {
            let data = Data(key.utf8)
            let updated = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
            if updated == errSecItemNotFound {
                var item = query
                item[kSecValueData as String] = data
                item[kSecAttrLabel as String] = "\(Branding.englishName) AI API Key"
                status = SecItemAdd(item as CFDictionary, nil)
            } else {
                status = updated
            }
        }
        if status != errSecSuccess {
            AppLogger.log("keychain write failed status=\(status) empty=\(key.isEmpty)")
        }
        return status == errSecSuccess
    }
}
