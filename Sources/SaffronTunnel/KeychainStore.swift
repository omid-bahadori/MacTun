import Foundation
import Security

enum KeychainStore {
    private static let service = "com.mactun.client"

    static func save(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        SecItemDelete([kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account] as CFDictionary)
        let result = SecItemAdd([kSecClass: kSecClassGenericPassword, kSecAttrService: service,
                                 kSecAttrAccount: account, kSecValueData: data] as CFDictionary, nil)
        guard result == errSecSuccess else { throw KeychainError(result) }
    }

    static func read(account: String) -> String {
        var item: CFTypeRef?
        let result = SecItemCopyMatching([kSecClass: kSecClassGenericPassword, kSecAttrService: service,
                                          kSecAttrAccount: account, kSecReturnData: true] as CFDictionary, &item)
        guard result == errSecSuccess, let data = item as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    struct KeychainError: LocalizedError {
        let status: OSStatus
        var errorDescription: String? { SecCopyErrorMessageString(status, nil) as String? ?? "Keychain error \(status)" }
    }
}
