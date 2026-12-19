import Foundation
import Security

public actor KeychainCredentialStore: CredentialStore {
    public private(set) var lastStatus: Int32 = 0
    private let service: String
    public init(service: String) { self.service = service }

    private func query(_ reference: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service,
         kSecAttrAccount as String: reference, kSecAttrSynchronizable as String: false,
         kSecUseDataProtectionKeychain as String: true]
    }

    public func read(_ reference: String) throws -> Data? {
        var query = query(reference)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        lastStatus = SecItemCopyMatching(query as CFDictionary, &result)
        switch lastStatus {
        case errSecSuccess:
            guard let data = result as? Data else { throw ProviderError.keychain }
            return data
        case errSecItemNotFound: return nil
        case errSecInteractionNotAllowed: throw ProviderError.keychain
        default: throw failure()
        }
    }

    public func save(_ data: Data, reference: String) throws {
        let base = query(reference)
        var addition = base
        addition[kSecValueData as String] = data
        addition[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        lastStatus = SecItemAdd(addition as CFDictionary, nil)
        switch lastStatus {
        case errSecSuccess: return
        case errSecDuplicateItem:
            let updates: [String: Any] = [kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]
            lastStatus = SecItemUpdate(base as CFDictionary, updates as CFDictionary)
            guard lastStatus == errSecSuccess else { throw failure() }
        case errSecInteractionNotAllowed: throw ProviderError.keychain
        default: throw failure()
        }
    }

    private func failure() -> ProviderError { lastStatus == errSecMissingEntitlement ? .signing : .keychain }

    public func remove(_ reference: String) throws {
        lastStatus = SecItemDelete(query(reference) as CFDictionary)
        switch lastStatus {
        case errSecSuccess, errSecItemNotFound: return
        case errSecInteractionNotAllowed: throw ProviderError.keychain
        default: throw failure()
        }
    }
}
