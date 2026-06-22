import Foundation
import Security

final class AIConfigurationStore {
    private enum Account {
        static let accessKey = "access-key"
        static let secretKey = "secret-key"

        static func accessKey(profileID: UUID) -> String {
            "\(profileID.uuidString)-access-key"
        }

        static func secretKey(profileID: UUID) -> String {
            "\(profileID.uuidString)-secret-key"
        }
    }

    private let defaults: UserDefaults
    private let keychain: KeychainClient

    init(
        defaults: UserDefaults = .standard,
        keychain: KeychainClient = KeychainClient(service: "com.example.AIToDoRPG.ai-provider")
    ) {
        self.defaults = defaults
        self.keychain = keychain
    }

    func loadConfiguration() -> AIProviderConfiguration {
        guard let data = defaults.data(forKey: AIProviderConfiguration.defaultsKey),
              let value = try? JSONDecoder().decode(AIProviderConfiguration.self, from: data) else {
            return .default
        }
        return value
    }

    func loadProfiles() -> [AIProviderProfile] {
        if let data = defaults.data(forKey: AIProviderProfile.defaultsKey),
           let profiles = try? JSONDecoder().decode([AIProviderProfile].self, from: data),
           !profiles.isEmpty {
            return profiles.sortedForUse()
        }

        let legacyConfiguration = loadConfiguration()
        let profile = AIProviderProfile(
            configuration: legacyConfiguration,
            isEnabled: legacyConfiguration.isEnabled,
            sortOrder: 0
        )
        migrateLegacyCredentialsIfNeeded(to: profile.id)
        try? saveProfiles([profile])
        return [profile]
    }

    func saveProfiles(_ profiles: [AIProviderProfile]) throws {
        let data = try JSONEncoder().encode(profiles)
        defaults.set(data, forKey: AIProviderProfile.defaultsKey)
    }

    func saveConfiguration(_ configuration: AIProviderConfiguration) throws {
        let data = try JSONEncoder().encode(configuration)
        defaults.set(data, forKey: AIProviderConfiguration.defaultsKey)
    }

    func loadCredentials() throws -> AICredentials {
        AICredentials(
            accessKey: try keychain.read(account: Account.accessKey) ?? "",
            secretKey: try keychain.read(account: Account.secretKey) ?? ""
        )
    }

    func loadCredentials(profileID: UUID) throws -> AICredentials {
        AICredentials(
            accessKey: try keychain.read(account: Account.accessKey(profileID: profileID)) ?? "",
            secretKey: try keychain.read(account: Account.secretKey(profileID: profileID)) ?? ""
        )
    }

    func credentialStatus() -> AICredentialStatus {
        AICredentialStatus(
            hasAccessKey: ((try? keychain.read(account: Account.accessKey)) ?? nil)?.isEmpty == false,
            hasSecretKey: ((try? keychain.read(account: Account.secretKey)) ?? nil)?.isEmpty == false
        )
    }

    func credentialStatus(profileID: UUID) -> AICredentialStatus {
        AICredentialStatus(
            hasAccessKey: ((try? keychain.read(account: Account.accessKey(profileID: profileID))) ?? nil)?.isEmpty == false,
            hasSecretKey: ((try? keychain.read(account: Account.secretKey(profileID: profileID))) ?? nil)?.isEmpty == false
        )
    }

    func credentialStatuses(for profiles: [AIProviderProfile]) -> [UUID: AICredentialStatus] {
        Dictionary(uniqueKeysWithValues: profiles.map { profile in
            (profile.id, credentialStatus(profileID: profile.id))
        })
    }

    func updateCredentials(accessKey: String, secretKey: String) throws {
        let cleanedAccessKey = accessKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedSecretKey = secretKey.trimmingCharacters(in: .whitespacesAndNewlines)

        if !cleanedAccessKey.isEmpty {
            try keychain.save(cleanedAccessKey, account: Account.accessKey)
        }

        if !cleanedSecretKey.isEmpty {
            try keychain.save(cleanedSecretKey, account: Account.secretKey)
        }
    }

    func updateCredentials(profileID: UUID, accessKey: String, secretKey: String) throws {
        let cleanedAccessKey = accessKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedSecretKey = secretKey.trimmingCharacters(in: .whitespacesAndNewlines)

        if !cleanedAccessKey.isEmpty {
            try keychain.save(cleanedAccessKey, account: Account.accessKey(profileID: profileID))
        }

        if !cleanedSecretKey.isEmpty {
            try keychain.save(cleanedSecretKey, account: Account.secretKey(profileID: profileID))
        }
    }

    func clearCredentials() throws {
        try keychain.delete(account: Account.accessKey)
        try keychain.delete(account: Account.secretKey)
    }

    func clearCredentials(profileID: UUID) throws {
        try keychain.delete(account: Account.accessKey(profileID: profileID))
        try keychain.delete(account: Account.secretKey(profileID: profileID))
    }

    private func migrateLegacyCredentialsIfNeeded(to profileID: UUID) {
        guard let legacyAccessKey = try? keychain.read(account: Account.accessKey),
              !legacyAccessKey.isEmpty else { return }
        try? keychain.save(legacyAccessKey, account: Account.accessKey(profileID: profileID))
        if let legacySecretKey = try? keychain.read(account: Account.secretKey),
           !legacySecretKey.isEmpty {
            try? keychain.save(legacySecretKey, account: Account.secretKey(profileID: profileID))
        }
    }
}

struct KeychainClient {
    let service: String

    func read(account: String) throws -> String? {
        var query = baseQuery(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainError.unhandled(status) }
        guard let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func save(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        var query = baseQuery(account: account)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else { throw KeychainError.unhandled(updateStatus) }

        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(query as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw KeychainError.unhandled(addStatus) }
    }

    func delete(account: String) throws {
        let status = SecItemDelete(baseQuery(account: account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unhandled(status)
        }
    }

    private func baseQuery(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

enum KeychainError: LocalizedError, Equatable {
    case unhandled(OSStatus)

    var errorDescription: String? {
        switch self {
        case .unhandled(let status):
            "Keychain 操作失败（OSStatus \(status)）。"
        }
    }
}
