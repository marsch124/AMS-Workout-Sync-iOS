import Foundation

/*
 * His Anthropic key lives in the Keychain and nowhere else: not in the code,
 * not in the settings, not in a log, not in the meter. The repository is
 * public. Available after the first unlock, so a quiet answer can be asked
 * for while the phone is locked.
 */
enum ClaudeKey {
    /* 2.41: kept in iCloud Keychain, so a key typed on one device reaches the others. */
    private static let store = SyncedKey(service: "com.schabbauer.AMSWorkoutSync.claude", account: "anthropic-key")

    @discardableResult
    static func save(_ key: String) -> Bool { defer { seen.forget() }; return store.save(key) }

    static func read() -> String? { store.read() }

    static func remove() { store.remove(); seen.forget() }
    private static let seen = KeySeen()
    /* The next question looks for itself (coming to the front: a key may have arrived from another device). */
    static func lookAgain() { seen.forget() }

    /* The picture switch: a saved key, invented rows, and no network at all. */
    static var isFake: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_FAKE_CLAUDE"] != nil
        #else
        return false
        #endif
    }

    static var isSaved: Bool { isFake || seen.there { read() != nil } }

    /* What is shown instead of the key. */
    static let masked = "••••••••••••"
}
