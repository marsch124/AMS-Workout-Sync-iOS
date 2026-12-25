import Foundation

/*
 * 2.53 (A2, A3, A4, A5b) — coming back after days away.
 *
 * His picks (24 Dec 2026): "A Welcome back card", "One line with a button",
 * "By itself, with Undo", "Tests offered again".
 *
 * When he comes back after four days or more with nothing recorded, or walks
 * the way back after an illness, the app makes the next days lighter BY
 * ITSELF. Every such change is ONE set:
 *
 *   - written through the plan's own change list (SuggestionApply.take), so it
 *     travels to every device with the plan and one Undo takes it back;
 *   - each change of a set has a name made from the set and the session
 *     ("back253#<set>#<session>"), so two devices that make the same set on the
 *     same morning make the SAME lines, which the plan's merge joins into one;
 *   - a set whose name is already in the change list (taken back or not) is
 *     never made again;
 *   - a session he changed himself is left as it is, and the page says so;
 *   - a session done or marked missed is never touched (RuleBook.apply).
 *
 * Pure: no clock, no files. Every day is "yyyy-mm-dd".
 */

/* He is back after `gapDays` days with nothing recorded. */
public struct Return253: Equatable, Sendable {
    /* The last day something was done before the days away. */
    public var lastBefore: String
    /* The first day something was done again; nil until then. */
    public var firstBack: String?
    /* The days with nothing recorded, and the last of them. */
    public var gapDays: Int
    public var gapTo: String
    public var gapFrom: String { PlanView.addDays(lastBefore, 1) }

    public init(lastBefore: String, firstBack: String?, gapDays: Int, gapTo: String) {
        self.lastBefore = lastBefore; self.firstBack = firstBack; self.gapDays = gapDays; self.gapTo = gapTo
    }

    /* "Today is day 1": the days count from his first session back. */
    public func day(today: String) -> Int { firstBack.map { max(0, RuleBook.daysBetween($0, today)) + 1 } ?? 1 }
    /* "First session in 8 days". */
    public func sessionAfterDays(today: String) -> Int { RuleBook.daysBetween(lastBefore, firstBack ?? today) }
}

/* One set of lighter days, ready to be written into the plan. */
public struct BackSet253: Equatable, Sendable {
    public enum Kind: String, Sendable { case away, illness, tests }
    public var kind: Kind
    /* The set's name: the same on every device for the same break and step. */
    public var key: String
    public var moves: [Move]
    /* "Lighter days after 8 days away" */
    public var title: String
    public var why: String
    public var from: String
    public var to: String
    /* Sessions in these days he changed himself: left as they are. */
    public var kept: [String]
    /*
     * Fix round 2: he took the lighter days of this very return back, so they are never made by themselves
     * again — the set is only OFFERED ("Make the days lighter now" on the Welcome back card) and made by his tap.
     */
    public var offered = false

    public init(kind: Kind, key: String, moves: [Move], title: String, why: String, from: String, to: String, kept: [String]) {
        self.kind = kind; self.key = key; self.moves = moves; self.title = title; self.why = why
        self.from = from; self.to = to; self.kept = kept
    }
}

/* What the plan's change list says about the sets made so far. */
public struct BackFacts253: Equatable, Sendable {
    /* Every set ever made, taken back or not. */
    public var applied: Set<String> = []
    /* Set → its changes that still stand, oldest first. */
    public var live: [String: [String]] = [:]
    /* Sessions whose newest standing change is his own. */
    public var own: Set<String> = []
    /* Sessions a standing set has already made lighter: never cut twice. */
    public var lightened: Set<String> = []
    /* Fix round 2. Set → the day it was made (the newest of its lines, by this device's calendar). */
    public var madeOn: [String: String] = [:]
    /* Sets with a line that was taken back. */
    public var tookBack: Set<String> = []
    /* Set → the last day one of its lines still stands on. */
    public var standsUntil: [String: String] = [:]
    public init() {}

    /*
     * He took this set back: a line of it was taken back, and none still stands on `today` or later.
     * (His Undo leaves the days that have passed as he lived them, so lines on past days may stand.)
     */
    public func takenBack(_ set: String, today: String) -> Bool {
        tookBack.contains(set) && (standsUntil[set] ?? "") < today
    }
}

/* One line of the before → after page. */
public struct BackRow253: Identifiable, Equatable, Sendable {
    public var id: String
    public var set: String
    public var day: String
    public var title: String
    public var before: String
    public var after: String
    public var undone: Bool

    public init(id: String, set: String, day: String, title: String, before: String, after: String, undone: Bool) {
        self.id = id; self.set = set; self.day = day; self.title = title; self.before = before; self.after = after; self.undone = undone
    }
}

/* A test the lighter days turned into rest. */
public struct DroppedTest253: Equatable, Sendable {
    public var key: String
    public var title: String
    public var sport: RBSport
    public var day: String
    public init(key: String, title: String, sport: RBSport, day: String) { self.key = key; self.title = title; self.sport = sport; self.day = day }
}

/* "Your tests were dropped by the break. Do them in the week of 11 Jan?" */
public struct TestsAgain253: Equatable, Sendable {
    public var key: String
    public var monday: String
    /* Each test, and the session of that week whose place it takes. */
    public var places: [Place]
    public struct Place: Equatable, Sendable {
        public var test: String      // the dropped test's session
        public var title: String
        public var instead: String   // the session it replaces
        public var insteadTitle: String
        public var day: String

        public init(test: String, title: String, instead: String, insteadTitle: String, day: String) {
            self.test = test; self.title = title; self.instead = instead; self.insteadTitle = insteadTitle; self.day = day
        }
    }

    public init(key: String, monday: String, places: [Place]) { self.key = key; self.monday = monday; self.places = places }
    public var question: String {
        "Your \(places.count == 1 ? "test was" : "tests were") dropped by the break. Do \(places.count == 1 ? "it" : "them") in the week of \(BackPlan253.shortDay(monday))?"
    }
}

public enum BackPlan253 {

    // MARK: words

    public static let whyPrefix = "Welcome back: "
    /* A session the app itself turned into rest for the lighter days (never "your choice"). */
    public static let restTitle = "Rest (lighter days)"
    public static let yes = "Yes"
    public static let notNow = "Not now"
    public static let undoWord = "Undo"
    public static let pageTitle = "While you were away"
    public static let lighterHeading = "The lighter days"
    public static let passedHeading = "What passed"
    public static let seeButton = "See the lighter days"
    public static let lookButton = "Look at them"
    public static let moveOnButton = "Move on"
    public static let waitingForICloud = "The lighter days follow when iCloud and your watch have caught up."
    /* Fix round: the look at Garmin ended without an answer (no internet, or its key was refused). */
    public static let garminSilent = "Garmin did not answer. The app cannot yet see what you trained while away."
    public static let undoneLine = "You took the lighter days back. Your plan is as it was."
    /* Fix round 2: on the Welcome back card after his Undo, above the button "Make the days lighter now". */
    public static let offeredLine = "The coming days are as planned. One tap makes them lighter."
    public static let lightenNowButton = "Make the days lighter now"
    public static let goneLine = "They are gone, not owed. Nothing to make up."
    public static let nothingToLighten = "No session in the coming days needed a change."

    /* A change the app made (a card he took, the Coach, the lighter days), not his own edit. */
    public static func byTheApp(_ why: String) -> Bool {
        why.hasPrefix("Suggestion:") || why.hasPrefix("Coach:") || why.hasPrefix(whyPrefix)
    }

    static func shortDay(_ day: String) -> String { CoachChange.shortDay(day) }

    /* The Sunday that ends the week of `day`. */
    public static func sunday(of day: String) -> String { PlanView.addDays(day, 6 - RuleBook.weekday(day)) }

    /* "Welcome back. Last session: Wed 16 Dec. Today is day 1." */
    /* 2.55 (his yes, 25 Dec 2026): while a way back after illness runs, its band already counts the days ("day 3 of 7"),
       so this card names no day number of its own. */
    public static func welcome(_ r: Return253, today: String, onWayBack: Bool = false) -> String {
        if onWayBack {
            if r.firstBack == nil { return "Welcome back. Last session: \(ReturnLadder.dayWords(r.lastBefore))." }
            let n = r.sessionAfterDays(today: today)
            if r.firstBack == today { return "Welcome back. First session in \(n) days: done today." }
            return "Welcome back. Your first session in \(n) days was on \(ReturnLadder.dayWords(r.firstBack ?? today))."
        }
        if r.firstBack == nil {
            return "Welcome back. Last session: \(ReturnLadder.dayWords(r.lastBefore)). Today is day 1."
        }
        let n = r.sessionAfterDays(today: today)
        if r.firstBack == today { return "Day 1 done. First session in \(n) days." }
        return "Day \(r.day(today: today)) back. Your first session in \(n) days was on \(ReturnLadder.dayWords(r.firstBack ?? today))."
    }

    /* "From today: 6 sessions · 4h 03m" — the week line after a break or on a way back: it counts forward, never what was not done. */
    public static func weekLine(sessions: Int, seconds: Double) -> String {
        guard sessions > 0 else { return "From today: nothing more planned this week" }
        let m = Int((max(0, seconds) / 60).rounded())
        let time = m >= 60 ? "\(m / 60)h " + String(format: "%02dm", m % 60) : "\(m)m"
        return "From today: \(sessions) \(sessions == 1 ? "session" : "sessions") \u{00B7} \(time)"
    }

    /* "14 sessions passed while you were away. Nothing to do." */
    public static func passedLine(count: Int, away: Bool) -> String? {
        guard count > 0 else { return nil }
        let s = count == 1 ? "1 session" : "\(count) sessions"
        return away ? "\(s) passed while you were away. Nothing to do." : "\(s) passed without a mark. Nothing to do."
    }

    /* "2 sessions you changed yourself stay as they are." */
    public static func keptLine(_ count: Int) -> String? {
        guard count > 0 else { return nil }
        return count == 1 ? "1 session you changed yourself stays as it is." : "\(count) sessions you changed yourself stay as they are."
    }

    /* After Undo, where some lines could not go back. */
    public static func undoLine(undone: Int, kept: Int) -> String {
        if kept == 0 { return undoneLine }
        let k = kept == 1 ? "1 session you changed since stays as it is." : "\(kept) sessions you changed since stay as they are."
        return undone == 0 ? k : "The lighter days are taken back. \(k)"
    }

    /* A step of the way back that waits for his first session on it. */
    public static func waitingLine(_ state: RBLadderState) -> String {
        "This step waits for your first session on it. Nothing is lost by waiting."
    }

    // MARK: is he back?

    /*
     * What "a session" is for coming back and for a step of the way back (fix round, finding 5):
     * a run, ride, swim, strength or brick session done (a race too), or an extra he entered himself
     * as training. A mobility or stretch tick is not one, nor yoga, breathing or meditation, nor a
     * walk or hike the watch saw (the app hands those in as not entered as training). Before, a
     * morning stretch or a 30-minute walk ended the days away and moved a step of the way back on.
     */
    static let sessionSports: Set<RBSport> = [.run, .bike, .swim, .strength, .brick, .race]
    static let quietExtras: Set<String> = ["mobility", "yoga", "breathing", "meditation"]

    /* The days with a session done, in that meaning. */
    public static func doneDays(_ input: RuleBookInput) -> Set<String> {
        var out = Set(input.sessions.filter { $0.status == .done && sessionSports.contains($0.sport) && $0.day <= input.today }.map(\.day))
        for x in input.extras where x.day <= input.today && x.countsAsTraining && !quietExtras.contains(x.activity) { out.insert(x.day) }
        return out
    }

    /* The card shows for this many days from his first session back. */
    public static let showDays = 7

    /*
     * Still away (nothing done for four days or more up to yesterday), or back
     * within the last `showDays` days after such a gap. Nil otherwise, and nil
     * when nothing was ever done (a new plan, a new phone).
     */
    public static func returned(done: Set<String>, today: String) -> Return253? {
        let days = done.filter { $0 <= today }.sorted()
        guard let last = days.last else { return nil }
        if let g = Breaks253.gap(lastDone: last, today: today) {
            return Return253(lastBefore: last, firstBack: nil, gapDays: g.days, gapTo: g.to)
        }
        var i = days.count - 1
        while i > 0 {
            let next = days[i], prev = days[i - 1]
            if RuleBook.daysBetween(next, today) >= showDays { break }
            let n = RuleBook.daysBetween(prev, next) - 1
            if n >= Breaks253.askAfterDays {
                return Return253(lastBefore: prev, firstBack: next, gapDays: n, gapTo: PlanView.addDays(next, -1))
            }
            i -= 1
        }
        return nil
    }

    /* As above, and only when the plan had sessions in those days (no plan then: he was not away from anything). */
    public static func returned(_ input: RuleBookInput) -> Return253? {
        guard let r = returned(done: doneDays(input), today: input.today), !passed(r, input).isEmpty else { return nil }
        return r
    }

    /* The plan's sessions that passed in the days away: gone, not owed. */
    public static func passed(_ r: Return253, _ input: RuleBookInput) -> [RBSession] {
        input.sessions.filter { $0.day >= r.gapFrom && $0.day <= r.gapTo && $0.counts && $0.status != .done }
    }

    // MARK: what the change list says

    public static func changeID(set: String, session: String) -> String { "back253#\(set)#\(session)" }

    public static func setKey(of changeID: String) -> String? {
        let parts = changeID.split(separator: "#", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "back253" else { return nil }
        return String(parts[1])
    }

    public static func facts(_ book: PlanBook) -> BackFacts253 {
        var f = BackFacts253()
        var newest: [String: PlanChange] = [:]
        var dayOf: [String: String]?
        for c in book.changes {
            if let set = setKey(of: c.id) {
                f.applied.insert(set)
                f.madeOn[set] = max(f.madeOn[set] ?? "", PlanView.todayKey(c.at))
                if c.undone {
                    f.tookBack.insert(set)
                } else {
                    f.live[set, default: []].append(c.id)
                    if dayOf == nil { dayOf = Dictionary(book.sessions.map { ($0.key, $0.dayKey) }, uniquingKeysWith: { a, _ in a }) }
                    if let day = dayOf?[c.key] { f.standsUntil[set] = max(f.standsUntil[set] ?? "", day) }
                }
            }
            if !c.undone { newest[c.key] = c }
        }
        for (key, c) in newest {
            if setKey(of: c.id) != nil { f.lightened.insert(key) }
            else if !byTheApp(c.why) { f.own.insert(key) }
        }
        return f
    }

    // MARK: the set that is due

    /*
     * The set to make now, or nil. `seen`: the sets every device already knows
     * of (made, found empty, or stopped by his Undo) — kept in the shared note,
     * so a set is not made twice while the plan itself is still on its way.
     */
    public static func due(_ input: RuleBookInput, facts: BackFacts253, seen: Set<String> = []) -> BackSet253? {
        let state = RuleBook.ladderStep(input)
        let set: BackSet253?
        switch state.step {
        case .paused, .rest, .outLong: return nil
        case .cold: set = illnessSet(state, input, facts)
        case .easyDays, .week1, .week2:
            // Fix round (finding 3): after four days or more with nothing done, the days-away set comes FIRST on
            // every step he trains on (half length, all easy, one session a day at first). The step's own set
            // follows on the next look, for the sessions the first one has not made lighter.
            if let away = awaySet(input, facts), !away.moves.isEmpty, !facts.applied.contains(away.key), !seen.contains(away.key) {
                set = away
            } else {
                set = illnessSet(state, input, facts)
            }
        case .none, .back: set = awaySet(input, facts) ?? testsSet(input, facts)
        }
        guard let set, !facts.applied.contains(set.key), !seen.contains(set.key) else { return nil }
        return set
    }

    /* The name his Undo is kept under for an illness: later steps of it are then not made lighter by themselves. */
    public static func stopKey(_ h: RBHealthTaps) -> String? { h.illSince.map { "stop|" + $0 } }

    /* Open tests from `from` to `to`: dropped (swim, bike or run — no test on a way back or in the first week after). */
    static func testDrops(_ input: RuleBookInput, from: String, to: String) -> [Move] {
        input.sessions.filter { s in
            // Fix round (e): a test that is also a simulation or the race is protected (L6) and one such drop
            // stopped the WHOLE set without a word. It is left out, as the ladder's own sessions leave it out.
            let l = RuleBook.labels(s)
            return s.day >= from && s.day <= to && s.counts && s.status == .open && l.test && !l.sim && !l.race
                && input.week(of: s.day) != input.settings.raceWeek
        }.map { .drop(session: $0.id) }
    }

    static func sessionOf(_ m: Move) -> String? {
        switch m {
        case .drop(let s): return s
        case .shorten(let s, _): return s
        case .makeEasier(let s, _): return s
        default: return nil
        }
    }

    /* Tests always go; a session is named once; his own edits and what a set already made lighter stay. */
    static func finish(kind: BackSet253.Kind, key: String, moves raw: [Move], tests: [Move], title: String, why: String,
                       from: String, to: String, input: RuleBookInput, facts: BackFacts253) -> BackSet253? {
        let testIDs = Set(tests.compactMap(sessionOf))
        var dropped = Set<String>()
        var moves: [Move] = []
        var kept: [String] = []
        for m in tests + raw {
            guard let id = sessionOf(m) else { continue }
            if facts.own.contains(id) { if !kept.contains(id) { kept.append(id) }; continue }
            if case .drop = m {
                if dropped.insert(id).inserted { moves.append(m) }
                continue
            }
            if testIDs.contains(id) || dropped.contains(id) || facts.lightened.contains(id) { continue }
            moves.append(m)
        }
        // A later drop of the same session wins over an earlier shorten or easier.
        moves = moves.filter { m in
            if case .drop = m { return true }
            return !(sessionOf(m).map(dropped.contains) ?? false)
        }
        guard !moves.isEmpty || !kept.isEmpty else { return BackSet253(kind: kind, key: key, moves: [], title: title, why: why, from: from, to: to, kept: []) }
        // The rule book's limits still judge (as for a way-back card).
        if !moves.isEmpty, !RuleBook.limitFailures(moves, trigger: .section5, input: input).isEmpty { return nil }
        return BackSet253(kind: kind, key: key, moves: moves, title: title, why: why, from: from, to: to, kept: kept)
    }

    /* The way back after an illness: what used to be offered as a card at each step is now made. */
    static func illnessSet(_ state: RBLadderState, _ input: RuleBookInput, _ facts: BackFacts253) -> BackSet253? {
        guard let cardKey = RuleBook.ladderCardKey(state, input.health, today: input.today) else { return nil }
        // A card of 2.52 he already answered for this very step: his answer stands.
        if input.log.contains(where: { $0.trigger == .section5 && $0.key == cardKey && $0.answer != nil }) { return nil }
        var at: [String: Int] = RuleBook.lightened(input)
        for id in facts.lightened { at[id] = 0 }
        let today = input.today
        func dayWord(_ n: Int) -> String { n == 1 ? "day" : "days" }
        let d: [String], moves: [Move], title: String
        switch state.step {
        case .easyDays:
            d = RuleBook.days(from: today, count: RuleBook.daysBetween(today, state.to) + 1)
            moves = RuleBook.ladderEasy(input, days: d, percent: 50, dropKeys: true, at: at)
            title = "Next \(d.count) \(dayWord(d.count)): easy, and half the minutes"
        case .cold:
            d = RuleBook.days(from: today, count: 7)
            moves = RuleBook.ladderEasy(input, days: d, percent: 70, dropKeys: true, at: at)
            title = "Next 7 days: easy and shorter, no hard sessions"
        case .week1:
            d = RuleBook.days(from: today, count: min(7, RuleBook.daysBetween(today, state.to) + 1))
            moves = RuleBook.ladderWeek1(input, days: d, at: at)
            title = "Next \(d.count) \(dayWord(d.count)): half the minutes, all easy"
        case .week2:
            d = RuleBook.days(from: today, count: min(7, RuleBook.daysBetween(today, state.to) + 1))
            moves = RuleBook.ladderWeek2(input, days: d, at: at)
            title = "Next \(d.count) \(dayWord(d.count)): three quarters of the minutes, one hard session"
        default:
            return nil
        }
        let free = RuleBook.testFree(input.health, input.settings)?.to ?? ""
        let until = max(d.last ?? today, free)
        return finish(kind: .illness, key: "ill|" + cardKey, moves: moves, tests: testDrops(input, from: today, to: until),
                      title: title, why: RuleBookWords.ladderText(state.step), from: today, to: d.last ?? today, input: input, facts: facts)
    }

    /* Back on the plan after an illness: only the tests of the first week go. */
    static func testsSet(_ input: RuleBookInput, _ facts: BackFacts253) -> BackSet253? {
        guard let free = RuleBook.testFree(input.health, input.settings), !free.to.isEmpty, input.today <= free.to,
              let ill = input.health.illSince else { return nil }
        let tests = testDrops(input, from: input.today, to: free.to)
        guard !tests.isEmpty else { return nil }
        return finish(kind: .tests, key: "tests|\(ill)|\(free.to)", moves: [], tests: tests,
                      title: "No test in your first week back", why: "A test is an all-out effort. It waits until you are back on your plan for a week.",
                      from: input.today, to: free.to, input: input, facts: facts)
    }

    /* How many days the lighter time lasts, and how many of them have one session a day. */
    public static func window(away: Int) -> (days: Int, oneADay: Int) {
        (min(14, max(7, away)), away < 7 ? 2 : min(4, max(2, away / 4)))
    }

    /*
     * Back after four days or more with nothing recorded (no illness tapped).
     * Scaled to the days away:
     *   4–6 days   → 7 days: two days easy at half length, then easy;
     *   7 or more  → as many days as he was away (14 at most): the first half at
     *                half length and all easy (main sessions and bricks rest), the
     *                second half at three quarters with one hard session.
     * The first days hold one session a day; no test anywhere in these days.
     * Fix round: also made on a step of the way back he trains on (`due`), where no day is treated less
     * carefully than its step.
     */
    static func awaySet(_ input: RuleBookInput, _ facts: BackFacts253) -> BackSet253? {
        guard let r = returned(input) else { return nil }
        let today = input.today
        // Only as he comes back: nothing done yet, or the first session today or yesterday.
        if let back = r.firstBack, RuleBook.daysBetween(back, today) > 1 { return nil }
        // A "back after a break" card of 2.52 he already answered for these days: his answer stands.
        if input.log.contains(where: { $0.trigger == .t3 && $0.key == "break|" + r.lastBefore && $0.answer != nil }) { return nil }
        let away = r.gapDays
        let w = window(away: away)
        let all = RuleBook.days(from: today, count: w.days)
        var at: [String: Int] = [:]
        for id in facts.lightened { at[id] = 0 }
        // Each day's treatment, most careful first: half and all easy with main sessions and bricks resting (3),
        // half and easy (2), three quarters with one hard session (1), easy at full length (0).
        let half = away < 7 ? 2 : (w.days + 1) / 2
        // Fix round (finding 3): on a way back after an illness a day is never treated less carefully than the
        // step it lies on. Without an illness there are no steps and the days read exactly as before.
        let steps = RuleBook.wayBack(input.health, input.settings)
        var care: [Int: [String]] = [:]
        var floored = false
        for (i, day) in all.enumerated() {
            let own = away < 7 ? (i < 2 ? 2 : 0) : (i < half ? 3 : 1)
            let floor: Int
            switch steps.first(where: { day >= $0.from && day <= $0.to })?.step {
            case .week1?: floor = 3
            case .easyDays?: floor = 2
            case .week2?: floor = 1
            default: floor = 0
            }
            if floor > own { floored = true }
            care[max(own, floor), default: []].append(day)
        }
        var moves: [Move] = RuleBook.ladderWeek1(input, days: care[3] ?? [], at: at)
            + RuleBook.ladderEasy(input, days: care[2] ?? [], percent: 50, dropKeys: true, at: at)
            + RuleBook.ladderWeek2(input, days: care[1] ?? [], at: at)
            + RuleBook.ladderEasy(input, days: care[0] ?? [], percent: 100, dropKeys: false, at: at)
        let why: String
        if floored {
            why = "Half length and all easy while your way back says so, then lighter to the end of the \(w.days) days. One session a day for the first \(w.oneADay) days. No test."
        } else if away < 7 {
            why = "Two easy days at half length, then easy to the end of the \(w.days) days. One session a day at first. No test."
        } else {
            why = "\(half) days at half length and all easy, then \(w.days - half) days at three quarters. One session a day for the first \(w.oneADay) days. No test."
        }
        // One session a day at first: the shortest stays (strength last), the others rest.
        var gone = Set(moves.compactMap { m -> String? in if case .drop(let s) = m { return s } else { return nil } })
        for day in all.prefix(w.oneADay) {
            let left = RuleBook.ladderSessions(input, days: [day]).filter { !gone.contains($0.id) && !facts.own.contains($0.id) }
            guard left.count > 1 else { continue }
            let keep = left.min { a, b in
                let x = (a.sport == .strength ? 1 : 0, a.plannedMin), y = (b.sport == .strength ? 1 : 0, b.plannedMin)
                return x != y ? x < y : a.row < b.row
            }
            for s in left where s.id != keep?.id { moves.append(.drop(session: s.id)); gone.insert(s.id) }
        }
        let name = awayName(r, facts, today: today)
        var set = finish(kind: .away, key: name.key, moves: moves, tests: testDrops(input, from: today, to: all.last ?? today),
                         title: "Lighter days after \(away) days away", why: why, from: today, to: all.last ?? today, input: input, facts: facts)
        set?.offered = name.offered
        return set
    }

    /*
     * The name of the days-away set for this return — the same on every device.
     *
     * "away|<last session before>" as long as no set was made for these days away. A name that was ever
     * made is never made again, also when he took it back. Fix round 2 (second reviewer, finding 6): that
     * left the day he REALLY came back with nothing and no button. Example (invented): last session
     * 12 Dec, he opens the app on 21 Dec (lighter days made), takes them back on 22 Dec, trains on 25 Dec.
     *   · He took the newest set of these days away back: never by itself again, whenever he trains,
     *     but offered — a fresh name ("…|again1", "…|again2") that only his tap on "Make the days
     *     lighter now" makes. One Undo holds (fix round 3).
     *   · The newest set ran out while he was still away and he never took it back: his first session
     *     back gets its own set, named with that day ("away|12 Dec|back5 Jan"), made by itself.
     *     A first session on one of the set's last two days gets the same name, but only offered.
     *   · The newest set still stands, or it covered his return: that name (it is in the change list,
     *     so nothing is due).
     */
    static func awayName(_ r: Return253, _ facts: BackFacts253, today: String) -> (key: String, offered: Bool) {
        let base = "away|" + r.lastBefore
        let family = facts.applied.filter { $0 == base || $0.hasPrefix(base + "|") }
        // Made the same day: an "again" set (his own tap after an Undo) is newer than the "back" or first
        // set it followed; among "again" sets the higher number (fix round 5, finding 3).
        func rank(_ k: String) -> Int { k.contains("|again") ? 2 : (k.contains("|back") ? 1 : 0) }
        guard let newest = family.max(by: { a, b in
            let x = facts.madeOn[a] ?? "", y = facts.madeOn[b] ?? ""
            if x != y { return x < y }
            if rank(a) != rank(b) { return rank(a) < rank(b) }
            return a.count != b.count ? a.count < b.count : a < b
        }) else {
            // Fix round 5 (finding 2): a session marked late inside the days away (the watch synced later,
            // or logged by hand) gives the gap another last day and so another name. Sets made for the
            // same days away, under the older name, still count: one he took back → only offered; one that
            // still stands → nothing is due.
            let kin = facts.applied.filter { $0.hasPrefix("away|") && (facts.madeOn[$0] ?? "") > r.lastBefore }
            if kin.contains(where: { facts.takenBack($0, today: today) }) { return (base, true) }
            // (Not a set made the day after this gap's last session: that one belongs to the return before
            // it — one session back, then away again — and the new days away get their own.)
            let later = PlanView.addDays(r.lastBefore, 1)
            if let stands = kin.filter({ (facts.madeOn[$0] ?? "") > later && (facts.standsUntil[$0] ?? "") >= today }).sorted().last { return (stands, false) }
            return (base, false)
        }
        // Fix round 3 (third reviewer, findings 1 and 2). ONE rule, three cases:
        //   · he took the newest set back: his Undo holds. Never by itself again for these days away,
        //     whenever he trains; only offered, under a fresh name his tap makes ("…|again1").
        //     (Before: a first session one day after the set was made brought the lighter days back by
        //     themselves, seconds after his Undo.)
        //   · it ran out (no line on today or later), was never taken back, and his first session back
        //     came after its last day: the app was opened while he was still away, and the day he really
        //     returns had nothing. That return gets its own set ("…|back<day>"), made by itself and
        //     scaled to the whole gap.
        //   · otherwise it stands, or it covered his return: that name, so nothing is due.
        if facts.takenBack(newest, today: today) { return (base + "|again\(family.count)", true) }
        // Fix round 4 (fourth reviewer, 2 and 5): the set's last day is its OWN last day — the day it was
        // made plus the length it was scaled to — not the day of its last changed session (a Saturday
        // session would end a set that runs to Sunday; a session he moved would keep it "standing").
        guard !facts.tookBack.contains(newest), let made = facts.madeOn[newest], !made.isEmpty,
              let back = r.firstBack, back > made else { return (newest, false) }
        let lastDay = lastDay(madeOn: made, r)
        // His first session back came after the set's last day: its own set, made by itself.
        if back > lastDay { return (base + "|back" + back, false) }
        // On one of its last two days: the set was scaled to the days away when the app was opened, and
        // from the next day the plan is at full length. Not made by itself (a set did cover his return),
        // but offered, so he is not left with nothing.
        if back >= PlanView.addDays(lastDay, -1) { return (base + "|back" + back, true) }
        return (newest, false)
    }

    /* The last day of a days-away set made on `madeOn`: that day plus the length it was scaled to then. */
    static func lastDay(madeOn: String, _ r: Return253) -> String {
        let until = min(madeOn, r.firstBack ?? madeOn)
        let away = max(RuleBook.daysBetween(r.lastBefore, until) - 1, 0)
        return PlanView.addDays(madeOn, window(away: away).days - 1)
    }

    // MARK: into the plan, and back out

    /*
     * The set written into the plan as ordinary changes (the same path a taken
     * card goes), each named after the set and its session. All or nothing.
     * An empty set writes nothing.
     */
    @discardableResult
    public static func apply(_ set: BackSet253, input: RuleBookInput, to book: inout PlanBook, now: Date = Date()) throws -> [String] {
        guard !set.moves.isEmpty, !facts(book).applied.contains(set.key) else { return [] }
        var copy = book
        let made = Set(try SuggestionApply.take(set.moves, input: input, to: &copy, why: whyPrefix + set.title, rest: restTitle, now: now))
        var ids: [String] = []
        for i in copy.changes.indices where made.contains(copy.changes[i].id) {
            let c = copy.changes[i]
            var named = PlanChange(id: changeID(set: set.key, session: c.key), at: c.at, kind: c.kind, key: c.key, title: c.title,
                                   before: c.before, after: c.after, why: c.why, undo: c.undo, afterDay: c.afterDay, logAt: c.logAt)
            named.undone = c.undone
            copy.changes[i] = named
            ids.append(named.id)
        }
        book = copy
        return ids
    }

    /* The sets whose changes still stand on sessions from `today` on, newest last. */
    public static func standing(_ book: PlanBook, today: String) -> [String] {
        var order: [String] = []
        for c in book.changes where !c.undone {
            guard let set = setKey(of: c.id), !set.hasPrefix(testsAgainSet), let s = book.session(c.key), s.dayKey >= today,
                  !order.contains(set) else { continue }
            order.append(set)
        }
        return order
    }

    /*
     * ONE Undo: every change of these sets that still stands goes back, newest
     * first. A session he changed again since keeps his change (`kept` counts them).
     * Fix round (10a): only changes whose session's day is `today` or later. A day that has passed stays as
     * he lived it — before, a session the app had turned into rest on day 1 came back on day 3 as a past
     * session without a mark, and read Missed.
     */
    public static func undo(_ sets: [String], in book: inout PlanBook, from today: String = "", now: Date = Date()) -> (undone: Int, kept: Int) {
        let ids = book.changes.filter { c in
            guard !c.undone, setKey(of: c.id).map(sets.contains) ?? false else { return false }
            return (book.session(c.key)?.dayKey ?? c.undo?.dayKey ?? "") >= today
        }.map(\.id)
        var copy = book
        var undone = 0, kept = 0
        for id in ids.reversed() {
            if copy.canUndo(id), (try? copy.undo(id, now: now)) != nil { undone += 1 } else { kept += 1 }
        }
        book = copy
        return (undone, kept)
    }

    /* The before → after page: every change of every set on sessions from `from` on, by day. */
    public static func rows(_ book: PlanBook, from: String) -> [BackRow253] {
        var out: [BackRow253] = []
        for c in book.changes {
            guard let set = setKey(of: c.id), !set.hasPrefix(testsAgainSet), let was = c.undo else { continue }
            let now = book.session(c.key)
            let day = now?.dayKey ?? was.dayKey
            guard day >= from else { continue }
            func minutes(_ w: Workout) -> Int { Int(((Plan.plannedSeconds(w, book.mapping) ?? 0) / 60).rounded()) }
            let before = minutes(was) > 0 ? "\(minutes(was)) min" : "as planned"
            let after: String
            if c.undone { after = "as planned again" }
            else if let now, now.discipline.id == "rest" { after = "rest" }
            else if let now {
                var parts: [String] = []
                if minutes(now) > 0 { parts.append("\(minutes(now)) min") }
                if now.planned.intensity != was.planned.intensity, !now.planned.intensity.isEmpty { parts.append("easy") }
                after = parts.isEmpty ? "easy" : parts.joined(separator: ", ")
            } else { after = "rest" }
            out.append(BackRow253(id: c.id, set: set, day: day, title: was.title, before: before, after: after, undone: c.undone))
        }
        return out.sorted { $0.day != $1.day ? $0.day < $1.day : $0.id < $1.id }
    }

    /* The last day a standing set reaches. */
    public static func lighterUntil(_ book: PlanBook, today: String) -> String? {
        rows(book, from: today).filter { !$0.undone }.map(\.day).max()
    }

    // MARK: tests offered again (A5b)

    public static let testsAgainWhy = whyPrefix + "tests again"
    static let testsAgainSet = "testsagain|"

    /*
     * A test the lighter days dropped is offered again once, for the first
     * loading week that starts two weeks or more after the lighter days ended.
     * The question shows in the week before that week. A test takes the place of
     * a session of the same sport in that week — nothing is added on top. Not
     * offered for a sport whose next test already stands in the plan.
     */
    public static func testsAgain(_ input: RuleBookInput, book: PlanBook, seen: Set<String> = []) -> TestsAgain253? {
        var tests: [DroppedTest253] = []
        var end = ""
        for c in book.changes where !c.undone {
            guard let set = setKey(of: c.id), !set.hasPrefix(testsAgainSet), let s = book.session(c.key) else { continue }
            end = max(end, s.dayKey)
            if let was = c.undo, s.discipline.id == "rest", was.title.lowercased().hasPrefix("test") {
                tests.append(DroppedTest253(key: was.key, title: was.title, sport: RBSport(disciplineID: was.discipline.id), day: was.dayKey))
            }
        }
        guard let offer = testsAgain(input, dropped: tests, lighterUntil: end, seen: seen) else { return nil }
        return book.changes.contains(where: { setKey(of: $0.id) == offer.key }) ? nil : offer
    }

    /* The rule itself: `dropped` = the tests the lighter days turned into rest, `lighterUntil` = the last lighter day. */
    public static func testsAgain(_ input: RuleBookInput, dropped tests: [DroppedTest253], lighterUntil: String,
                                  seen: Set<String> = []) -> TestsAgain253? {
        let today = input.today
        var end = lighterUntil
        if let free = RuleBook.testFree(input.health, input.settings)?.to { end = max(end, free) }
        guard !tests.isEmpty, !end.isEmpty, RuleBook.daysBetween(end, today) < 60 else { return nil }
        let key = testsAgainSet + (tests.map(\.day).min() ?? "")
        if seen.contains(key) { return nil }
        // The first Monday two weeks or more after the lighter days, in a loading week that is not race week.
        var monday = PlanView.addDays(end, 15)
        while RuleBook.weekday(monday) != 0 { monday = PlanView.addDays(monday, 1) }
        var tries = 0
        while tries < 6 {
            let n = input.week(of: monday)
            if input.tag(n) == .load, !input.isTaper(n), n != input.settings.raceWeek { break }
            monday = PlanView.addDays(monday, 7); tries += 1
        }
        guard tries < 6, today >= PlanView.addDays(monday, -7), today < monday else { return nil }
        let week = RuleBook.days(from: monday, count: 7)
        var used = Set<String>()
        var places: [TestsAgain253.Place] = []
        for t in tests.sorted(by: { $0.day < $1.day }) {
            // The plan tests this sport again anyway: leave it.
            if input.sessions.contains(where: { $0.day >= today && $0.sport == t.sport && $0.counts && RuleBook.labels($0).test }) { continue }
            let open = input.sessions.filter { week.contains($0.day) && $0.sport == t.sport && RuleBook.touchable($0, input) && !used.contains($0.id) }
            let wd = RuleBook.weekday(t.day)
            guard let place = open.first(where: { RuleBook.weekday($0.day) == wd }) ?? open.first else { continue }
            used.insert(place.id)
            places.append(.init(test: t.key, title: t.title, instead: place.id, insteadTitle: place.title, day: place.day))
        }
        return places.isEmpty ? nil : TestsAgain253(key: key, monday: monday, places: places)
    }

    /* "Yes": each test takes its place. One set, named like the others, so it is made once and one Undo takes it back. */
    @discardableResult
    public static func putTestsBack(_ offer: TestsAgain253, in book: inout PlanBook, now: Date = Date()) throws -> [String] {
        var copy = book
        var ids: [String] = []
        for p in offer.places {
            guard let was = copy.changes.last(where: { $0.key == p.test && setKey(of: $0.id) != nil })?.undo,
                  let base = copy.draft(of: p.instead) else { continue }
            let draft = SessionDraft(dayKey: base.dayKey, sport: was.discipline.id, title: was.title,
                                     minutes: Plan.plannedSeconds(was, copy.mapping).map { ($0 / 60 * 100).rounded() / 100 },
                                     intensity: was.planned.intensity, purpose: was.planned.description, isKey: was.isKey)
            guard let c = try copy.change(p.instead, to: draft, why: testsAgainWhy, now: now),
                  let i = copy.changes.firstIndex(where: { $0.id == c.id }) else { continue }
            copy.changes[i] = PlanChange(id: changeID(set: offer.key, session: c.key), at: c.at, kind: c.kind, key: c.key, title: c.title,
                                         before: c.before, after: c.after, why: c.why, undo: c.undo, afterDay: c.afterDay, logAt: c.logAt)
            ids.append(copy.changes[i].id)
        }
        book = copy
        return ids
    }
}
