// QQ 音乐凭证 Keychain 存储。
// Adapted from Wow-CaiCai/Coda Core/Storage/MusicProvider.swift
// (ProviderCredentialDefaults, AGPL-3.0 project; MIT-lineage per
// ThirdPartyNotices/Beans-Music.md). MeloX 移植改造：
// - 命名空间换为 melox.qqmusic（键/服务名）；
// - 类型加 nonisolated（工程默认 MainActor 隔离）；
// - 无凭证时不写 UserDefaults/日志（沿用 Coda 的安全实践）。
import Foundation
import Security

/// QQ 音乐登录凭证持久化（Keychain，不落 UserDefaults）。
/// macOS 上重复读会被缓存（签名路径上每次进程只读一次 Keychain）。
nonisolated final class QQMusicCredentialStore {
    nonisolated static let shared = QQMusicCredentialStore()

    nonisolated static let service = "MeloX.qqmusic.credentials"

    private let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: service,
    ]

    private(set) var lastError: OSStatus?

    #if os(macOS)
    // 签名路径上反复读取凭证：每个键每进程只访问一次 Keychain，
    // 包括取消授权之后。成功写入会替换缓存，新登录立即生效。
    private let credentialLock = NSRecursiveLock()
    private var cachedCredentials: [String: Data] = [:]
    private var attemptedReads: Set<String> = []
    #endif

    nonisolated func data(forKey key: String) -> Data? {
        #if os(macOS)
        credentialLock.lock()
        defer { credentialLock.unlock() }
        if attemptedReads.contains(key) { return cachedCredentials[key] }
        #endif
        var q = query
        q[kSecAttrAccount as String] = key
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &result)
        lastError = status == errSecSuccess ? nil : status
        let data = status == errSecSuccess ? result as? Data : nil
        #if os(macOS)
        attemptedReads.insert(key)
        cachedCredentials[key] = data
        #endif
        return data
    }

    nonisolated func dictionary(forKey key: String) -> [String: Any]? {
        guard let data = data(forKey: key) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    nonisolated func string(forKey key: String) -> String? {
        data(forKey: key).flatMap { String(data: $0, encoding: .utf8) }
    }

    @discardableResult
    nonisolated func set(_ value: Any, forKey key: String) -> Bool {
        #if os(macOS)
        credentialLock.lock()
        defer { credentialLock.unlock() }
        #endif
        let data: Data?
        if let bytes = value as? Data { data = bytes }
        else if let text = value as? String { data = Data(text.utf8) }
        else { data = try? JSONSerialization.data(withJSONObject: value) }
        guard let data else { return false }
        var q = query
        q[kSecAttrAccount as String] = key
        let attributes = [kSecValueData as String: data]
        var status = SecItemUpdate(q as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            q[kSecValueData as String] = data
            q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            status = SecItemAdd(q as CFDictionary, nil)
        }
        lastError = status == errSecSuccess ? nil : status
        #if os(macOS)
        if status == errSecSuccess {
            attemptedReads.insert(key)
            cachedCredentials[key] = data
        }
        #endif
        return status == errSecSuccess
    }

    nonisolated func removeObject(forKey key: String) {
        #if os(macOS)
        credentialLock.lock()
        defer { credentialLock.unlock() }
        #endif
        var q = query
        q[kSecAttrAccount as String] = key
        let status = SecItemDelete(q as CFDictionary)
        lastError = status == errSecSuccess || status == errSecItemNotFound ? nil : status
        #if os(macOS)
        if status == errSecSuccess || status == errSecItemNotFound {
            attemptedReads.insert(key)
            cachedCredentials[key] = nil
        }
        #endif
    }
}
