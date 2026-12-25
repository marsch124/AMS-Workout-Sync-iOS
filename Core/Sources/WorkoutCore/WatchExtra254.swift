import Foundation

/*
 * 2.54 "Offer it on Today" (his pick, 25 Dec 2026). Since 2.53 the watch marks a run, ride or swim done
 * by itself — but only when a session for it is in the plan that day. A watch workout that is NOT in the
 * plan (the plan says Mobility, he rides indoors) showed only on Body, on the plate "Not in your plan and
 * not among your extras for this day."
 *
 * This is the rule that says which watch workouts Today offers to count as an extra workout, and what
 * Count it, Undo and Not this one write. Pure: Garmin's list, the plan, the extras and the plan's own
 * marks go in.
 *
 * Which are offered:
 *   - today's and yesterday's only (he opens the app the next morning);
 *   - a sport an extra can be and that is training or mobility: swim, ride, run, strength, rowing,
 *     mobility, yoga. Never a walk or a hike (Load already takes those from Health, and the watch records
 *     one most days), never a motorcycle ride, never a sport the app has no word for;
 *   - at least 10 minutes, as for a mark (GarminMark);
 *   - only what Body's plate would call "not in your plan and not among your extras": the matching is
 *     BodyTap's own, so the line on Today and the plate on Body never disagree;
 *   - never one a session's log already used ("garmin:<id>"), or is about to use.
 *
 * Never twice, on any number of devices: the extra's reference is made from the watch workout's own
 * id ("garmin-<id>"). An extra IS its reference when two copies of the plan meet (BookMerge joins extras
 * by it), so Count it on the iPhone and on the iPad, even at the same moment, ends as ONE extra.
 *
 * Put away for good, on every device: Undo and Not this one leave the plan's own "taken out" mark for
 * that reference ("extra:garmin-<id>" in `removed`). The mark travels with the plan like every other, an
 * older app carries it untouched, and a workout that has one is never offered again. Nothing new is
 * stored and the plan's stored form does not change.
 */
public enum WatchExtra {

    public static let refPrefix = "garmin-"
    public static let minimumSeconds: Double = 600
    /* What the extra's note says, in the manner of "From Workout Companion". */
    public static let note = "From Garmin"

    // MARK: the reference

    /* The reference of the extra a watch workout becomes: the same on every device. */
    public static func ref(_ activityId: Int) -> String { refPrefix + String(activityId) }

    /* The watch workout an extra was counted from; nil for an extra he added by hand. */
    public static func activityId(ofRef ref: String) -> Int? {
        guard ref.hasPrefix(refPrefix) else { return nil }
        return Int(ref.dropFirst(refPrefix.count))
    }

    static func markKey(_ activityId: Int) -> String { "extra:" + ref(activityId) }

    // MARK: which kinds

    /* The extra's kind for Garmin's sport word; nil for a workout that is never offered. */
    public static func kind(ofGarmin typeKey: String) -> String? {
        let t = typeKey.lowercased()
        // "motorcycling" holds the letters of cycling (GarminActivity.family, 2.53).
        if t.contains("motor") { return nil }
        switch BodyTap.sport(ofGarmin: typeKey) {
        case "swim": return "swim"
        case "bike": return "bike"
        case "run": return "run"
        case "strength": return "strength"
        case "rowing": return "rowing"
        case "mobility": return t.contains("yoga") ? "yoga" : "mobility"
        default: return nil   // walk, hike, multisport, other
        }
    }

    // MARK: the offers

    public struct Offer: Equatable, Identifiable {
        public var activity: GarminActivitySummary
        /* The extra's kind: swim, bike, run, strength, rowing, mobility, yoga. */
        public var kind: String
        public var id: Int { activity.id }
        public init(activity: GarminActivitySummary, kind: String) { self.activity = activity; self.kind = kind }
    }

    /*
     * The watch workouts Today offers, oldest first.
     * `sessions` and `extras` are what the screens show (waiting ones laid in), exactly what Body hands to
     * BodyTap. `putAway` = the workouts with a "taken out" mark (`putAway(in:)`). `used` = the activities a
     * session's log already holds or is about to take.
     */
    public static func offers(activities: [GarminActivitySummary], sessions: [Workout], extras: [ExtraSummary],
                              putAway: Set<Int>, used: Set<Int> = [], today: String) -> [Offer] {
        let yesterday = PlanView.addDays(today, -1)
        // Counted already, on whatever day the extra stands now (he may have corrected its date).
        let counted = Set(extras.compactMap { activityId(ofRef: $0.ref) })
        var seen = Set<Int>()
        let mine = activities.filter { ($0.day == today || $0.day == yesterday) && $0.seconds > 0 && seen.insert($0.id).inserted }
        var out: [Offer] = []
        for day in [yesterday, today] where day <= today {
            let acts = mine.filter { $0.day == day }
                .sorted { ($0.startGMT ?? .distantPast, $0.id) < ($1.startGMT ?? .distantPast, $1.id) }
            // Every workout of the day goes to BodyTap, the walks too: its turn-taking is by all of them, as on Body.
            let asBody = acts.enumerated().map { i, a -> BodyDay.Workout in
                let start = a.startGMT ?? Date(timeIntervalSince1970: Double(i))
                return BodyDay.Workout(id: String(a.id), name: a.name, type: a.typeKey, start: start,
                                       end: start.addingTimeInterval(a.seconds), drain: nil)
            }
            let targets = BodyTap.targets(for: asBody, day: day, sessions: sessions, extras: extras)
            var taken = Set<String>()
            for (a, target) in zip(acts, targets) {
                var outside = target == .facts
                // One planned session takes ONE workout of its own sport, the first of the day. BodyTap hands a second
                // run of that day the same session (on Body a tap must open something), but it is outside the plan:
                // a planned run in the morning and another run in the evening. A Brick or Race keeps all its legs.
                if case .session(let key) = target, let s = sessions.first(where: { $0.key == key }),
                   BodyTap.sport(ofGarmin: a.typeKey) == s.discipline.id, !taken.insert(key).inserted {
                    outside = true
                }
                guard outside else { continue }
                guard let kind = kind(ofGarmin: a.typeKey), a.seconds >= minimumSeconds,
                      !counted.contains(a.id), !putAway.contains(a.id), !used.contains(a.id) else { continue }
                out.append(Offer(activity: a, kind: kind))
            }
        }
        return out
    }

    /* The watch workouts put away for good in this plan: Not this one, or counted and then undone. */
    public static func putAway(in book: PlanBook) -> Set<Int> {
        let prefix = "extra:" + refPrefix
        return Set(book.removed.keys.compactMap { $0.hasPrefix(prefix) ? Int($0.dropFirst(prefix.count)) : nil })
    }

    /* The watch workouts that are extras now, by what the screens show. */
    public static func ids(inExtras extras: [ExtraSummary]) -> Set<Int> {
        Set(extras.compactMap { activityId(ofRef: $0.ref) })
    }

    /* When a counted workout's extra was last written in this plan; nil when it is not an extra here. */
    public static func countedAt(_ activityId: Int, in book: PlanBook) -> Date? {
        let ref = ref(activityId)
        guard book.extras.contains(where: { $0.ref == ref }) else { return nil }
        return book.stamps["extra:" + ref]
    }

    // MARK: what the buttons write

    /*
     * The extra a watch workout becomes: the watch's own numbers, as the hand form's "Use" fills them —
     * the minutes, the distance in km and the average pulse where that kind has those boxes, never a pace.
     * "Counts as training" starts from the kind, as on the form. Nil when the time rounds to nothing.
     */
    public static func entry(for a: GarminActivitySummary, kind: String) -> ExtraEntry? {
        let minutes = (a.seconds / 60).rounded()
        guard minutes > 0, a.seconds.isFinite, !a.day.isEmpty else { return nil }
        var e = ExtraEntry(date: a.day, activity: kind, ref: ref(a.id))
        e.what = a.name.trimmingCharacters(in: .whitespacesAndNewlines)
        e.minutes = minutes
        if Extras.wantsMetrics(kind) {
            if kind != "strength", let m = a.metres, m.isFinite, m > 0 { e.distance = (m / 10).rounded() / 100 }
            if let hr = a.avgHr, hr.isFinite, hr > 0 { e.avgHr = hr.rounded() }
        }
        e.isTraining = Extras.activity(kind).kind == "training"
        e.notes = note
        return e
    }

    /*
     * Count it. True when the plan changed. Nothing is written when it is an extra already (another device
     * was first — the offer simply goes), when it was put away, or when it is not a kind that is offered.
     */
    @discardableResult
    public static func count(_ a: GarminActivitySummary, in book: inout PlanBook, now: Date = Date()) throws -> Bool {
        let ref = ref(a.id)
        guard let kind = kind(ofGarmin: a.typeKey), let entry = entry(for: a, kind: kind),
              !book.extras.contains(where: { $0.ref == ref }), book.removed[markKey(a.id)] == nil else { return false }
        _ = try book.apply(extra: entry, now: now)
        return book.extras.contains { $0.ref == ref }
    }

    /* Undo: the extra is taken out again, and its mark keeps the workout from ever being offered again. */
    @discardableResult
    public static func undo(_ activityId: Int, in book: inout PlanBook, now: Date = Date()) -> Bool {
        let ref = ref(activityId), key = markKey(activityId)
        guard book.extras.contains(where: { $0.ref == ref }) else { return false }
        book.extras.removeAll { $0.ref == ref }
        book.removed[key] = book.mark(key, now: now, over: [book.removed[key]])
        return true
    }

    /* Not this one: only the mark. A workout that is an extra (counted meanwhile on another device) is left alone. */
    @discardableResult
    public static func putAway(_ activityId: Int, in book: inout PlanBook, now: Date = Date()) -> Bool {
        let ref = ref(activityId), key = markKey(activityId)
        guard !book.extras.contains(where: { $0.ref == ref }), book.removed[key] == nil else { return false }
        book.removed[key] = book.mark(key, now: now)
        return true
    }

    // MARK: the words on Today

    /* "a ride", "a strength session": the workout in plain words. */
    public static func noun(_ kind: String) -> String {
        switch kind {
        case "swim": return "a swim"
        case "bike": return "a ride"
        case "run": return "a run"
        case "strength": return "a strength session"
        case "rowing": return "a rowing session"
        case "yoga": return "a yoga session"
        default: return "a mobility session"
        }
    }

    /* "Your watch recorded a ride, 45m. It is not in your plan." — yesterday's says so. */
    public static func offerWords(_ offer: Offer, today: String) -> String {
        let when = offer.activity.day == today ? "" : " yesterday"
        return "Your watch recorded \(noun(offer.kind))\(when), \(WeekPace.duration(offer.activity.seconds)). It is not in your plan."
    }

    /*
     * He did the next day's session a day early: the plan holds a session of that sport, still open, on the day
     * after the workout. The offer then says so, so that he does not find it open (and later gone) by surprise.
     * "Tomorrow\u{2019}s ride is still open in your plan." — for yesterday's workout: "Today\u{2019}s ride …".
     */
    public static func nextDayWords(_ offer: Offer, sessions: [Workout], today: String) -> String? {
        let next = PlanView.addDays(offer.activity.day, 1)
        let sport = offer.kind == "yoga" ? "mobility" : offer.kind
        guard sessions.contains(where: { $0.dayKey == next && $0.discipline.id == sport && !$0.logged && !$0.missed }) else { return nil }
        let thing = String(noun(offer.kind).split(separator: " ", maxSplits: 1).last ?? "session")
        return "\(next == today ? "Today" : "Tomorrow")\u{2019}s \(thing) is still open in your plan."
    }

    /* After Not this one: it is for good, so the card says so once and names the way to count it after all. */
    public static let putAwayWords = "Put away for good. If that was a slip, add it yourself with Extra workout in the week card."

    /* Two or more at once: one line, the list behind it. */
    public static func offerWords(count: Int) -> String {
        "Your watch recorded \(count) workouts that are not in your plan."
    }

    public static let countButton = "Count it as an extra"
    public static let awayButton = "Not this one"
    public static let countedLine = "Counted as an extra workout"

    /* "Counted as an extra workout: Fri bike, 45m · 18.2 km · pulse 124." — in the manner of "Marked from Garmin: …". */
    public static func countedWords(names: [String]) -> String {
        names.count == 1 ? "\(countedLine): \(names[0])." : "Counted as extra workouts: \(names.count) from your watch."
    }

    /* "45m · 18.2 km · pulse 124": the watch's numbers, each figure with its unit. */
    public static func detail(seconds: Double, km: Double?, swim: Bool, hr: Double?) -> String {
        var parts: [String] = []
        if seconds > 0 { parts.append(WeekPace.duration(seconds)) }
        if let km, km.isFinite, km > 0 {
            parts.append(swim ? "\(Int((km * 1000).rounded())) m" : jsNumberString((km * 10).rounded() / 10) + " km")
        }
        if let hr, hr.isFinite, hr > 0 { parts.append("pulse \(Int(hr.rounded()))") }
        return parts.joined(separator: " \u{00B7} ")
    }
}
