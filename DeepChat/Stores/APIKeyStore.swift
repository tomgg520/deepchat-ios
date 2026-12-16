import Foundation
import Combine

final class APIKeyStore: ObservableObject {
    @Published private(set) var apiKey: String
    /// True when the key had to be stored in the app-private fallback because
    /// the system Keychain was unavailable (errSecMissingEntitlement).
    @Published private(set) var usesFallback: Bool

    private let store: KeychainStore

    init() {
        let store = KeychainStore()
        self.store = store
        let checked = store.readChecked()
        if let value = checked.value?.trimmed, !value.isEmpty {
            self.apiKey = value
            self.usesFallback = false
        } else if let local = PrivateSecretStore.read() {
            self.apiKey = local
            self.usesFallback = true
        } else {
            self.apiKey = ""
            self.usesFallback = false
        }
    }

    var hasKey: Bool {
        !apiKey.trimmed.isEmpty
    }

    func save(_ raw: String) throws {
        let key = raw.trimmed
        do {
            try store.save(key)
            PrivateSecretStore.delete()
            apiKey = key
            usesFallback = false
        } catch KeychainError.unexpectedStatus(let status) where status == errSecMissingEntitlement {
            try PrivateSecretStore.save(key)
            apiKey = key
            usesFallback = true
        }
    }

    func clear() {
        store.delete()
        PrivateSecretStore.delete()
        apiKey = ""
        usesFallback = false
    }
}
