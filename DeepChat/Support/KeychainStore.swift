import Foundation
import Security

enum KeychainError: Error, LocalizedError {
    case unexpectedStatus(OSStatus)
    case dataEncoding

    var errorDescription: String? {
        switch self {
        case .unexpectedStatus(let status):
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "未知错误"
            return "钥匙串错误（\(status)）：\(message)"
        case .dataEncoding:
            return "无法编码 API Key"
        }
    }
}

final class KeychainStore {
    private let service: String
    private let account: String

    init(service: String = "com.deepchat.ios",
         account: String = "deepseek-api-key") {
        self.service = service
        self.account = account
    }

    func read() -> String? {
        readChecked().value
    }

    /// Reads the stored key and reports the actual Keychain status, so callers
    /// can distinguish "not saved yet" from "Keychain is unavailable" (for
    /// example errSecMissingEntitlement in a TrollStore build).
    func readChecked() -> (value: String?, status: OSStatus?) {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecSuccess,
           let data = item as? Data,
           let value = String(data: data, encoding: .utf8) {
            return (value, nil)
        }
        if status == errSecItemNotFound {
            return (nil, nil)
        }
        return (nil, status)
    }

    func save(_ value: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainError.dataEncoding
        }

        let query = baseQuery()
        let attributes: [String: Any] = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)

        if updateStatus == errSecItemNotFound {
            var addQuery = query
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            if addStatus != errSecSuccess {
                throw KeychainError.unexpectedStatus(addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw KeychainError.unexpectedStatus(updateStatus)
        }
    }

    func delete() {
        SecItemDelete(baseQuery() as CFDictionary)
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

/// App-private fallback for installations where the Keychain is unavailable
/// (notably some unsigned TrollStore builds that lack Keychain entitlements).
/// The file stays inside the app sandbox, is protected by Data Protection and
/// is excluded from backups.
enum PrivateSecretStore {
    private static var directoryURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("DeepChat", isDirectory: true)
    }

    private static var fileURL: URL {
        directoryURL.appendingPathComponent("credential.json")
    }

    static func read() -> String? {
        guard let data = try? Data(contentsOf: fileURL),
              let raw = try? JSONSerialization.jsonObject(with: data),
              let object = raw as? [String: Any],
              let key = object["api_key"] as? String else {
            return nil
        }
        let trimmed = key.trimmed
        return trimmed.isEmpty ? nil : trimmed
    }

    static func save(_ key: String) throws {
        try FileManager.default.createDirectory(at: directoryURL,
                                                withIntermediateDirectories: true,
                                                attributes: nil)
        let data = try JSONSerialization.data(withJSONObject: ["api_key": key], options: [])
        try data.write(to: fileURL,
                       options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])

        var target = fileURL
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? target.setResourceValues(values)
    }

    static func delete() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
