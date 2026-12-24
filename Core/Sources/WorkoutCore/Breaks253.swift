import Foundation

/*
 * 2.53 "A named break, not counted" (his pick, 24 Dec 2026).
 *
 * A break is a stretch of days he did not train, with a name: Ill, Travel or
 * Other. It has a first day and a last day, or it is still running. Days
 * inside a break are never counted against him: no page calls their sessions
 * missed, behind or owed, and the figures leave them out.
 *
 * Where breaks come from:
 *   · his own illness taps (Not well › I am ill; the same on every device
 *     through the shared illness note) — one break per illness, from the first
 *     ill day to the last day he rested;
 *   · illnesses before the one that runs (kept beside the taps);
 *   · breaks he enters himself for the past ("You did not train from 2 to
 *     23 Dec. What was it?"), kept in the same shared note.
 *
 * The public surface is small on purpose — other parts count with it:
 *   Breaks253.list(...)        every break, oldest first
 *   Breaks253.breakDays(...)   the day keys ("yyyy-mm-dd") inside any break
 *   Breaks253.breakOn(...)     the break a day lies in, or nil
 *   TrainingBreak.label(...)   "Ill · 2–23 Dec"
 *
 * Pure: no clock but the `today` handed in, no files.
 */

public enum BreakKind: String, Codable, CaseIterable, Equatable, Sendable {
    case ill, travel, other

    /* The one word shown for the kind: "Ill", "Travel", "Other". */
    public var word: String {
        switch self {
        case .ill: return "Ill"
        case .travel: return "Travel"
        case .other: return "Other"
        }
    }
}

public struct TrainingBreak: Codable, Equatable, Identifiable, Sendable {
    /* The same on every device: "ill|<first day>" for an illness, a made-up one for a break he entered. */
    public var id: String
    public var kind: BreakKind
    /* First day, "yyyy-mm-dd". */
    public var from: String
    /* Last day; nil while the break is still running. */
    public var to: String?
    /* When he last changed it (a break he entered): the newer of two devices' versions stands. */
    public var at: Date
    /* He removed it: kept as a mark so another device does not bring it back. */
    public var removed: Bool

    public init(id: String = UUID().uuidString, kind: BreakKind, from: String, to: String?,
                at: Date = Date(timeIntervalSince1970: 0), removed: Bool = false) {
        self.id = id; self.kind = kind; self.from = from; self.to = to; self.at = at; self.removed = removed
    }

    enum CodingKeys: String, CodingKey { case id, kind, from, to, at, removed }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = (try? c.decode(BreakKind.self, forKey: .kind)) ?? .other   // a kind a later version adds reads as Other
        from = try c.decode(String.self, forKey: .from)
        to = try c.decodeIfPresent(String.self, forKey: .to)
        at = try c.decodeIfPresent(Date.self, forKey: .at) ?? Date(timeIntervalSince1970: 0)
        removed = try c.decodeIfPresent(Bool.self, forKey: .removed) ?? false
    }

    /* Still running on `today` (no last day yet, or one that lies ahead). */
    public func isRunning(today: String) -> Bool { to.map { $0 > today } ?? true }

    /* The last day that counts on `today`: its own last day, or today while it runs. Never before the first day. */
    public func lastDay(today: String) -> String { max(from, min(to ?? today, today)) }

    /* Every day of the break up to `today`, oldest first; empty when it starts after today. */
    public func days(today: String) -> [String] {
        guard from <= today, parseDayKey(from) != nil else { return [] }
        let n = min(RuleBook.daysBetween(from, lastDay(today: today)), 800)
        return (0...max(0, n)).map { PlanView.addDays(from, $0) }
    }

    /* How many days it has lasted up to `today`. */
    public func dayCount(today: String) -> Int { days(today: today).count }

    /* "Ill · 2–23 Dec", "Travel · 28 Dec–3 Jan", "Ill · 5 Dec", "Ill · since 2 Dec". */
    public func label(today: String) -> String {
        kind.word + " \u{00B7} " + Breaks253.span(from: from, to: isRunning(today: today) ? nil : to)
    }
}

public enum Breaks253 {

    /* Shortest gap he is asked about: four days with nothing recorded. */
    public static let askAfterDays = 4

    // MARK: the list

    /*
     * Every break, oldest first: the illness in `health`, the illnesses before
     * it, and the breaks he entered. Removed ones are left out. Two breaks of
     * the same kind that touch or overlap are shown as one.
     *
     * Fix round (findings 4 and 12). Who wins a name ("ill|<first ill day>"):
     *   1. the illness that runs now — an illness that came on top of an earlier one carries the earlier
     *      one's first day, and was skipped before because the earlier one was seen first;
     *   2. the shared note (`entered` also holds the illnesses that are over, the same on every device);
     *   3. the illnesses before it that only this device still knows.
     * An earlier illness that never got a well day ended when the next one began: it is never a break
     * without an end.
     */
    public static func list(health: RBHealthTaps, past: [RBHealthTaps] = [], settings: RuleBookSettings = RuleBookSettings(),
                            entered: [TrainingBreak] = [], today: String) -> [TrainingBreak] {
        var all: [TrainingBreak] = []
        var seen = Set<String>()
        if let b = illness(health, settings: settings), b.from <= today { all.append(b); seen.insert(b.id) }
        let gone = Set(entered.filter(\.removed).map(\.id))
        all.removeAll { gone.contains($0.id) }
        for b in entered where !b.removed && b.from <= today && parseDayKey(b.from) != nil {
            // A name is listed once. A break he entered himself has a name of its own and is never left out here.
            if b.id.hasPrefix(illPrefix), !seen.insert(b.id).inserted { continue }
            all.append(b)
        }
        for b in records(past: past, health: health, settings: settings) where b.from <= today && !gone.contains(b.id) {
            if seen.insert(b.id).inserted { all.append(b) }
        }
        all.sort { ($0.from, $0.id) < ($1.from, $1.id) }
        var out: [TrainingBreak] = []
        for b in all {
            if let i = out.lastIndex(where: { $0.kind == b.kind && touches($0, b, today: today) }) {
                // One break: the earlier first day; still running if either is; else the later last day.
                let running = out[i].to == nil || b.to == nil
                out[i].to = running ? nil : max(out[i].to ?? "", b.to ?? "")
                out[i].from = min(out[i].from, b.from)
            } else {
                out.append(b)
            }
        }
        return out
    }

    /* The break an illness makes: from its first ill day to the last day he rested; nil without an illness. */
    public static func illness(_ h: RBHealthTaps, settings: RuleBookSettings = RuleBookSettings()) -> TrainingBreak? {
        guard let first = RuleBook.wayBackStart(h), let ill = h.illSince else { return nil }
        var last: String?
        if let free = h.symptomFreeSince {
            // After fever or chest: the rest days after the well day belong to the break. A cold ends the day before the well day.
            last = h.illness == .belowNeck ? PlanView.addDays(free, max(1, settings.feverRestHours / 24)) : PlanView.addDays(free, -1)
            last = max(last ?? ill, first)
        }
        return TrainingBreak(id: "ill|" + first, kind: .ill, from: first, to: last)
    }

    /* The name of a break made by an illness: "ill|<first ill day>". */
    public static let illPrefix = "ill|"

    /* A break he entered himself (Ill, Travel, Other) — not one the app keeps for an illness from his Not well taps. */
    public static func isHisOwn(_ b: TrainingBreak) -> Bool { !b.id.hasPrefix(illPrefix) }

    /*
     * Fix round (findings 4 and 12): the illnesses before the one in `health`, each as a break with an END,
     * ready to be kept in the shared note so every device lists the same breaks. One that never got a well
     * day ended the day before the next illness began. One whose name the illness in `health` carries (it
     * came on top) is left out: that illness covers its days. Two with the same name: the longer one.
     */
    public static func records(past: [RBHealthTaps], health: RBHealthTaps, settings: RuleBookSettings = RuleBookSettings(),
                               at: Date = Date(timeIntervalSince1970: 0)) -> [TrainingBreak] {
        let running = illness(health, settings: settings)?.id
        let starts = (past + [health]).compactMap(\.illSince)
        var by: [String: TrainingBreak] = [:]
        for h in past {
            guard var b = illness(h, settings: settings), let ill = h.illSince, b.id != running else { continue }
            if b.to == nil {
                let next = starts.filter { $0 > ill }.min()
                b.to = max(b.from, next.map { PlanView.addDays($0, -1) } ?? ill)
            }
            b.at = at
            if let have = by[b.id], (have.to ?? "") >= (b.to ?? "") { continue }
            by[b.id] = b
        }
        return by.values.sorted { ($0.from, $0.id) < ($1.from, $1.id) }
    }

    /*
     * Of `records`, the ones the shared note does not hold yet, or holds shorter (a record only ever grows,
     * so two devices that know different things can never write it back and forth). Empty: nothing to add.
     */
    public static func missing(_ records: [TrainingBreak], in entered: [TrainingBreak]) -> [TrainingBreak] {
        records.filter { r in
            guard let have = entered.first(where: { $0.id == r.id }) else { return true }
            return !have.removed && (have.to ?? "9999-12-31") < (r.to ?? "9999-12-31")
        }
    }

    /*
     * Fix round (finding 8): a break he entered as "Still running" ends by itself on the day before the
     * first session done after its first day (`done`: BackPlan253.doneDays — a run, ride, swim, strength
     * or brick, or an extra entered as training). Returned: the breaks that changed, stamped later than
     * they were, ready to join into the shared note. Before, such a break never ended: every later day
     * stayed grey and reminders stayed off for good.
     */
    public static func endedBySession(_ entered: [TrainingBreak], done: Set<String>, today: String, now: Date) -> [TrainingBreak] {
        entered.compactMap { b in
            guard !b.removed, b.to == nil, isHisOwn(b), let first = done.filter({ $0 > b.from && $0 <= today }).min() else { return nil }
            var out = b
            out.to = PlanView.addDays(first, -1)
            out.at = max(now, b.at.addingTimeInterval(0.001))
            return out
        }
    }

    private static func touches(_ a: TrainingBreak, _ b: TrainingBreak, today: String) -> Bool {
        let aLast = a.to ?? "9999-12-31", bLast = b.to ?? "9999-12-31"
        return b.from <= PlanView.addDays(min(aLast, "9999-12-30"), 1) && a.from <= PlanView.addDays(min(bLast, "9999-12-30"), 1)
    }

    // MARK: the days

    /* The day keys inside any break, up to `today`. Pages count without these days and draw them grey. */
    public static func breakDays(_ breaks: [TrainingBreak], today: String) -> Set<String> {
        var out = Set<String>()
        for b in breaks where !b.removed { out.formUnion(b.days(today: today)) }
        return out
    }

    /* The break `day` lies in (the one that began last, when two overlap); nil when it lies in none. */
    public static func breakOn(_ day: String, in breaks: [TrainingBreak], today: String) -> TrainingBreak? {
        breaks.filter { !$0.removed && $0.from <= day && day <= $0.lastDay(today: today) && day <= today }
            .max { ($0.from, $0.id) < ($1.from, $1.id) }
    }

    // MARK: words

    /* "2–23 Dec", "28 Dec–3 Jan", "5 Dec", "since 2 Dec" (no last day). */
    public static func span(from: String, to: String?) -> String {
        guard let a = parseDayKey(from) else { return from }
        let day = DateFormatter(); day.calendar = utc; day.timeZone = utc.timeZone
        day.locale = Locale(identifier: "en_GB"); day.dateFormat = "d MMM"
        guard let to, let b = parseDayKey(to) else { return "since " + day.string(from: a) }
        if to == from { return day.string(from: a) }
        if from.prefix(7) == to.prefix(7) {
            let d = DateFormatter(); d.calendar = utc; d.timeZone = utc.timeZone
            d.locale = Locale(identifier: "en_GB"); d.dateFormat = "d"
            return d.string(from: a) + "\u{2013}" + day.string(from: b)
        }
        return day.string(from: a) + "\u{2013}" + day.string(from: b)
    }

    // MARK: breaks he enters, on two devices

    /*
     * A break he entered or changed, ready to keep: the first day never after the last,
     * neither after `today`, stamped later than the version it replaces.
     */
    public static func entered(_ b: TrainingBreak, replacing old: TrainingBreak? = nil, today: String, now: Date) -> TrainingBreak {
        var out = b
        out.from = min(b.from, today)
        if let to = b.to { out.to = max(out.from, min(to, today)) }
        out.at = max(now, (old?.at ?? Date(timeIntervalSince1970: 0)).addingTimeInterval(0.001))
        return out
    }

    /*
     * The entered breaks of two devices, joined: by id, the later change stands
     * (a removal too); on the same moment the same one wins on both devices.
     */
    public static func join(_ a: [TrainingBreak], _ b: [TrainingBreak]) -> [TrainingBreak] {
        var by: [String: TrainingBreak] = [:]
        for x in a + b {
            guard let have = by[x.id] else { by[x.id] = x; continue }
            if x.at > have.at || (x.at == have.at && order(have) < order(x)) { by[x.id] = x }
        }
        return by.values.sorted { ($0.from, $0.id) < ($1.from, $1.id) }
    }

    private static func order(_ b: TrainingBreak) -> String {
        (b.removed ? "1" : "0") + "|" + b.from + "|" + (b.to ?? "") + "|" + b.kind.rawValue
    }

    // MARK: the gap he is asked about

    /*
     * The days with nothing recorded that end yesterday: from the day after the
     * last day something was done (`lastDone`) to the day before `today`. Nil when
     * that is fewer than four days, or when nothing was ever done.
     */
    public static func gap(lastDone: String?, today: String) -> (from: String, to: String, days: Int)? {
        guard let lastDone, lastDone < today else { return nil }
        let n = RuleBook.daysBetween(lastDone, today) - 1
        guard n >= askAfterDays else { return nil }
        return (PlanView.addDays(lastDone, 1), PlanView.addDays(today, -1), n)
    }

    /* "You did not train from 2 to 23 Dec. What was it?" */
    public static func question(from: String, to: String) -> String {
        "You did not train from \(spanWords(from: from, to: to)). What was it?"
    }

    /* "2 to 23 Dec", "28 Dec to 3 Jan" */
    static func spanWords(from: String, to: String) -> String {
        span(from: from, to: to).replacingOccurrences(of: "\u{2013}", with: " to ")
    }
}
