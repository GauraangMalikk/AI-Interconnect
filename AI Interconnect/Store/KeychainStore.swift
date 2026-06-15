//
//  KeychainStore.swift
//  AI Interconnect
//
//  Minimal Keychain wrapper for the AIOS hub bearer token. Stored as a generic
//  password keyed by a fixed service+account so it survives app restarts and stays
//  out of UserDefaults/plist backups in cleartext.
//

import Foundation
import Security

enum KeychainStore {
    private static let service = "Test.AI-Interconnect.aios-token"
    private static let hubAccount = "aios-hub"
    private static let remoteKeyAccount = "remote-api-key"

    static func readToken() -> String? { read(account: hubAccount) }
    @discardableResult static func writeToken(_ token: String) -> Bool { write(token, account: hubAccount) }

    static func readRemoteAPIKey() -> String? { read(account: remoteKeyAccount) }
    @discardableResult static func writeRemoteAPIKey(_ key: String) -> Bool { write(key, account: remoteKeyAccount) }

    // MARK: - Generic helpers

    private static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    private static func write(_ value: String, account: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return delete(account: account) }
        let data = Data(trimmed.utf8)
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let status = SecItemUpdate(baseQuery as CFDictionary, attrs as CFDictionary)
        if status == errSecSuccess { return true }
        if status == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            return SecItemAdd(addQuery as CFDictionary, nil) == errSecSuccess
        }
        return false
    }

    @discardableResult
    private static func delete(account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
