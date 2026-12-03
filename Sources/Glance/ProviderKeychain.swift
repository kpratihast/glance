import Foundation
import Security
import GlanceCore

enum ProviderKeychain {
    private static let service = "dev.glance.prototype.provider-key"
    private static func query(_ configuration: LocalServerConfiguration) throws -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: try configuration.validatedURL().absoluteString]
    }
    static func read(_ configuration: LocalServerConfiguration) throws -> String {
        var query = try query(configuration)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var value: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &value)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess, let data = value as? Data, let key = String(data: data, encoding: .utf8) else { throw failure(status) }
        return key
    }
    static func write(_ key: String, configuration: LocalServerConfiguration) throws {
        let query = try query(configuration)
        if key.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw failure(status) }
            return
        }
        let attributes = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var item = query.merging(attributes) { _, new in new }
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw failure(status) }
    }
    private static func failure(_ status: OSStatus) -> NSError {
        NSError(domain: "GlanceKeychain", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Could not access the provider key in macOS Keychain (\(status)). Settings were not saved."])
    }
}
