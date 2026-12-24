import Foundation

/*
 * 2.53 lane "find": the small rules behind finding and changing things. Pure; every rule has its
 * data test in Find253Tests.
 *
 *   SessionRules253   how a session is DRAWN (done, to do, missed, on a break) and whether it may be
 *                     CHANGED (moved, swapped, shortened, dragged) — one rule each, used everywhere.
 *   Shorten253        the shorter lengths the Change page offers.
 *   PhoneTabs253      the iPhone's five tabs, and where every page link lands now that Settings is
 *                     the gear on Today.
 *   DayTurn253        a week or month on show follows the calendar unless he stepped away on purpose.
 *   DeviceVersions253 "Your iPad ran 2.34 when last seen, 18 Dec. Update it." and the 60 days after which a device drops off.
 *   DeviceWords253    "Tap" is "Click" on the Mac, and nothing there is "on this phone".
 */

/* How a session is drawn, everywhere: one look, one meaning. */
public enum SessionLook: String, Sendable, CaseIterable {
    /* Recorded: the full colour and the tick. */
    case done
    /* Today or later and not recorded yet: the pale block. */
    case toDo
    /* Marked missed, or its day passed without a mark: hatched, grey frame, the word "Missed". Gone, not owed. */
    case missed
    /* Not done on a day of a named break (ill, travel): plain grey, the break's word. Not counted. */
    case onBreak
}

public enum SessionRules253 {

    /*
     * THE drawing rule. A session that is done is done, whatever day it is. One that was not done on a
     * day of a break is the break's (grey), never "missed". One he marked missed, or whose day has
     * passed without a mark, is missed. Only today and later can be "to do".
     */
    public static func look(day: String, today: String, logged: Bool, missed: Bool,
                            breakDays: Set<String> = []) -> SessionLook {
        if logged && !missed { return .done }
        if breakDays.contains(day) { return .onBreak }
        if missed || day < today { return .missed }
        return .toDo
    }

    /*
     * THE changing rule (his principle of 14 Dec 2026: a missed session is gone for ever). Only a
     * session of today or later that is neither done nor missed can be moved, swapped, shortened,
     * made a rest day or dragged. A past session without a mark is missed: no catching up, anywhere.
     */
    public static func canChange(day: String, today: String, logged: Bool, missed: Bool, isRest: Bool) -> Bool {
        !isRest && !logged && !missed && day >= today
    }

    /* A session can only land on today or a later day: on a day that has passed it would be missed at once. */
    public static func canLand(on day: String, today: String) -> Bool { day >= today }

    /* Why not, in the screen's own words; nil when the session can be changed. */
    public static func whyNot(day: String, today: String, logged: Bool, missed: Bool, isRest: Bool) -> String? {
        if isRest { return "A rest day has nothing to move." }
        if logged && !missed { return "This session is done. It stays on its day." }
        if day < today { return passedStaysWords }
        if missed { return "This session is marked missed. It stays on its day." }
        return nil
    }

    /*
     * "Edit the session…" and its day: the reason the day cannot be changed there, or nil when it can. A session
     * whose day has passed keeps its day, done or not (and so does one marked missed), as on the Change sheet;
     * everything else on the page can still be mended. Second fix round: a DONE passed session too — its day
     * could be set to a later one and the session then taken back with "Not done after all", which left an open
     * session on a later day: catching up by a side door. Only a session done today or on a coming day may
     * still have its day corrected.
     */
    public static func dayStays(day: String, today: String, logged: Bool, missed: Bool) -> String? {
        if day < today { return passedStaysWords }
        if logged && !missed { return nil }
        return whyNot(day: day, today: today, logged: logged, missed: missed, isRest: false)
    }

    /* Save on that page: why the new day is refused; nil when it may be saved (the same day always may). */
    public static func refuseDay(from day: String, to new: String, today: String, logged: Bool, missed: Bool) -> String? {
        if new == day { return nil }
        if let why = dayStays(day: day, today: today, logged: logged, missed: missed) { return why }
        if logged && !missed { return nil }
        return canLand(on: new, today: today) ? nil : pastDayWords
    }

    /* One sentence for a passed day, done or not. */
    public static let passedStaysWords = "This day has passed. The session stays where it was."

    /* Said when a drag ends on a day that has passed. */
    public static let pastDayWords = "That day has passed. Pick today or a later day."
}

/* "Shorten" on the Change page: he picks a length, he does not type one. */
public enum Shorten253 {
    /*
     * The shorter lengths offered for a session of `planned` minutes: three quarters, a half and a third
     * of it, to the nearest five, never under ten and always under the plan. Nothing for a session of
     * ten minutes or less.
     */
    public static func choices(planned: Int) -> [Int] {
        guard planned > 10 else { return [] }
        var out: [Int] = []
        for part in [0.75, 0.5, 1.0 / 3.0] {
            let minutes = max(10, Int((Double(planned) * part / 5).rounded()) * 5)
            if minutes < planned, !out.contains(minutes) { out.append(minutes) }
        }
        return out
    }
}

public extension Workout {
    /* How this session is drawn (SessionRules253.look). */
    func look(today: String, breakDays: Set<String> = []) -> SessionLook {
        // A rest day cannot be missed: once its day has passed it is still just a rest day.
        if discipline.id == "rest" && !logged && !missed { return breakDays.contains(dayKey) ? .onBreak : .toDo }
        return SessionRules253.look(day: dayKey, today: today, logged: logged, missed: missed, breakDays: breakDays)
    }

    /* Whether Change (move, swap, shorten, rest day, drag) is offered for it (SessionRules253.canChange). */
    func canChange(today: String) -> Bool {
        SessionRules253.canChange(day: dayKey, today: today, logged: logged, missed: missed, isRest: discipline.id == "rest")
    }
}

/* The iPhone's tabs (his pick, 24 Dec 2026: five tabs, Settings is the gear at the top right of Today). */
public enum PhoneTabs253 {
    /* In the bar's order. "plan" is the Sessions tab's old inner name, kept so links and switches still work. */
    public static let tabs = ["today", "plan", "progress", "body", "coach"]

    public struct Landing: Equatable, Sendable {
        public let tab: String
        /* Settings is opened over Today. */
        public let settings: Bool
    }

    /*
     * Where a page name lands on the iPhone: a link (amsworkoutsync://settings), a Home Screen action,
     * a Spotlight result, a reminder, or the DEBUG switch AMSWS_TAB. "settings" is Today with Settings
     * open; a name the bar does not know is Today.
     */
    public static func landing(page: String) -> Landing {
        let name = SystemLink.landing(page: page.lowercased(), wide: false).page
        if name == "settings" { return Landing(tab: "today", settings: true) }
        return Landing(tab: tabs.contains(name) ? name : "today", settings: false)
    }

    /* Settings lies over Today: turning to any other tab closes it, turning to Today leaves it as it is. */
    public static func closesSettings(turningTo tab: String) -> Bool { tab != "today" }
}

/* A window left open over midnight, or for a week: what it shows follows the calendar. */
public enum DayTurn253 {

    /* The week on show (its Monday) after the day changed: it follows today unless he had stepped to another week. */
    public static func week(shown: String, was: String, now: String) -> String {
        shown.isEmpty || shown == PlanView.weekStart(was) ? PlanView.weekStart(now) : shown
    }

    /* The month on show ("2026-12"), the same way. */
    public static func month(shown: String, was: String, now: String) -> String {
        shown.isEmpty || shown == String(was.prefix(7)) ? String(now.prefix(7)) : shown
    }

    /* Seconds from `now` to the next midnight of `calendar`, plus two so the new day has surely begun. */
    public static func secondsToMidnight(from now: Date, calendar: Calendar = .current) -> TimeInterval {
        let start = calendar.startOfDay(for: now)
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
        return max(1, next.timeIntervalSince(now)) + 2
    }
}

/* Which of his devices runs an older version, and which have not been seen for so long that they drop off the list. */
public enum DeviceVersions253 {
    public struct Seen: Equatable, Sendable, Identifiable {
        public let id: String
        /* "iPhone", "iPad", "Mac". */
        public let kind: String
        public let version: String
        public let build: String
        public let lastMet: Date
        public let isThis: Bool
        public init(id: String, kind: String, version: String, build: String, lastMet: Date, isThis: Bool) {
            self.id = id; self.kind = kind; self.version = version; self.build = build
            self.lastMet = lastMet; self.isThis = isThis
        }
    }

    /* A device not seen for this many days is no longer listed (and no longer counts as "behind"). */
    public static let dropAfterDays = 60

    /* The devices the list shows: this one always, the others while they were seen in the last 60 days. */
    public static func shown(_ all: [Seen], now: Date) -> [Seen] {
        let limit = now.addingTimeInterval(-Double(dropAfterDays) * 86400)
        return all.filter { $0.isThis || $0.lastMet >= limit }
    }

    /* "2.52" against "2.34.1": number by number; a missing number is 0. Negative: a is older. */
    public static func compare(_ a: String, _ b: String) -> Int {
        func parts(_ s: String) -> [Int] { s.split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 } }
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l < r ? -1 : 1 }
        }
        return 0
    }

    /* The newest version among the shown devices; nil for an empty list. */
    public static func newest(_ shown: [Seen]) -> String? {
        shown.map(\.version).max { compare($0, $1) < 0 }
    }

    /* The shown devices that run an older version than the newest one seen. Builds of one version are not compared. */
    public static func behind(_ all: [Seen], now: Date) -> [Seen] {
        let list = shown(all, now: now)
        guard let top = newest(list) else { return [] }
        return list.filter { compare($0.version, top) < 0 }
    }

    /*
     * "Your iPad ran 2.34 when last seen, 18 Dec. Update it." — only what is known: another device may have been
     * updated since. For this device: "This Mac runs 2.51.1. Update it."
     */
    public static func line(_ d: Seen, timeZone: TimeZone = .current) -> String {
        if d.isThis { return "This \(d.kind) runs \(d.version). Update it." }
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_GB"); day.timeZone = timeZone; day.dateFormat = "d MMM"
        return "Your \(d.kind) ran \(d.version) when last seen, \(day.string(from: d.lastMet)). Update it."
    }

    /* One line per device that is behind, this device first; empty when all are level. */
    public static func lines(_ all: [Seen], now: Date, timeZone: TimeZone = .current) -> [String] {
        behind(all, now: now).sorted { ($0.isThis ? 0 : 1, $0.kind) < ($1.isThis ? 0 : 1, $1.kind) }
            .map { line($0, timeZone: timeZone) }
    }
}

/* The same sentence on a Mac: a click, not a tap, and never "this phone". */
public enum DeviceWords253 {
    private static let pairs: [(String, String)] = [
        ("Tapping", "Clicking"), ("tapping", "clicking"), ("Tapped", "Clicked"), ("tapped", "clicked"),
        ("Taps", "Clicks"), ("taps", "clicks"), ("Tap", "Click"), ("tap", "click"),
        ("this iPhone", "this Mac"), ("this phone", "this Mac"), ("the phone", "the Mac")
    ]

    /* `text` as the Mac says it. Whole words only: "tape" and "Tapas" stay as they are. */
    public static func forMac(_ text: String) -> String {
        var out = text
        for (from, to) in pairs {
            let pattern = "(?<![A-Za-z])" + NSRegularExpression.escapedPattern(for: from) + "(?![A-Za-z])"
            out = out.replacingOccurrences(of: pattern, with: to, options: .regularExpression)
        }
        return out
    }

    /* `text` for the device: unchanged on the iPhone and the iPad. */
    public static func words(_ text: String, mac: Bool) -> String { mac ? forMac(text) : text }
}
