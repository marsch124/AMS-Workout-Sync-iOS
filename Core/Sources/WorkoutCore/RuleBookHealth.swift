import Foundation

/*
 * Stop signs and the illness return ladder (spec section 5): his own taps,
 * fixed words, and a small state machine that says which step today is on.
 * Nothing here reads a watch number — no pulse, no sleep, nothing can lift a
 * pause but his own "A doctor has seen me".
 */

public enum RBLadder: String, Codable, Equatable, Sendable {
    case none
    /* Stop sign: everything "Paused" until "A doctor has seen me". */ case paused
    /* Step 0: rest until 48 h after "Symptom-free since …". */ case rest
    /* Step 0b: two easy days after fever or chest symptoms. */ case easyDays
    /* A cold above the neck, while it lasts. */ case cold
    case week1, week2
    /* Week 3: the plan as written. */ case back
    /* Until 2.48: out three weeks or more. Never a step since 2.49 (kept so an old value still reads). */ case outLong
}

public struct RBLadderState: Equatable, Sendable {
    public let step: RBLadder
    /* First and last day of this step ("" when open-ended). */
    public let from: String
    public let to: String
    /* The fixed sentence the plan shows for this step. */
    public var text: String { RuleBookWords.ladderText(step) }

    public init(step: RBLadder, from: String, to: String) { self.step = step; self.from = from; self.to = to }
}

/* 2.49 "Not well after all": the plain answers to "What is it?". */
public enum RBNotWell: String, Codable, Equatable, Sendable {
    case illnessBack, tooEarly, notRightYet
}

public enum RuleBookWords {}

extension RuleBookWords {
    public static let stopSignTitle = "Stop training now."
    public static let stopSignSigns = "Chest pain or pressure · unusual breathlessness · dizziness or fainting · a racing or uneven heartbeat."
    public static let stopSignDoctor = "These need a doctor to look at them before you train again. If it is strong or does not pass, call 112."
    public static let stopSignPause = "The app pauses all training suggestions until you tap \"A doctor has seen me\"."
    public static let stopSignFooter = "Training app, not medical advice."
    public static let stopSignText = [stopSignTitle, stopSignSigns, stopSignDoctor, stopSignPause, stopSignFooter]
    public static let doctorSeenButton = "A doctor has seen me"
    public static let pausedLabel = "Paused"

    public static let illQuestion = "Fever, or chest / body aches?"
    public static let illYes = "Yes"
    public static let illNo = "No, a cold above the neck"
    public static let stillNotRightButton = "Still not right"
    public static let restLabel = "Resting after illness — no training"
    public static let rowInstead = "The same, but row instead of each run"

    /* The one grey line on Today while a pause or the illness steps are on; nil otherwise. */
    public static func ladderStatus(_ state: RBLadderState, today: String) -> String? {
        let n = state.from.isEmpty ? 1 : max(1, RuleBook.daysBetween(state.from, today) + 1)
        switch state.step {
        case .paused: return "Suggestions are paused \u{2014} Stop sign"
        case .rest: return "Resting after illness: day \(n) \u{2014} until you have felt well for 2 full days"
        case .easyDays: return "Back after illness: day \(n) \u{2014} easy only"
        case .cold: return "Cold: day \(n) \u{2014} easy only, shorter"
        case .week1: return "Back after illness: day \(n) \u{2014} about half, all easy"
        case .week2: return "Back after illness: day \(n) \u{2014} about three quarters"
        case .none, .back, .outLong: return nil
        }
    }

    public static func ladderText(_ step: RBLadder) -> String {
        switch step {
        case .none: return ""
        case .paused: return stopSignPause
        case .rest: return "Rest until you have felt completely well for 2 full days. Please keep to this strictly."
        case .easyDays: return "Two extra easy days, as your plan\u{2019}s rules say after fever or chest or body aches."
        case .cold: return "Cold above the neck: easy only, shorter, until it has gone."
        case .week1: return "Half and all easy: about half the planned minutes, everything easy, no hard sessions."
        case .week2: return "Three quarters: about three quarters of the planned minutes, one hard session mid-week."
        case .back: return "Back on your plan."
        case .outLong: return "The whole plan shifts instead, as your plan\u{2019}s rules say after a long break."
        }
    }
}

extension RuleBook {

    /*
     * 2.49 — how long the way back is. ONE rule, by the days he was away
     * (from the first ill day to the day training starts again):
     *   under 7 days  → no weeks (the fever rest and the two easy days only);
     *   7 days or more → "Week 1 back" (half, all easy) and "Week 2 back"
     *                    (three quarters) each last HALF the days away,
     *                    never less than 7 days, never more than 21.
     * So 7–14 days away gives the 7 + 7 days it always gave; 20 days away
     * gives 10 + 10; 28 days gives 14 + 14; six weeks or more gives 21 + 21.
     * Then 7 days "Back on your plan", and the way back is over.
     */
    public static func wayBackStepDays(away: Int) -> Int {
        away < 7 ? 0 : min(21, max(7, (away + 1) / 2))
    }

    /* From this many days away the app says plainly that the plan's later weeks may be too much. */
    public static let longAwayDays = 21

    /* The first ill day the days away count from: this illness, or the earlier one it came on top of. */
    public static func wayBackStart(_ h: RBHealthTaps) -> String? {
        guard let ill = h.illSince else { return nil }
        return min(h.wayBackFrom ?? ill, ill)
    }

    /* Days from the first ill day to the day training starts again; nil until he has said he feels well. */
    public static func daysAway(_ h: RBHealthTaps, _ s: RuleBookSettings) -> Int? {
        guard let start = wayBackStart(h), let kind = h.illness, let free = h.symptomFreeSince else { return nil }
        let resume = kind == .belowNeck
            ? PlanView.addDays(free, max(1, s.feverRestHours / 24) + s.feverEasyDays + 1) : PlanView.addDays(free, 1)
        return daysBetween(start, resume)
    }

    /*
     * Every step of this illness in order, each with its first and last day;
     * empty until he has said since when he feels well. Days, not hours:
     * "48 h after symptom-free since" is read as the two whole days after that day.
     *
     * A "Just not right yet" tap only ever makes it more careful:
     *   on the two easy days → today and two more days stay easy;
     *   in week 1            → week 1 is 3 days longer;
     *   in week 2            → 3 days of week 1 again from the tap, then week 2 goes on;
     *   back on the plan     → 3 days of week 2 again from the tap, then 7 days back on the plan.
     * Everything after moves back by the days added.
     */
    public static func wayBack(_ h: RBHealthTaps, _ s: RuleBookSettings) -> [RBLadderState] {
        guard let ill = h.illSince, let kind = h.illness, let free = h.symptomFreeSince, let away = daysAway(h, s) else { return [] }
        var segs: [RBLadderState] = []
        var resume = PlanView.addDays(free, 1)
        if kind == .belowNeck {
            let restEnd = PlanView.addDays(free, max(1, s.feverRestHours / 24))
            segs.append(RBLadderState(step: .rest, from: ill, to: restEnd))
            let easyEnd = PlanView.addDays(restEnd, s.feverEasyDays)
            segs.append(RBLadderState(step: .easyDays, from: PlanView.addDays(restEnd, 1), to: easyEnd))
            resume = PlanView.addDays(easyEnd, 1)
        } else if free > ill {
            segs.append(RBLadderState(step: .cold, from: ill, to: PlanView.addDays(free, -1)))
        }
        let each = wayBackStepDays(away: away)
        if each > 0 {
            let w1End = PlanView.addDays(resume, each - 1)
            let w2End = PlanView.addDays(w1End, each)
            segs.append(RBLadderState(step: .week1, from: resume, to: w1End))
            segs.append(RBLadderState(step: .week2, from: PlanView.addDays(w1End, 1), to: w2End))
            segs.append(RBLadderState(step: .back, from: PlanView.addDays(w2End, 1), to: PlanView.addDays(w2End, 7)))
        }
        func shift(_ from: Int, by n: Int) {
            guard n > 0 else { return }
            for i in from..<segs.count {
                segs[i] = RBLadderState(step: segs[i].step, from: PlanView.addDays(segs[i].from, n), to: PlanView.addDays(segs[i].to, n))
            }
        }
        let more = s.stillNotRightDays
        for tap in Set(h.stillNotRight).sorted() {
            guard tap >= free, let i = segs.firstIndex(where: { tap <= $0.to }) else { continue }
            let seg = segs[i]
            switch seg.step {
            case .easyDays:
                let to = max(seg.to, PlanView.addDays(tap, s.feverEasyDays))
                segs[i] = RBLadderState(step: .easyDays, from: seg.from, to: to)
                shift(i + 1, by: daysBetween(seg.to, to))
            case .week1:
                segs[i] = RBLadderState(step: .week1, from: seg.from, to: PlanView.addDays(seg.to, more))
                shift(i + 1, by: more)
            case .week2, .back:
                let down: RBLadder = seg.step == .week2 ? .week1 : .week2
                let downEnd = PlanView.addDays(tap, more - 1)
                // Week 2 goes on with the days it had left; "back on your plan" starts its 7 days anew.
                let restEnd = seg.step == .week2 ? PlanView.addDays(seg.to, more) : PlanView.addDays(downEnd, 7)
                var put = [RBLadderState(step: down, from: tap, to: downEnd),
                           RBLadderState(step: seg.step, from: PlanView.addDays(downEnd, 1), to: restEnd)]
                if tap > seg.from { put.insert(RBLadderState(step: seg.step, from: seg.from, to: PlanView.addDays(tap, -1)), at: 0) }
                segs.replaceSubrange(i...i, with: put)
                shift(i + put.count, by: more)
            default:
                continue
            }
        }
        return held(segs, h)
    }

    /* The steps he trains on: each moves on only after a session done on it, or his own "Move on". */
    static let trainingSteps: Set<RBLadder> = [.easyDays, .week1, .week2]

    /*
     * 2.53 (fault: the way back walked on by the calendar alone). A training step whose days have
     * passed with NO session done on it has not been done: it waits. It then lasts its own number of
     * days from the first session he does on it, and everything after moves back with it. His own
     * "Move on" tap ends the wait on that day. A step with a session done inside its days ends on its
     * day as before. Without the days he trained (`h.done`, handed in by the app) nothing is held.
     */
    static func held(_ steps: [RBLadderState], _ h: RBHealthTaps) -> [RBLadderState] {
        guard let done = h.done else { return steps }
        var segs = steps
        for i in segs.indices {
            let seg = segs[i]
            guard trainingSteps.contains(seg.step), seg.to < done.asOf,
                  !done.days.contains(where: { $0 >= seg.from && $0 <= seg.to }) else { continue }
            let length = daysBetween(seg.from, seg.to) + 1
            let first = done.days.filter { $0 > seg.to && $0 <= done.asOf }.min()
            let tap = h.movedOn.filter { $0 > seg.to && $0 <= done.asOf && (first == nil || $0 <= first!) }.min()
            let to: String
            if let tap { to = PlanView.addDays(tap, -1) }
            else if let first { to = PlanView.addDays(first, length - 1) }
            else { to = PlanView.addDays(done.asOf, length - 1) }
            let more = daysBetween(seg.to, to)
            guard more > 0 else { continue }
            segs[i] = RBLadderState(step: seg.step, from: seg.from, to: to)
            for j in (i + 1)..<segs.count {
                segs[j] = RBLadderState(step: segs[j].step, from: PlanView.addDays(segs[j].from, more), to: PlanView.addDays(segs[j].to, more))
            }
        }
        return segs
    }

    /*
     * 2.53: the step that waits for him on `today` — its days have passed, nothing was done on it, and
     * he has not tapped "Move on". Nil when no step waits (or the days he trained are not known).
     */
    public static func waitingStep(_ h: RBHealthTaps, _ s: RuleBookSettings, today: String) -> RBLadderState? {
        guard h.done != nil, h.illSince != nil, h.symptomFreeSince != nil else { return nil }
        var plain = h; plain.done = nil
        let byCalendar = wayBack(plain, s), now = wayBack(h, s)
        guard let on = now.first(where: { today >= $0.from && today <= $0.to }), trainingSteps.contains(on.step),
              let was = byCalendar.first(where: { $0.step == on.step && $0.from == on.from }), was.to < today,
              !(h.done?.days.contains(where: { $0 >= on.from && $0 <= today }) ?? false) else { return nil }
        return on
    }

    /* 2.53: his own "Move on" on a step that waits: the next step starts today. Nothing changes when no step waits. */
    public static func moveOn(_ h: RBHealthTaps, today: String, settings: RuleBookSettings) -> RBHealthTaps {
        guard waitingStep(h, settings, today: today) != nil, !h.movedOn.contains(today) else { return h }
        var next = h
        next.movedOn.append(today)
        return next
    }

    /*
     * 2.53 (fault: a 30-minute all-out run test stood on the first day "Back on your plan"). No test —
     * swim, bike or run — inside a way back or the 7 days after its last lighter step. The first and
     * last day of that time; nil without a way back. While he is still ill its end is not known: "".
     */
    public static let testFreeDaysAfter = 7
    public static func testFree(_ h: RBHealthTaps, _ s: RuleBookSettings) -> (from: String, to: String)? {
        guard let ill = h.illSince else { return nil }
        guard h.symptomFreeSince != nil else { return (ill, "") }
        let steps = wayBack(h, s)
        guard let last = steps.last(where: { $0.step != .back })?.to ?? steps.last?.to else {
            // A short cold with no steps: the week after the well day.
            return (ill, PlanView.addDays(h.symptomFreeSince ?? ill, testFreeDaysAfter))
        }
        return (ill, PlanView.addDays(last, testFreeDaysAfter))
    }

    /*
     * Which step today is on.
     * OPEN: day-level 48 h (the calmer reading: a little longer, never shorter).
     * 2.49: every illness has a last day — there is no endless "out long" any more.
     */
    public static func ladderStep(_ input: RuleBookInput) -> RBLadderState {
        let h = input.health, today = input.today
        if let stop = h.stopSignSince, stop <= today, (h.doctorSeenOn ?? "") < stop {
            return RBLadderState(step: .paused, from: stop, to: "")
        }
        guard let ill = h.illSince, ill <= today, let kind = h.illness else { return RBLadderState(step: .none, from: "", to: "") }
        guard let free = h.symptomFreeSince, free <= today else {
            return RBLadderState(step: kind == .belowNeck ? .rest : .cold, from: ill, to: "")
        }
        return wayBack(h, input.settings).first { today <= $0.to } ?? RBLadderState(step: .none, from: "", to: "")
    }

    /*
     * "I'm ill" tapped on `today`. An illness that comes while a way back runs, or within a
     * week after it ended, is not a fresh start: the days away go on counting from the FIRST
     * ill day, so the second illness can only make the way back longer, never shorter.
     */
    public static func fallIll(_ h: RBHealthTaps, kind: RBIllness, today: String, settings: RuleBookSettings) -> RBHealthTaps {
        var next = h
        if let was = h.illSince, was < today {
            let running: Set<RBLadder> = [.rest, .easyDays, .cold, .week1, .week2, .back]
            var taps = h; taps.stopSignSince = nil   // a Stop sign on top never hides the illness under it
            let recent = (0...7).contains { running.contains(ReturnLadder.ladder(taps, settings, PlanView.addDays(today, -$0))) }
            next.wayBackFrom = recent ? wayBackStart(h) : nil
        } else if h.illSince == nil {
            next.wayBackFrom = nil
        }
        next.illSince = today
        next.illness = kind
        next.symptomFreeSince = nil
        next.stillNotRight = []
        next.illBack = []
        next.movedOn = []
        return next
    }

    /*
     * 2.53 (fault: "ill since" was always today; "well since" could be a day he had answered Not well).
     *
     * The first day he may name as "ill since": up to `illSinceBackDays` back, and never before a
     * session he did while well... he may have trained into it, so only the range limits it.
     */
    public static let illSinceBackDays = 60

    public static func illSinceChoices(today: String) -> ClosedRange<String> {
        PlanView.addDays(today, -illSinceBackDays)...today
    }

    /* "I am ill since `day`": the same as fallIll on that day, with the day held inside the allowed range. */
    public static func fallIll(_ h: RBHealthTaps, kind: RBIllness, since day: String, today: String, settings: RuleBookSettings) -> RBHealthTaps {
        let range = illSinceChoices(today: today)
        return fallIll(h, kind: kind, today: min(max(day, range.lowerBound), range.upperBound), settings: settings)
    }

    /*
     * The first day he may name as "well since": not before the illness began, not before "The illness
     * is back", and — new — after the last day he answered "Not well" in the morning (a day he told the
     * app he was not well can never be a well day, nor can a day before it). Nil: no day up to today
     * may be named (he answered Not well today).
     */
    public static func earliestWellDay(_ h: RBHealthTaps, notWellDays: Set<String>, today: String) -> String? {
        guard let ill = h.illSince else { return nil }
        var first = max(ill, h.illBack.max() ?? ill)
        if let lastNotWell = notWellDays.filter({ $0 >= ill && $0 <= today }).max() {
            first = max(first, PlanView.addDays(lastNotWell, 1))
        }
        return first <= today ? first : nil
    }

    /* The day kept for "well since `day`": never earlier than `earliestWellDay`, never after today; nil when none may be named. */
    public static func wellDay(_ day: String, _ h: RBHealthTaps, notWellDays: Set<String>, today: String) -> String? {
        guard let first = earliestWellDay(h, notWellDays: notWellDays, today: today) else { return nil }
        return min(max(day, first), today)
    }

    /*
     * Fix round (finding 3): a "well since" day kept from before the rule above (2.52 took any day he named,
     * also one he had answered Not well on) is read again by the same rule: a day he answered Not well, and
     * any day before it, is not a well day. The day that should be kept instead, or nil when the kept day is
     * fine (or no day up to today may be named).
     *
     * Only the mornings up to the day he SAID he felt well count (`saidBy`: the day his illness taps last
     * changed; a later "Just not right yet" or "Move on" was tapped after it). A Not well answered after
     * that only records how he felt — it never moves the day, and never sends him back to rest.
     */
    public static func repairedWellDay(_ h: RBHealthTaps, notWellDays: Set<String>, saidBy: String, today: String) -> String? {
        guard let ill = h.illSince, let free = h.symptomFreeSince, free <= today else { return nil }
        let by = ([saidBy, today] + h.stillNotRight.filter { $0 >= free } + h.movedOn.filter { $0 >= free }).min() ?? today
        guard let last = notWellDays.filter({ $0 >= ill && $0 >= free && $0 <= by }).max() else { return nil }
        let day = PlanView.addDays(last, 1)
        return day <= today ? day : nil
    }

    /* Why today cannot be a well day, said where the choice would be. */
    public static let notWellTodayWords = "You answered Not well this morning. Say you feel well tomorrow, or change this morning\u{2019}s answer first."

    /* 2.49 "Not well after all": what he can say on the step he is on (none while he has not said he feels well). */
    public static func notWellChoices(_ h: RBHealthTaps, _ s: RuleBookSettings, today: String) -> [RBNotWell] {
        guard h.illSince != nil, h.symptomFreeSince != nil else { return [] }
        switch ReturnLadder.ladder(h, s, today) {
        case .rest: return [.illnessBack, .tooEarly]
        case .easyDays, .week1, .week2, .back:
            return h.stillNotRight.contains(today) ? [.illnessBack] : [.illnessBack, .notRightYet]
        default: return []
        }
    }

    /*
     * 2.49 "Not well after all", his answer. Only ever more careful:
     *   the illness is back → he is ill again from today, the SAME illness (its first day stays):
     *                         rest after fever, easy and shorter with a cold, until he feels well again;
     *   said it too early   → "I feel well again" is taken back (while resting only);
     *   just not right yet  → see wayBack above (once a day).
     */
    public static func notWell(_ h: RBHealthTaps, _ what: RBNotWell, today: String, settings: RuleBookSettings) -> RBHealthTaps {
        guard notWellChoices(h, settings, today: today).contains(what) else { return h }
        var next = h
        switch what {
        case .illnessBack:
            next.symptomFreeSince = nil
            if !next.illBack.contains(today) { next.illBack.append(today) }
        case .tooEarly:
            next.symptomFreeSince = nil
        case .notRightYet:
            next.stillNotRight.append(today)
        }
        return next
    }

    /* The open sessions on these days that a ladder step may change (never a sim, the race or race week — L6). */
    static func ladderSessions(_ input: RuleBookInput, days: [String], tests: Bool = true) -> [RBSession] {
        input.sessions.filter { s in
            let l = labels(s)
            return days.contains(s.day) && s.counts && s.status == .open && !l.sim && !l.race && (tests || !l.test)
                && input.week(of: s.day) != input.settings.raceWeek
        }
    }

    /*
     * 2.49: how far the way-back cards he took have brought each session down already
     * (percent of the plan's own minutes). A later card of the same way back — a longer
     * step, a step down, the illness back — then never cuts the same session twice.
     */
    static func lightened(_ input: RuleBookInput) -> [String: Int] {
        var out: [String: Int] = [:]
        for r in input.log where r.trigger == .section5 {
            guard case .took(let i)? = r.answer, let moves = r.choice(i) else { continue }
            let to = r.key.hasPrefix("week2|") ? 75 : (r.key.hasPrefix("cold|") ? 70 : 50)
            for case .shorten(let id, _) in moves { out[id] = min(out[id] ?? 100, to) }
        }
        return out
    }

    /* Shorter to `n` percent of the plan, and easy — less only what an earlier card of this way back has done. */
    static func lighten(_ s: RBSession, to n: Int, easy: Bool, instead: RBSubstitute?, at: [String: Int]) -> [Move] {
        var moves: [Move] = []
        let now = at[s.id] ?? 100
        if now > n { moves.append(.shorten(session: s.id, minutes: percent(s.plannedMin, n * 100 / now))) }
        if easy && !(at[s.id] != nil && alreadyEasy(s)) { moves.append(.makeEasier(session: s.id, instead: instead)) }
        return moves
    }

    /* Week 1 back: half, all easy; keys, bricks and tests dropped. */
    static func ladderWeek1(_ input: RuleBookInput, days: [String], rowInstead: Bool = false, tests: Bool = true,
                            at: [String: Int] = [:]) -> [Move] {
        var moves: [Move] = []
        for s in ladderSessions(input, days: days, tests: tests) {
            let l = labels(s)
            if l.key || l.brick || l.test { moves.append(.drop(session: s.id)); continue }
            moves += lighten(s, to: 50, easy: true, instead: rowInstead && s.sport == .run ? .row : nil, at: at)
        }
        return moves
    }

    /* Week 2 back: three quarters; all easy but the one mid-week quality session of highest priority. */
    static func ladderWeek2(_ input: RuleBookInput, days: [String], rowInstead: Bool = false, tests: Bool = true,
                            at: [String: Int] = [:]) -> [Move] {
        let list = ladderSessions(input, days: days, tests: tests)
        let quality = list.first { $0.slot == .bikeQuality && !labels($0).test } ?? list.first { $0.slot == .runQuality && !labels($0).test }
        var moves: [Move] = []
        for s in list {
            // A test in this time is dropped, not shortened (spec: tests missed then are not repeated).
            if labels(s).test { moves.append(.drop(session: s.id)); continue }
            moves += lighten(s, to: 75, easy: s.id != quality?.id, instead: rowInstead && s.sport == .run ? .row : nil, at: at)
        }
        return moves
    }

    /* Easy and shorter at `percent`; keys and tests dropped when `dropKeys`. */
    static func ladderEasy(_ input: RuleBookInput, days: [String], percent n: Int, dropKeys: Bool, at: [String: Int] = [:]) -> [Move] {
        var moves: [Move] = []
        for s in ladderSessions(input, days: days) {
            let l = labels(s)
            if dropKeys && (l.key || l.test) { moves.append(.drop(session: s.id)); continue }
            moves += lighten(s, to: n, easy: true, instead: nil, at: at)
        }
        return moves
    }

    static func days(from: String, count: Int) -> [String] { (0..<max(0, count)).map { PlanView.addDays(from, $0) } }

    /*
     * The name a way-back card is kept under. The first card of a step keeps its 2.48 name.
     * 2.49: a step longer than 7 days gets a card for each 7 days of it, and every
     * "Not well after all" tap lets the step he then is on offer its card again.
     */
    public static func ladderCardKey(_ state: RBLadderState, _ h: RBHealthTaps, today: String) -> String? {
        let ill = h.illSince ?? ""
        let taps = h.illBack.count + h.stillNotRight.filter { $0 <= today }.count
        let block = state.from.isEmpty ? 0 : max(0, daysBetween(state.from, today)) / 7
        let more = block == 0 && taps == 0 ? "" : "|b\(block)n\(taps)"
        switch state.step {
        case .easyDays: return "easy|" + ill + more
        case .cold: return "cold|" + ill + "|" + String(daysBetween(ill, today) / 7) + (h.illBack.isEmpty ? "" : "|n\(h.illBack.count)")
        case .week1: return "week1|" + ill + more
        case .week2: return "week2|" + ill + more
        default: return nil
        }
    }

    /*
     * Section 5's own cards: one at the start of each step that changes the
     * plan (two easy days, a cold, week 1, week 2). Rest and a pause change
     * nothing — the plan simply shows "Rest" or "Paused".
     */
    static func section5(_ input: RuleBookInput) -> [Candidate]? {
        let state = ladderStep(input)
        guard let key = ladderCardKey(state, input.health, today: input.today) else { return nil }
        if input.log.contains(where: { $0.trigger == .section5 && $0.key == key }) { return nil }
        let at = lightened(input)
        func dayWord(_ n: Int) -> String { n == 1 ? "day" : "days" }
        switch state.step {
        case .easyDays:
            let d = days(from: input.today, count: daysBetween(input.today, state.to) + 1)
            return [Candidate(trigger: .section5, step: 0, key: key, moves: ladderEasy(input, days: d, percent: 50, dropKeys: true, at: at),
                              headline: "Next \(d.count) \(dayWord(d.count)): easy, and half the minutes", why: ladderText(.easyDays))]
        case .cold:
            let d = days(from: input.today, count: 7)
            return [Candidate(trigger: .section5, step: 0, key: key, moves: ladderEasy(input, days: d, percent: 70, dropKeys: true, at: at),
                              headline: "Next 7 days: easy and shorter, no hard sessions", why: ladderText(.cold))]
        case .week1:
            // 2.48: to the end of week 1, not always 7 days — else it reached into week 2 and the cuts stacked.
            let d = days(from: input.today, count: min(7, daysBetween(input.today, state.to) + 1))
            return [Candidate(trigger: .section5, step: 1, key: key, moves: ladderWeek1(input, days: d, at: at),
                              headline: "Next \(d.count) \(dayWord(d.count)): half the minutes, all easy", why: ladderText(.week1)),
                    Candidate(trigger: .section5, step: 1, key: key, moves: ladderWeek1(input, days: d, rowInstead: true, at: at),
                              headline: RuleBookWords.rowInstead, why: ladderText(.week1))]
        case .week2:
            let d = days(from: input.today, count: min(7, daysBetween(input.today, state.to) + 1))
            return [Candidate(trigger: .section5, step: 2, key: key, moves: ladderWeek2(input, days: d, at: at),
                              headline: "Next \(d.count) \(dayWord(d.count)): three quarters of the minutes, one hard session", why: ladderText(.week2)),
                    Candidate(trigger: .section5, step: 2, key: key, moves: ladderWeek2(input, days: d, rowInstead: true, at: at),
                              headline: RuleBookWords.rowInstead, why: ladderText(.week2))]
        default:
            return nil
        }
    }

    static func ladderText(_ step: RBLadder) -> String { RuleBookWords.ladderText(step) }
}
