import Foundation

/*
 * 2.53 "Mark it done by itself". He records every session on his watch and
 * believed the app filled its plan from Garmin — until now only strength was
 * ticked. This is the rule that says which Garmin activity marks which planned
 * session: run, ride, swim, a brick (strength as before, NeighbourRules).
 *
 * Pure: the sessions still open, the activities Garmin listed, the activities
 * already used, and today go in; the marks come out. The app writes each mark
 * as an ordinary log with the source "garmin:<activity id>" — that source is
 * the record: "Marked from Garmin · Undo" and "Since yesterday" read it, and
 * no device uses the same activity twice.
 *
 * The rules:
 *   - the same day, never a day after today;
 *   - the same sport: treadmill, trail, track, indoor and virtual running are a run;
 *     road, indoor, virtual, gravel and mountain cycling are a ride; pool and open
 *     water are a swim;
 *   - a plausible length: at least a third of the planned time and never under
 *     10 minutes (a 5-minute test start does not mark a long run). There is no
 *     upper limit: a ride that ran long is still that day's ride;
 *   - one activity marks one session and one session takes one activity: with two
 *     sessions of a sport on a day, each takes the activity closest to its planned
 *     time, the closest pair first;
 *   - a brick takes one multisport activity, or else one ride and one run of the
 *     day (the run not started before the ride), their times added;
 *   - an activity on a day with no such session marks nothing: it stays for
 *     "Extra workout";
 *   - only a session that is OPEN is marked (`open`): never one he logged himself,
 *     never one marked missed, never one he took back with "Not done after all",
 *     never one that ever had a log, never one whose day is still to come.
 */
public enum GarminMark {

    public static let minimumSeconds: Double = 600
    public static let plannedShare: Double = 1.0 / 3.0
    /* How far back it looks when he returns after a break: five weeks. */
    public static let daysBack = 35

    public struct Session: Equatable {
        public var key: String
        public var day: String
        /* The app's discipline word: run, bike, swim, strength, brick. */
        public var sport: String
        public var plannedSeconds: Double?
        /* The session's place in the plan, to tell two of a day apart the same way on every device. */
        public var row: Int
        public init(key: String, day: String, sport: String, plannedSeconds: Double? = nil, row: Int = 0) {
            self.key = key; self.day = day; self.sport = sport; self.plannedSeconds = plannedSeconds; self.row = row
        }
    }

    public struct Mark: Equatable {
        public var key: String
        /* One activity; two for a brick made of a ride and a run. */
        public var activities: [GarminActivitySummary]

        public init(key: String, activities: [GarminActivitySummary]) { self.key = key; self.activities = activities }

        public var seconds: Double { activities.reduce(0) { $0 + $1.seconds } }
        public var metres: Double? {
            let all = activities.compactMap(\.metres)
            return all.isEmpty ? nil : all.reduce(0, +)
        }
        /* The average pulse; over two parts, weighted by their time. */
        public var avgHr: Double? {
            let parts = activities.filter { ($0.avgHr ?? 0) > 0 && $0.seconds > 0 }
            let time = parts.reduce(0) { $0 + $1.seconds }
            guard time > 0 else { return nil }
            return parts.reduce(0) { $0 + ($1.avgHr ?? 0) * $1.seconds } / time
        }
        /* What the log keeps: "garmin:812" or, for a brick of two, "garmin:812+813". */
        public var source: String { "garmin:" + activities.map { String($0.id) }.joined(separator: "+") }
    }

    public static let sports: Set<String> = ["run", "bike", "swim", "strength", "brick"]

    // MARK: which sessions are open

    /*
     * A session an activity may mark. `everLogged` = the plan holds a log mark for it (also one he cleared);
     * `waiting` = a log of it is still on its way on this device.
     */
    public static func open(_ w: Workout, everLogged: Bool, waiting: Bool, today: String, oldest: String) -> Bool {
        sports.contains(w.discipline.id) && NeighbourRules.openForATick(w) && !everLogged && !waiting
            && w.dayKey <= today && w.dayKey >= oldest
    }

    /* The first day worth asking Garmin about: the oldest open session's day, never before `daysBack` days ago. Nil: nothing to ask. */
    public static func firstDay(open days: [String], today: String) -> String? {
        let oldest = PlanView.addDays(today, -(daysBack - 1))
        return days.filter { $0 >= oldest && $0 <= today }.min()
    }

    // MARK: the length

    public static func plausible(seconds: Double, planned: Double?) -> Bool {
        guard seconds >= minimumSeconds else { return false }
        guard let planned, planned > 0 else { return true }
        return seconds >= planned * plannedShare
    }

    static func isMultisport(_ typeKey: String) -> Bool {
        let t = typeKey.lowercased()
        return t.contains("multi") || t.contains("brick") || t.contains("duathlon") || t.contains("triathlon")
    }

    // MARK: the marks

    public static func marks(open sessions: [Session], activities: [GarminActivitySummary], used: Set<Int> = [],
                             today: String) -> [Mark] {
        var out: [Mark] = []
        var taken = used
        let mine = sessions.filter { $0.day <= today }
        for day in Set(mine.map(\.day)).sorted() {
            let todo = mine.filter { $0.day == day }.sorted { ($0.row, $0.key) < ($1.row, $1.key) }
            func free() -> [GarminActivitySummary] {
                activities.filter { $0.day == day && !taken.contains($0.id) && $0.seconds > 0 }
                    .sorted { ($0.startGMT ?? .distantPast, $0.id) < ($1.startGMT ?? .distantPast, $1.id) }
            }
            func distance(_ seconds: Double, _ s: Session) -> Double { abs(seconds - (s.plannedSeconds ?? seconds)) }

            // Bricks first: they need a ride AND a run, which a plain session of the day could otherwise take.
            for s in todo where s.sport == "brick" {
                let acts = free()
                if let whole = acts.filter({ isMultisport($0.typeKey) && plausible(seconds: $0.seconds, planned: s.plannedSeconds) })
                    .min(by: { distance($0.seconds, s) < distance($1.seconds, s) }) {
                    out.append(Mark(key: s.key, activities: [whole]))
                    taken.insert(whole.id)
                    continue
                }
                var best: (ride: GarminActivitySummary, run: GarminActivitySummary)?
                for ride in acts where GarminActivity.family(ofGarmin: ride.typeKey) == "bike" && ride.seconds >= 300 {
                    for run in acts where GarminActivity.family(ofGarmin: run.typeKey) == "run" && run.seconds >= 300 {
                        if let a = ride.startGMT, let b = run.startGMT, b < a { continue }
                        let sum = ride.seconds + run.seconds
                        guard plausible(seconds: sum, planned: s.plannedSeconds) else { continue }
                        if let b = best, distance(b.ride.seconds + b.run.seconds, s) <= distance(sum, s) { continue }
                        best = (ride, run)
                    }
                }
                if let best {
                    out.append(Mark(key: s.key, activities: [best.ride, best.run]))
                    taken.insert(best.ride.id); taken.insert(best.run.id)
                }
            }

            // Run, ride, swim: every pair that fits, the closest in length first.
            for sport in ["swim", "bike", "run"] {
                let acts = free().filter { GarminActivity.family(ofGarmin: $0.typeKey) == sport }
                var pairs: [(s: Session, a: GarminActivitySummary, d: Double, si: Int, ai: Int)] = []
                for (si, s) in todo.enumerated() where s.sport == sport {
                    for (ai, a) in acts.enumerated() where plausible(seconds: a.seconds, planned: s.plannedSeconds) {
                        pairs.append((s, a, distance(a.seconds, s), si, ai))
                    }
                }
                pairs.sort { ($0.d, $0.si, $0.ai) < ($1.d, $1.si, $1.ai) }
                var done = Set<String>()
                for p in pairs where !done.contains(p.s.key) && !taken.contains(p.a.id) {
                    out.append(Mark(key: p.s.key, activities: [p.a]))
                    done.insert(p.s.key)
                    taken.insert(p.a.id)
                }
            }
        }

        // Strength exactly as since 2.17: per day the first session takes the first activity of 10 minutes or more.
        let strength = mine.filter { $0.sport == "strength" }.sorted { ($0.day, $0.row, $0.key) < ($1.day, $1.row, $1.key) }
        for t in NeighbourRules.garminStrengthTicks(todo: strength.map { (key: $0.key, day: $0.day) }, activities: activities,
                                                    used: taken, today: today) {
            out.append(Mark(key: t.key, activities: [t.activity]))
            taken.insert(t.activity.id)
        }
        return out
    }

    // MARK: a session the lighter days turned into rest, done all the same (fix round, finding 10b)

    /*
     * The lighter days after a break (BackPlan253) turn sessions into rest; with "one session a day at
     * first" only the shortest of a day stays, which need not be the one he does. He rides that day all
     * the same: before, nothing was marked and nothing said so.
     *
     * These are the sessions the watch may bring back: turned into rest by a set of lighter days that
     * still stands, still that rest ("Rest (lighter days)", nothing changed or logged on it since), their
     * day come, and a run, ride, swim, strength or brick before. A test is never brought back (an easy run
     * must not read as a test result), and a session is brought back once only. Each is handed to
     * `marks` as the session it WAS — after the open sessions have taken their activities.
     */
    public static func rested(in book: PlanBook, today: String, oldest: String) -> [Session] {
        var out: [Session] = []
        for c in book.changes where !c.undone {
            guard let set = BackPlan253.setKey(of: c.id), !set.hasPrefix(BackPlan253.testsAgainSet),
                  let was = c.undo, sports.contains(was.discipline.id), !was.title.lowercased().hasPrefix("test"),
                  let now = book.session(c.key), now.discipline.id == "rest", now.title == BackPlan253.restTitle,
                  now.dayKey <= today, now.dayKey >= oldest, !now.logged, !now.missed,
                  book.stamps["log:" + c.key] == nil, book.canUndo(c.id),
                  !book.changes.contains(where: { $0.id == backID(c.key) }), !out.contains(where: { $0.key == c.key }) else { continue }
            out.append(Session(key: c.key, day: now.dayKey, sport: was.discipline.id,
                               plannedSeconds: Plan.plannedSeconds(was, book.mapping), row: now.row))
        }
        return out
    }

    /* The why-line of a session brought back, in "Changes to the plan". */
    public static let backWhy = BackPlan253.whyPrefix + "you did this session, so it is back in your plan"

    /* The name of that change: made from the session, so two devices that bring it back write the same line. */
    static let backPrefix = "back253done#"
    public static func backID(_ session: String) -> String { backPrefix + session }

    /*
     * A mark for one of `rested`: the session is back as it was, at the WATCH's length (the lighter plan
     * had it at nothing, so the plan now says what he did — never "less than planned"). One change, in
     * the plan's own change list. The app then marks it like any other ("Marked from Garmin … Undo").
     * Nil: nothing was changed.
     */
    @discardableResult
    public static func bringBack(_ mark: Mark, in book: inout PlanBook, now: Date = Date()) throws -> String? {
        let minutes = (mark.seconds / 60).rounded()
        guard minutes > 0, !book.changes.contains(where: { $0.id == backID(mark.key) }),
              let rest = book.changes.last(where: { $0.key == mark.key && !$0.undone }), BackPlan253.setKey(of: rest.id) != nil,
              let was = rest.undo, let base = book.draft(of: mark.key), base.sport == "rest" else { return nil }
        var copy = book
        let draft = SessionDraft(dayKey: base.dayKey, sport: was.discipline.id, title: was.title, minutes: minutes,
                                 intensity: was.planned.intensity, purpose: was.planned.description, isKey: was.isKey)
        guard let c = try copy.change(mark.key, to: draft, why: backWhy, now: now),
              let i = copy.changes.firstIndex(where: { $0.id == c.id }) else { return nil }
        copy.changes[i] = PlanChange(id: backID(mark.key), at: c.at, kind: c.kind, key: c.key, title: c.title, before: c.before,
                                     after: c.after, why: c.why, undo: c.undo, afterDay: c.afterDay, logAt: c.logAt)
        book = copy
        return backID(mark.key)
    }

    /*
     * Fix round 2 (second reviewer, finding 5): he says a brought-back session was not done after all. It
     * turns back into the rest it was ("Rest (lighter days)") — in the plan itself, so every door does the
     * same (Today's Undo, More › Not done after all, the Undo of a one-tap Done) and one save holds both
     * the log taken out and the session at rest again.
     *
     *   · The bring-back still stands and is the newest change of the session: it is taken back the usual way.
     *   · The bring-back is already taken back but the session still stands open as it was brought back —
     *     two devices each brought it back before they met, he said "not done" on one, and the other's
     *     later copy of the session won the join: it is laid at rest again here, with a new mark, so the
     *     same plan comes out whichever device he tapped on.
     * A session that is done or marked missed, one he changed himself since, and one that was never
     * brought back are left exactly as they are. True when the plan changed.
     */
    @discardableResult
    public static func restAgain(_ key: String, in book: inout PlanBook, now: Date = Date()) -> Bool {
        guard let c = book.changes.first(where: { $0.id == backID(key) }), let i = book.sessions.firstIndex(where: { $0.key == key }) else { return false }
        let w = book.sessions[i]
        guard !Plan.isLogged(w.results), !w.missed, w.discipline.id != "rest" else { return false }
        if !c.undone {
            guard book.canUndo(c.id) else { return false }
            var copy = book
            guard (try? copy.undo(c.id, now: now)) != nil else { return false }
            book = copy
            return true
        }
        // Taken back already, and the session stands open all the same. Only while the lighter days' own change
        // is still the newest one standing on it (nothing of his since), and it reads as the session brought back.
        guard var rest = c.undo, rest.discipline.id == "rest",
              let newest = book.changes.last(where: { $0.key == key && !$0.undone }), BackPlan253.setKey(of: newest.id) != nil,
              let was = newest.undo, was.discipline.id == w.discipline.id, was.title == w.title else { return false }
        rest.results = w.results
        rest.loggedInSheet = false
        rest.logged = false
        rest.missed = false
        rest.pending = nil
        rest.pendingMove = nil
        if w.dayKey != rest.dayKey { rest = rest.on(w.date, w.dayKey) }
        book.sessions[i] = rest
        book.sessions = PlanBook.inOrder(book.sessions)
        book.stamps[key] = book.mark(key, now: now)
        return true
    }

    /* The sessions `restAgain` would lay at rest now without his tap: only the two-device case above. */
    public static func standingOpenAfterTakenBack(in book: PlanBook) -> [String] {
        book.changes.filter { $0.id.hasPrefix(backPrefix) && $0.undone }.map(\.key).filter { key in
            var copy = book
            return restAgain(key, in: &copy)
        }
    }

    // MARK: what a mark writes

    /* The log a mark makes: the watch's time, distance and average pulse, and where it came from. Nil when the time rounds to nothing. */
    public static func entry(for mark: Mark, sport: String) -> LogEntry? {
        let minutes = Int((mark.seconds / 60).rounded())
        guard minutes > 0 else { return nil }
        var e = LogEntry()
        e.actualDuration = String(minutes)
        if sport != "strength", let m = mark.metres, m > 0 {
            if sport == "swim" {
                e.actualDistance = String(Int(m.rounded())); e.distanceUnit = "m"
            } else {
                e.actualDistance = jsNumberString((m / 10).rounded() / 100); e.distanceUnit = "km"
            }
        }
        if let hr = mark.avgHr, hr > 0 { e.avgHr = String(Int(hr.rounded())) }
        e.tickedFrom = mark.source
        return e
    }

    /* The activity ids in a log's source: "garmin:812+813" gives 812 and 813. */
    public static func ids(inSource source: String?) -> [Int] {
        guard let source, source.hasPrefix("garmin:") else { return [] }
        return source.dropFirst("garmin:".count).split(separator: "+").compactMap { Int($0) }
    }

    // MARK: the line on Today

    public static let line = "Marked from Garmin"

    /* "Marked from Garmin: Thu run, 31m." — and for several at once "Marked from Garmin: 9 sessions." */
    public static func words(names: [String]) -> String {
        names.count == 1 ? "\(line): \(names[0])." : "\(line): \(names.count) sessions."
    }
}
