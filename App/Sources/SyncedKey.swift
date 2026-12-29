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

/*
 * 2.79: "is there a key?" is asked by many cards each time they are drawn, and every look into the Keychain takes time.
 * A yes is remembered for half a minute, a no for a second (a key may just be arriving from another device).
 * Only the yes or no is kept, never the key.
 */
final class KeySeen: @unchecked Sendable {
    private let lock = NSLock()
    private var last: (there: Bool, at: Date)?
    /* Goes up with every save and remove: a look that began before one of them is not remembered. */
    private var round = 0

    func there(_ look: () -> Bool) -> Bool {
        lock.lock(); let known = last, began = round; lock.unlock()
        if let known {
            let age = Date().timeIntervalSince(known.at)
            if age >= 0, age < (known.there ? 30 : 1) { return known.there }
        }
        let now = look()
        lock.lock(); if round == began { last = (now, Date()) }; lock.unlock()
        return now
    }

    func forget() { lock.lock(); last = nil; round += 1; lock.unlock() }
}
