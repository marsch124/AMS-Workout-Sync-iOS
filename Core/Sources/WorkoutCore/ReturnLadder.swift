import Foundation

/*
 * The steps back after illness, as a staircase. Nothing is invented here: the
 * steps are the rule book's own (RuleBook.ladderStep), asked day by day, so
 * what is drawn is exactly what the plan does. After fever or chest symptoms:
 * rest until 48 hours symptom-free, two easy days, week 1 (about half, all
 * easy), week 2 (about three quarters), back on the plan. After a cold above
 * the neck: easy and shorter while it lasts, then the same weeks (only when
 * he was out a week or more — a shorter illness has no weeks).
 */
public enum ReturnLadder {

    public enum State: Equatable { case done, current, ahead }

    public struct Stair: Equatable, Identifiable {
        public var id: Int { number }
        public let number: Int
        public let step: RBLadder
        public let state: State
        /* First and last day; "" when not known yet (a step that starts when he is symptom-free). */
        public let from: String
        public let to: String
        /* How many days it lasts, when known. */
        public let days: Int?
        public let title: String
        public let words: String
    }

    static func title(_ s: RBLadder) -> String {
        switch s {
        case .rest: return "Rest"
        case .easyDays: return "Two easy days"
        case .cold: return "Cold: easy and shorter"
        case .week1: return "Week 1 back"
        case .week2: return "Week 2 back"
        case .back: return "Back on your plan"
        default: return ""
        }
    }

    /* 2.43, his "I don't understand what it is saying": each step in everyday words, what to DO. */
    public static func plain(_ s: RBLadder) -> String {
        switch s {
        case .rest: return "No training. Rest until you have felt completely well for 2 full days (48 hours)."
        case .easyDays: return "Train, but only easy: no hard parts, nothing long."
        case .cold: return "Easy and shorter sessions while the cold lasts."
        case .week1: return "About half your planned time. Everything easy, no hard sessions."
        case .week2: return "About three quarters of your planned time. One harder session mid-week."
        case .back: return "Your normal plan again."
        default: return ""
        }
    }

    /* The line above the steps: what this card is, and where he is. */
    public static func intro(_ stairs: [Stair]) -> String {
        guard let now = stairs.first(where: { $0.state == .current }) else { return "" }
        return "After an illness you come back in \(stairs.count) steps, so you don't fall ill again. You are on step \(now.number) of \(stairs.count)."
    }

    /* 2.43, his "I don't understand how today's plan is influenced by me saying I am sick": what it means for today.
     * True to the rule book: rest changes nothing in the plan (section5 offers no card); the other steps offer
     * one card that lightens the coming days, applied only by his tap. */
    public static func todayLine(_ s: RBLadder) -> String {
        switch s {
        case .rest: return "Today: no training, also not the sessions shown on this page. The app leaves your plan as it is while you rest."
        case .easyDays, .cold, .week1, .week2:
            return "Today: the app offers a card that makes the coming days lighter. Your plan changes only when you tap Take it on that card."
        case .back: return "Today: train as your plan says."
        default: return ""
        }
    }

    /* 2.44: where he is, said at the top of Today. Resting = the coral card; any other step = the green band. */
    public struct Status: Equatable {
        public let resting: Bool
        public let number: Int
        public let count: Int
        public let title: String
        public let line: String
        /* The sessions are easy only (two easy days, a cold, week 1): a tag on each session card. */
        public let easyOnly: Bool
        /* Steps 2-4: the week is lighter than the plan. */
        public let lighter: Bool
        /* 2.44.1: resting, but he has said since when he feels well ("" day keys otherwise nil). */
        public var wellSince: String? = nil
        /* 2.44.1: the day training starts again (the next step's first day), once known. */
        public var backOn: String? = nil
        /* 2.45: the step itself, for its picture on the card and the band. */
        public var step: RBLadder = .none
    }

    /* 2.45: the way back ended yesterday — today alone the band becomes a "Back on your plan" note. */
    public static func finished(health: RBHealthTaps, settings: RuleBookSettings, today: String) -> Bool {
        guard health.illSince != nil else { return false }
        let yesterday = PlanView.addDays(today, -1)
        let ended: Set<RBLadder> = [.rest, .easyDays, .cold, .week1, .week2, .back]
        return ladder(health, settings, today) == .none && ended.contains(ladder(health, settings, yesterday))
    }

    /* 2.46: what the way back came to, shown from the "Back on your plan" note on its one day. */
    public struct Summary: Equatable {
        public let illSince: String
        public let backOn: String
        /* From the first ill day until the first session done again (all of it if none was). */
        public let daysAway: Int
        /* Sessions done on the easy-only steps: two easy days, a cold, week 1. */
        public let easySessions: Int
        /* Every session done from the first ill day to the last day of the way back. */
        public let allSessions: Int
        public let wayBackDays: Int
        /* 2.47: days of sessions on the easy-only steps that he rated effort 7 or more. */
        public let hardDays: [String]

        public init(illSince: String, backOn: String, daysAway: Int, easySessions: Int, allSessions: Int, wayBackDays: Int, hardDays: [String] = []) {
            self.illSince = illSince; self.backOn = backOn; self.daysAway = daysAway
            self.easySessions = easySessions; self.allSessions = allSessions; self.wayBackDays = wayBackDays
            self.hardDays = hardDays
        }

        /* 2.47: a gentle note, nil when every easy session stayed easy. */
        public var hardNote: String? {
            guard let first = hardDays.first else { return nil }
            let when = hardDays.count == 1 ? "On \(ReturnLadder.dayWords(first))" : "On \(hardDays.count) days"
            return "\(when) an easy session went hard (effort 7 or more). Next time, keep it gentle on the easy steps."
        }
    }

    /* "Mon 2 Nov" */
    public static func dayWords(_ day: String) -> String { "\(CoachChange.dayName(day)) \(CoachChange.shortDay(day))" }

    public static func summary(health: RBHealthTaps, settings: RuleBookSettings, sessions: [RBSession], today: String) -> Summary? {
        guard finished(health: health, settings: settings, today: today), let ill = health.illSince else { return nil }
        let last = PlanView.addDays(today, -1)
        let done = sessions.filter { $0.status == .done && $0.counts && $0.day >= ill && $0.day <= last }
        let easySteps: Set<RBLadder> = [.easyDays, .cold, .week1]
        let easyDone = done.filter { easySteps.contains(ladder(health, settings, $0.day)) }
        let hard = Array(Set(easyDone.filter { ($0.rpe ?? 0) >= 7 }.map(\.day))).sorted()
        let total = RuleBook.daysBetween(ill, last) + 1
        let away = done.map(\.day).filter { $0 > ill }.min().map { RuleBook.daysBetween(ill, $0) } ?? total   // 2.48: a session on the morning he fell ill is not the first one back
        return Summary(illSince: ill, backOn: today, daysAway: away, easySessions: easyDone.count, allSessions: done.count,
                       wayBackDays: total, hardDays: hard)
    }

    /* 2.47: the last finished way back, on any day after it (for Progress). nil while one runs or none ended. */
    public static func lastSummary(health: RBHealthTaps, settings: RuleBookSettings, sessions: [RBSession], today: String) -> Summary? {
        guard let ill = health.illSince, ill < today else { return nil }
        var day = PlanView.addDays(ill, 1)
        while day <= today {
            if finished(health: health, settings: settings, today: day) {
                return summary(health: health, settings: settings, sessions: sessions, today: day)
            }
            day = PlanView.addDays(day, 1)
        }
        return nil
    }

    /* 2.48: the days of this illness he was told to rest. Sessions on them are skipped, never "behind". */
    public static func restDays(health: RBHealthTaps, settings: RuleBookSettings, today: String) -> Set<String> {
        guard let ill = health.illSince, ill <= today else { return [] }
        var out = Set<String>()
        var day = max(ill, PlanView.addDays(today, -60))
        while day <= today {
            if ladder(health, settings, day) == .rest { out.insert(day) }
            day = PlanView.addDays(day, 1)
        }
        return out
    }

    /* 2.48: whether the plan was really made lighter for this step — said on Today, so "lighter" is never claimed of an unchanged plan. */
    public static func cardWords(step: RBLadder, illSince: String, entries: [SuggestionEntry], cardsHere: Bool, today: String = "") -> String? {
        let prefix: String
        switch step {
        case .easyDays: prefix = "easy|" + illSince
        // A cold gets a new card each week: only this week's card speaks for this week.
        case .cold: prefix = "cold|" + illSince + (today.isEmpty ? "" : "|" + String(RuleBook.daysBetween(illSince, today) / 7))
        case .week1: prefix = "week1|" + illSince
        case .week2: prefix = "week2|" + illSince
        default: return nil
        }
        guard cardsHere else { return "The card that makes your plan lighter is on your iPhone. The plan here shows what you chose there." }
        guard let e = entries.last(where: { $0.record.trigger == .section5 && ($0.record.key == prefix || (step != .cold || today.isEmpty) && $0.record.key.hasPrefix(prefix)) }) else {
            return "Your plan is not changed yet. A card to make these days lighter comes here on Today."
        }
        switch e.record.answer {
        case nil: return "Your plan is not changed yet. The card below makes these days lighter when you tap Take it."
        case .took where !e.undone: return "Your plan is made lighter for these days."
        default: return "You kept your plan as it was. Train easy anyway: easy pace and shorter."
        }
    }

    /* 2.48: every finished way back, newest first: the illness in `health` and the ones before it. */
    public static func history(past: [RBHealthTaps], health: RBHealthTaps, settings: RuleBookSettings,
                               sessions: [RBSession], today: String) -> [Summary] {
        var seen = Set<String>()
        let all = ([health] + past).filter { h in h.illSince.map { seen.insert($0).inserted } ?? false }
            .sorted { ($0.illSince ?? "") < ($1.illSince ?? "") }
        var out: [Summary] = []
        for (i, h) in all.enumerated() {
            // A way back cut short by the next illness never finished: it must have ended before that one began.
            let next = i + 1 < all.count ? all[i + 1].illSince : nil
            let until = next.map { min(today, $0) } ?? today
            if let s = lastSummary(health: h, settings: settings, sessions: sessions, today: until) { out.append(s) }
        }
        return out.sorted { $0.backOn > $1.backOn }
    }

    /* 2.48: while he is on an easy-only step — the newest session of this way back that went hard (effort 7+). */
    public struct HardNow: Equatable {
        public let day: String
        public let effort: Int
        public init(day: String, effort: Int) { self.day = day; self.effort = effort }
        public func words(today: String) -> String {
            let gap = RuleBook.daysBetween(day, today)
            let when = gap == 0 ? "Today" : (gap == 1 ? "Yesterday" : ReturnLadder.dayWords(day))
            return "\(when) an easy session went hard (effort \(effort)). Keep the next ones gentle: easy only on this step."
        }
    }

    public static func hardNow(health: RBHealthTaps, settings: RuleBookSettings, sessions: [RBSession], today: String) -> HardNow? {
        let easySteps: Set<RBLadder> = [.easyDays, .cold, .week1]
        guard let ill = health.illSince, easySteps.contains(ladder(health, settings, today)) else { return nil }
        let hard = sessions.filter { $0.status == .done && $0.counts && ($0.rpe ?? 0) >= 7 && $0.day >= ill && $0.day <= today
                                     && easySteps.contains(ladder(health, settings, $0.day)) }
        guard let last = hard.max(by: { ($0.day, $0.rpe ?? 0) < ($1.day, $1.rpe ?? 0) }) else { return nil }
        return HardNow(day: last.day, effort: last.rpe ?? 7)
    }

    static func ladder(_ h: RBHealthTaps, _ settings: RuleBookSettings, _ day: String) -> RBLadder {
        RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: day, weekCaps: [:], today: day,
                                          health: h, settings: settings)).step
    }

    /* 2.44.1: the resting card's words once he said he feels well: since when, and the day training starts again. */
    public static func wellWords(_ s: Status, today: String) -> String? {
        guard let well = s.wellSince else { return nil }
        let since = well == today ? "today" : (RuleBook.daysBetween(well, today) == 1 ? "yesterday" : "\(CoachChange.dayName(well)) \(CoachChange.shortDay(well))")
        guard let back = s.backOn else { return "You feel well since \(since). Rest 2 full days more before the next step." }
        let on = RuleBook.daysBetween(today, back) == 1 ? "tomorrow" : "\(CoachChange.dayName(back)) \(CoachChange.shortDay(back))"
        return "You feel well since \(since). Easy training starts again \(on)."
    }

    public static func status(_ stairs: [Stair], illSince: String?, today: String, wellSince: String? = nil) -> Status? {
        guard let now = stairs.first(where: { $0.state == .current }) else { return nil }
        let n = stairs.count
        if now.step == .rest {
            let day = illSince.map { RuleBook.daysBetween($0, today) + 1 } ?? 1
            let next = stairs.first(where: { $0.number == now.number + 1 })?.from
            return Status(resting: true, number: now.number, count: n, title: "Resting after illness",
                          line: "Day \(day) \u{00B7} step \(now.number) of \(n)", easyOnly: false, lighter: false,
                          wellSince: wellSince, backOn: wellSince != nil && next?.isEmpty == false ? next : nil, step: now.step)
        }
        var line = now.title
        if !now.from.isEmpty, let len = now.days, len > 1 {
            let d = min(len, max(1, RuleBook.daysBetween(now.from, today) + 1))
            line += " \u{00B7} day \(d) of \(len)"
        }
        // 2.48: with a cold he is still ill, not back: the title says so.
        return Status(resting: false, number: now.number, count: n,
                      title: now.step == .cold ? "You have a cold \u{00B7} step \(now.number) of \(n)"
                                               : "Back from illness \u{00B7} step \(now.number) of \(n)", line: line,
                      easyOnly: [.easyDays, .cold, .week1].contains(now.step),
                      lighter: [.easyDays, .cold, .week1, .week2].contains(now.step), step: now.step)
    }

    static let shown: Set<RBLadder> = [.rest, .easyDays, .cold, .week1, .week2, .back]

    /* The stairs of the return that is running; empty when none is (no illness, a pause, or out for three weeks or more). */
    public static func stairs(health: RBHealthTaps, settings: RuleBookSettings, today: String) -> [Stair] {
        func step(_ h: RBHealthTaps, _ day: String) -> RBLadderState {
            RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: day, weekCaps: [:], today: day,
                                              health: h, settings: settings))
        }
        let now = step(health, today)
        guard shown.contains(now.step), let ill = health.illSince else { return [] }

        // With the symptom-free day not yet known, the steps ahead are those he would have if it were today.
        var plan = health
        let known = health.symptomFreeSince != nil
        if !known { plan.symptomFreeSince = max(today, ill) }

        var runs: [(step: RBLadder, from: String, to: String)] = []
        var day = ill
        for _ in 0..<120 {
            let s = step(plan, day)
            if shown.contains(s.step) {
                if let last = runs.last, last.step == s.step { runs[runs.count - 1].to = day }
                else { runs.append((s.step, day, day)) }
            } else if s.step == .outLong { break }   // 2.48: ill for weeks and not yet well: the rest card stays, with the steps known so far
            day = PlanView.addDays(day, 1)
        }
        // The last stair, "back on your plan", is the end of the climb: it ends where the rule ends.
        let currentIndex = runs.firstIndex { $0.step == now.step } ?? 0
        return runs.enumerated().map { i, r in
            let state: State = i < currentIndex ? .done : (i == currentIndex ? .current : .ahead)
            let from = (known || state != .ahead) ? r.from : ""
            let to = (known || state == .done) ? r.to : ""
            let length = RuleBook.daysBetween(r.from, r.to) + 1
            return Stair(number: i + 1, step: r.step, state: state, from: from, to: to,
                         days: (!to.isEmpty || state == .ahead) ? length : nil,
                         title: title(r.step), words: plain(r.step))
        }
    }
}
