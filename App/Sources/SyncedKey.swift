import Foundation
import Security

/*
 * 2.41: a key he types once reaches all his devices through iCloud Keychain.
 * Before 2.41 the Claude and Garmin keys were kept on one device only: a key
 * typed on the Mac never showed on the iPhone. A key saved the old way is
 * moved over by itself the first time it is read, so he never types it again
 * on the device where it already is.
 */
struct SyncedKey {
    let service: String
    let account: String

    private var base: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    /* The shared copy: iCloud Keychain, which on the Mac lives in the data-protection keychain. */
    private var synced: [String: Any] {
        var q = base
        q[kSecAttrSynchronizable as String] = kCFBooleanTrue
        q[kSecUseDataProtectionKeychain as String] = true
        return q
    }

    /* Never deletes a working key before the new one is safely stored. */
    @discardableResult
    func save(_ key: String) -> Bool {
        let data = Data(key.utf8)
        let update: [String: Any] = [kSecValueData as String: data,
                                     kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        var ok = SecItemUpdate(synced as CFDictionary, update as CFDictionary) == errSecSuccess
        if !ok {
            var item = synced
            item[kSecValueData as String] = data
            // Synced items may not be "this device only"; after first unlock keeps the locked-phone morning read.
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            ok = SecItemAdd(item as CFDictionary, nil) == errSecSuccess
        }
        if ok { SecItemDelete(base as CFDictionary) }   // the old device-only copy, once the shared one is there
        return ok
    }

    func read() -> String? {
        if let text = Self.copy(synced) { return text }
        // A key saved before 2.41 (this device only): copy it to the shared one; save() removes the old one only on success.
        guard let old = Self.copy(base) else { return nil }
        save(old)
        return old
    }

    func remove() {
        SecItemDelete(synced as CFDictionary)
        SecItemDelete(base as CFDictionary)
    }

    private static func copy(_ match: [String: Any]) -> String? {
        var query = match
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess, let data = out as? Data,
              let text = String(data: data, encoding: .utf8), !text.isEmpty else { return nil }
        return text
    }
}
