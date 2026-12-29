import Foundation

/*
 * His Garmin key lives in the Keychain and nowhere else: not in the code, not
 * in the settings, not in a log, not in the file of morning numbers. The
 * repository is public, so the key is never written into anything that is
 * kept. Available after the first unlock, so the morning read can run while
 * the phone is locked.
 */
enum GarminKey {
    /* 2.41: kept in iCloud Keychain, so a key typed on one device reaches the others. */
    private static let store = SyncedKey(service: "com.schabbauer.AMSWorkoutSync.garmin", account: "personal-key")

    @discardableResult
    static func save(_ key: String) -> Bool { defer { seen.forget() }; return store.save(key) }

    static func read() -> String? { store.read() }

    static func remove() { store.remove(); seen.forget() }
    private static let seen = KeySeen()
    /* The next question looks for itself (coming to the front: a key may have arrived from another device). */
    static func lookAgain() { seen.forget() }

    /* The picture switch gives invented numbers and needs no key at all. */
    static var isFake: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["AMSWS_FAKE_GARMIN"] != nil
        #else
        return false
        #endif
    }

    static var isSaved: Bool { isFake || seen.there { read() != nil } }
}
