import Foundation

extension GarminMorning {
    /*
     * 2.9: when the Body numbers are read again. After half an hour as before, and at once on the FIRST try of a new
     * day while the numbers held are from an earlier day (AMS Tria Menu found the Mac's garmin-body.json a day old).
     * Only the first try: between midnight and the watch's sync Garmin answers empty, and that must not make the app
     * ask every few minutes.
     */
    public static func bodyReadDue(lastTried: Date?, heldDay: String?, now: Date) -> Bool {
        if mayRead(lastTried: lastTried, now: now) { return true }
        let triedToday = lastTried.map { dayKey($0) == dayKey(now) } ?? false
        guard let heldDay, !triedToday else { return false }
        return heldDay != dayKey(now)
    }
}

extension GarminMorning {
    /*
     * 2.48: the "last tried" mark kept after a read that FAILED, so the next read comes after two minutes
     * (`retryAfterFailure`) and not after the half hour a good read waits. No new field in any file.
     */
    public static func triedMark(afterFailureAt now: Date) -> Date {
        now.addingTimeInterval(-(readEvery - retryAfterFailure))
    }
}

extension GarminActivity {
    /*
     * 2.48: is this answer a list of activities (also an empty one)? "Nothing" (no content) counts as an
     * empty list. An error text or any other shape does not — it must never be read as "no activities".
     */
    public static func isActivityList(_ json: Any?) -> Bool {
        guard let json else { return true }
        if json is [[String: Any]] { return true }
        if let a = json as? [Any] { return a.isEmpty }
        guard let dict = json as? [String: Any] else { return false }
        return ["activities", "activityList"].contains { dict[$0] is [Any] }
    }
}
