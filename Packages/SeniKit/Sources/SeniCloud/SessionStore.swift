import Foundation
import Security

/// Keeps the auth session in the keychain, in an access group shared with the widget extension
/// (so widget buttons can act as the user). Falls back to the app's own keychain when the
/// shared group isn't available (unit tests, previews).
public struct SessionStore: Sendable {
    private let service = "app.getseni.session"
    private let account = "current"
    private let accessGroup: String?

    public init(accessGroup: String? = SessionStore.sharedAccessGroup) {
        self.accessGroup = accessGroup
    }

    /// "<TeamID>.app.getseni.shared", built from the AppIdentifierPrefix in Info.plist.
    public static var sharedAccessGroup: String? {
        guard let prefix = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String,
              !prefix.isEmpty, !prefix.hasPrefix("$(") else { return nil }
        return prefix + "app.getseni.shared"
    }

    private func query() -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if let accessGroup { q[kSecAttrAccessGroup as String] = accessGroup }
        return q
    }

    public func load() -> AuthSession? {
        var q = query()
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }

    public func save(_ session: AuthSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        let attrs: [String: Any] = [
            kSecValueData as String: data,
            // widgets refresh in the background while the phone is locked
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let status = SecItemUpdate(query() as CFDictionary, attrs as CFDictionary)
        if status == errSecItemNotFound {
            var q = query()
            q.merge(attrs) { $1 }
            SecItemAdd(q as CFDictionary, nil)
        }
    }

    public func clear() {
        SecItemDelete(query() as CFDictionary)
    }
}

/// The last snapshot, shared with the widgets through the App Group.
public enum SnapshotCache {
    private static let key = "corner.snapshot.v1"
    private static var defaults: UserDefaults { UserDefaults(suiteName: CloudConfig.appGroup) ?? .standard }

    public static func load() -> CornerSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? CornerSnapshot.decoder().decode(CornerSnapshot.self, from: data)
    }

    public static func save(_ snapshot: CornerSnapshot?) {
        guard let snapshot, let data = try? CornerSnapshot.encoder().encode(snapshot) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }

    public static func clear() { defaults.removeObject(forKey: key) }
}
