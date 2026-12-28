import Foundation

/*
 * 2.76 "Your week with Claude", part 1: what the APP works out before Claude is asked.
 *
 * Before: Claude got one week of raw counts and was told not to compare, so it could only retell them.
 * Now the app compares the week with the weeks before it and hands Claude numbered facts (F1 …); Claude only
 * says what they mean. A fact with too little behind it is left out, never sent as zero. Titles, names and
 * notes never leave the device: a session is named by its kind ("easy run").
 */

public struct WeekFact: Equatable, Sendable {
    public let id: String
    public let text: String
}

/* What the card draws, from the app's own figures. Kept with the written week, so it is the same on every device. */
public struct WeekChart276: Codable, Equatable, Sendable {
    public struct Bar: Codable, Equatable, Sendable {
        public var label: String
        /* What stands above the bar ("5", "5/12"). */
        public var text: String
        /* 0 … 1 of the full height. */
        public var height: Double
        public var strong: Bool
    }
    public var bars: [Bar]
    /* Where the plan's line runs, 0 … 1; nil = no line. */
    public var line: Double?
    public var title: String
    public var note: String
}

/* One open session of next week Claude may point at. */
public struct WeekNext276: Codable, Equatable, Sendable {
    /* "N1", "N2" …: the only name Claude knows it by. */
    public var number: String
    public var session: String
    public var day: String
    public var sport: String
    /* "easy run" */
    public var name: String
    /* What the app says it is for. */
    public var purpose: String?
}

public enum WeekLead276: String, Codable, CaseIterable, Sendable {
    case effort, block, rhythm, mornings, long, steady
}

public struct WeekStudy276: Equatable, Sendable {
    public var facts: [WeekFact] = []
    public var charts: [WeekLead276: WeekChart276] = [:]
    public var next: [WeekNext276] = []
    /* The app's own pick of the session that matters most next week. */
    public var pick: String?
    /* This week's easy sessions against the weeks before: 1 harder, 0 as usual, -1 easier, nil not known. */
    public var effortTurn: Int?
    public var signals: [WeekLead276] = []
    /* Why there is nothing to ask about yet, in his words; nil = he may ask. */
    public var tooLittle: String?
    /* The plan held nothing for this week (before its first or after its last one): no card at all. */
    public var nothingPlanned = false

    public init() {}

    public func fact(_ id: String) -> WeekFact? { facts.first { $0.id == id } }
    /* What is sent. */
    public var text: String { facts.map { "\($0.id). \($0.text)" }.joined(separator: "\n") }

    // MARK: worked out

    static let fullDays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    public static func dayName(_ day: String) -> String { fullDays[RuleBook.weekday(day)] }

    /* "easy run", "long bike", "heavy strength": never its title. */
    static func kindName(_ s: RBSession) -> String {
        let l = RuleBook.labels(s), sport = s.sport == .other ? "session" : s.sport.rawValue
        if l.race { return "race" }
        if l.sim { return "race rehearsal" }
        if l.test { return "\(sport) test" }
        if l.brick { return "brick" }
        if l.long { return "long \(sport)" }
        switch RuleBook.sessionClass(s) {
        case .hard: return "hard \(sport)"
        case .heavyStrength: return "heavy strength"
        case .moderate: return s.sport == .strength ? "strength" : "steady \(sport)"
        case .easy: return s.sport == .strength ? "strength" : "easy \(sport)"
        case .other: return sport
        }
    }

    /* The easy swims, bikes and runs. Long ones have their own effort in the plan, and strength its own scale. */
    static func meantEasy(_ s: RBSession) -> Bool {
        [.swim, .bike, .run].contains(s.sport) && RuleBook.sessionClass(s) == .easy
    }

    static func hours(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes) min" : (minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min")
    }

    /*
     * `offDays`: every day inside a break, of any kind. Its sessions are not counted as not done, and why he was
     * off is never said; days to come belong in it too, so nothing is named for next week that he will not train.
     * `before`: the week written last Sunday, for the thread from week to week. `onlyWhether`: stop once it is
     * known whether he may ask (the card looks at that on every redraw).
     */
    public static func make(from input: RuleBookInput, monday: String, offDays: Set<String> = [],
                            before: ClaudeSavedReview? = nil, onlyWhether: Bool = false) -> WeekStudy276 {
        var out = WeekStudy276()
        let today = input.today
        func days(_ m: String) -> [String] { (0..<7).map { PlanView.addDays(m, $0) } }
        func week(_ back: Int) -> String { PlanView.addDays(monday, -7 * back) }
        let all = input.sessions.filter { $0.sport != .rest && $0.counts }
        var byWeek: [String: [RBSession]] = [:]
        for s in all { byWeek[PlanView.weekStart(s.day), default: []].append(s) }
        func sessions(_ m: String) -> [RBSession] { byWeek[m] ?? [] }
        func done(_ m: String) -> [RBSession] { sessions(m).filter { $0.status == .done } }
        /* Took place or was due: an open one of today may still come, a changed one was his choice, a day off is not missed. */
        func due(_ m: String) -> [RBSession] {
            sessions(m).filter { s in
                if s.status == .done { return true }
                if s.status == .changed || offDays.contains(s.day) { return false }
                return s.status == .missed || s.day < today
            }
        }
        func minutes(_ list: [RBSession]) -> Int { list.reduce(0) { $0 + ($1.actualMin ?? $1.plannedMin) } }
        func offCount(_ m: String) -> Int { days(m).filter(offDays.contains).count }
        func add(_ id: String, _ text: String) { out.facts.append(WeekFact(id: id, text: text)) }

        let did = done(monday)
        let nextMonday = PlanView.addDays(monday, 7)
        out.nothingPlanned = sessions(monday).isEmpty
        let nextLook = sessions(nextMonday).isEmpty ? "" : " Your next look back is on Sunday " + CoachChange.shortDay(PlanView.addDays(monday, 13)) + "."
        let off = offCount(monday)
        let earlier = (1...3).map(week).filter { !done($0).isEmpty && offCount($0) < 4 }
        if off >= 4 { out.tooLittle = "You had \(off) days off this week." + nextLook }
        else if did.count < 2 { out.tooLittle = "Fewer than two sessions are logged this week. Log what you did, and you can ask." }
        else if earlier.isEmpty { out.tooLittle = "Claude compares weeks, and there is no earlier week yet." + nextLook }
        if onlyWhether { return out }

        // F1 the week
        var lines: [String] = []
        for sport in ClaudeReview.sportOrder {
            let d = due(monday).filter { $0.sport == sport }
            guard !d.isEmpty else { continue }
            let ok = d.filter { $0.status == .done }
            lines.append("\(sport == .other ? "other" : sport.rawValue) \(ok.count) of \(d.count) sessions, \(minutes(ok)) of \(d.reduce(0) { $0 + $1.plannedMin }) min")
        }
        // Activities outside the plan are left out: some come from the watch alone, and he has not entered them.
        let openToday = sessions(monday).filter { $0.day == today && $0.status == .open && !offDays.contains($0.day) }
        add("F1", "This week, done of planned: " + (lines.isEmpty ? "nothing" : lines.joined(separator: "; ")) + "."
            + (openToday.isEmpty ? "" : " Still open today, so neither done nor missed: " + openToday.map { "\(kindName($0)) \($0.plannedMin) min" }.joined(separator: ", ") + "."))

        // F2 the block
        let phaseWeeks = input.weeks.map {
            PhaseWeek253(number: $0.number, monday: $0.monday, phase: $0.phase, isEasy: $0.tag == .easy, isTest: $0.tag == .test)
        }
        let raceDay = all.filter { RuleBook.labels($0).race && $0.day >= monday }.map(\.day).min()
        let now = Phases253.now(weeks: phaseWeeks, raceDay: raceDay, today: monday)
        if let phase = now.phase, let kind = BlockIntro.kind(ofPhase: phase.name) {
            let words = BlockIntro.text(kind)
            var t = "The block: \(phase.name), week \(now.weekInPhase ?? 1) of \(phase.weeks). Kind of week: \(Phases253.weekWords(now.weekKind))."
            t += " What it is for: \(words.forIt) What to watch: \(words.watch)"
            if let raceDay, raceDay > today { t += " Weeks to the race: \((Stats.daysBetween(today, raceDay) + 6) / 7)." }
            add("F2", t)
        }

        // F3 the sessions that carried the week
        let key = due(monday).filter { let l = RuleBook.labels($0); return l.key || l.long || RuleBook.sessionClass($0) == .hard }
        if !key.isEmpty {
            let words = key.sorted { $0.day < $1.day }.prefix(6).map { s -> String in
                guard s.status == .done else { return "\(dayName(s.day)) \(kindName(s)) not done" }
                var w = "\(dayName(s.day)) \(kindName(s)) \(s.actualMin ?? s.plannedMin) of \(s.plannedMin) min"
                if let r = s.rpe { w += ", felt \(r)" + (RuleBook.expectedEffort(s).map { ", plan asks \($0)" } ?? "") }
                return w
            }
            add("F3", "Key, hard and long sessions this week, \(key.filter { $0.status == .done }.count) of \(key.count) done: " + words.joined(separator: "; ") + ".")
        }

        /*
         * F4, F5 how hard it felt (1 to 10), against the plan and against his own weeks before. The easy sessions when
         * there are enough of them; most plan weeks hold too few, and then every session the plan gives an effort for.
         */
        struct Felt { var felt: Double, plan: Double, n: Int; var over: Double { felt - plan } }
        func felt(_ m: String, _ which: (RBSession) -> Bool) -> Felt? {
            let pairs = done(m).filter(which).compactMap { s -> (Double, Double)? in
                guard let r = s.rpe, r > 0, let e = RuleBook.expectedEffort(s) else { return nil }
                return (Double(r), Double(e))
            }
            guard !pairs.isEmpty else { return nil }
            let n = Double(pairs.count)
            return Felt(felt: pairs.reduce(0) { $0 + $1.0 } / n, plan: pairs.reduce(0) { $0 + $1.1 } / n, n: pairs.count)
        }
        func whole(_ x: Double) -> Int { Int(x.rounded()) }
        let groups: [(String, (RBSession) -> Bool)] = [("easy sessions", meantEasy), ("sessions", { _ in true })]
        for (name, which) in groups {
            guard let f = felt(monday, which), f.n >= 3 else { continue }
            let past = [3, 2, 1].map { b in offCount(week(b)) >= 4 ? nil : felt(week(b), which) }
            let known = past.compactMap { $0 }, answers = known.reduce(0) { $0 + $1.n }
            let compares = known.count >= 2 && answers >= 6
            if !compares, name != "sessions" { continue }
            let over = did.filter { RuleBook.feltHarder($0, today: today, margin: 2) }.count
            let under = did.filter { s in s.rpe.flatMap { r in RuleBook.expectedEffort(s).map { r > 0 && r <= $0 - 2 } } ?? false }.count
            add("F4", "How hard the \(f.n) \(name) of this week felt, 1 to 10: \(whole(f.felt)) on average; the plan asks for \(whole(f.plan)). Of all sessions, \(over) felt 2 or more above the plan and \(under) felt 2 or more below it.")
            if compares {
                // Against the plan, so a week with other sessions in it is still compared like with like.
                let usual = known.reduce(0) { $0 + $1.over * Double($1.n) } / Double(answers)
                let change = f.over - usual
                // And it must also have felt so: a week with easier sessions planned is not "harder" by the sum alone.
                let usualFelt = known.reduce(0) { $0 + $1.felt * Double($1.n) } / Double(answers)
                // Or it lies clearly on the other side of the plan, whatever the weeks before felt like.
                let turn = change >= 1 && (whole(f.felt) > whole(usualFelt) || f.over >= 1.5) ? 1
                    : (change <= -1 && (whole(f.felt) < whole(usualFelt) || f.over <= -1.5) ? -1 : 0)
                let verdict = turn > 0 ? "harder than usual" : turn < 0 ? "easier than usual"
                    : change >= 1 ? "less far below it or further above it than usual, though it felt no harder"
                    : change <= -1 ? "further below it or less far above it than usual, though it felt no easier" : "as usual"
                out.effortTurn = turn
                let list = past.map { $0.map { "\(whole($0.felt)) (plan \(whole($0.plan)))" } ?? "not known" }.joined(separator: ", ")
                add("F5", "How hard the \(name) felt, the 3 weeks before, oldest first: \(list). This week \(whole(f.felt)) (plan \(whole(f.plan))). Measured against the plan, this week was \(verdict).")
                if turn != 0 { out.signals.append(.effort) }
                let bars = (past + [f]).enumerated().map { i, x in
                    WeekChart276.Bar(label: i == 3 ? "now" : "", text: x.map { "\(whole($0.felt))" } ?? "\u{2013}",
                                     height: x.map { Double(whole($0.felt)) / 10 } ?? 0, strong: i == 3)
                }
                out.charts[.effort] = WeekChart276(bars: bars, line: Double(whole(f.plan)) / 10,
                                                   title: "\(name == "sessions" ? "Sessions" : "Easy sessions") felt like \(whole(f.felt)) of 10",
                                                   note: "The line is this week\u{2019}s plan: \(whole(f.plan)).")
            }
            break
        }

        // F6 long sessions
        func longest(_ sport: RBSport, _ ms: [String], _ min: (RBSession) -> Int, in list: (String) -> [RBSession]) -> Int? {
            ms.flatMap(list).filter { $0.sport == sport && RuleBook.labels($0).long }.map(min).max()
        }
        let actual = { (s: RBSession) in s.actualMin ?? s.plannedMin }
        var long: [String] = []
        for sport in [RBSport.bike, .run] {
            guard let was = longest(sport, (1...3).map(week), actual, in: done) else { continue }
            let this = longest(sport, [monday], actual, in: done), next = longest(sport, [nextMonday], { $0.plannedMin }, in: sessions)
            guard this != nil || next != nil else { continue }
            long.append("long \(sport.rawValue): longest of the 3 weeks before \(was) min"
                        + (this.map { ", this week \($0) min" } ?? (openToday.contains { $0.sport == sport && RuleBook.labels($0).long } ? ", this week\u{2019}s is still open today" : ", none this week")) + (next.map { ", planned next week \($0) min" } ?? ""))
        }
        if !long.isEmpty { add("F6", "Long sessions. " + long.joined(separator: "; ") + ".") }

        // F7 which sport or weekday gives way, over the last 6 weeks he trained in
        let counted = (0...5).map(week).filter { !done($0).isEmpty && offCount($0) < 4 }
        if counted.count >= 4 {
            let list = counted.flatMap(due)
            var parts: [(RBSport, Int, Int)] = []
            for sport in [RBSport.swim, .bike, .run, .strength] {
                let d = list.filter { $0.sport == sport }
                if d.count >= 4 { parts.append((sport, d.filter { $0.status == .done }.count, d.count)) }
            }
            if !parts.isEmpty {
                var t = "Sessions done of planned, last \(counted.count) weeks: " + parts.map { "\($0.0.rawValue) \($0.1) of \($0.2)" }.joined(separator: ", ") + "."
                let notDone = Dictionary(grouping: list.filter { $0.status != .done }) { RuleBook.weekday($0.day) }.mapValues(\.count)
                if let worst = notDone.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) }), worst.value >= 3 {
                    t += " The weekday with the most sessions not done: \(fullDays[worst.key]), \(worst.value)."
                }
                add("F7", t)
                let low = parts.min { Double($0.1) / Double($0.2) < Double($1.1) / Double($1.2) }!
                let rest = parts.filter { $0.0 != low.0 }
                let restShare = Double(rest.reduce(0) { $0 + $1.1 }) / Double(max(1, rest.reduce(0) { $0 + $1.2 }))
                if Double(low.1) / Double(low.2) <= 0.6, !rest.isEmpty, restShare >= 0.75 { out.signals.append(.rhythm) }
                out.charts[.rhythm] = WeekChart276(
                    bars: parts.map { .init(label: $0.0.rawValue, text: "\($0.1)/\($0.2)", height: Double($0.1) / Double($0.2), strong: $0.0 == low.0) },
                    line: 1, title: low.1 == low.2 ? "Every planned session done" : "\(low.0.rawValue.capitalized): \(low.1) of \(low.2) done",
                    note: "Your last \(counted.count) weeks. The line is your plan.")
            }
        }

        // F8 mornings: when he felt tired, never why
        // "Not well" and days off are left out: his health is not this card's business.
        func answers(_ m: String) -> [(String, Feel)] {
            days(m).filter { !offDays.contains($0) }.compactMap { d in input.feel.answer(on: d).flatMap { $0 == .unwell ? nil : (d, $0) } }
        }
        func low(_ m: String) -> [String] { answers(m).filter { $0.1.rawValue <= Feel.tired.rawValue }.map(\.0) }
        if answers(monday).count >= 5 {
            let tired = low(monday)
            let after = tired.filter { d in
                let y = PlanView.addDays(d, -1)
                return all.contains { $0.day == y && $0.status == .done && (RuleBook.sessionClass($0) == .hard || RuleBook.labels($0).long) }
            }
            var t = "Mornings answered: \(answers(monday).count). Tired or lower: \(tired.count); of those, on the day after a hard or long session: \(after.count)."
            let knownBefore = answers(week(1)).count >= 5
            if knownBefore { t += " The week before, Tired or lower: \(low(week(1)).count)." }
            add("F8", t)
            if knownBefore, tired.count >= 3, tired.count - low(week(1)).count >= 2 { out.signals.append(.mornings) }
            let counts = [3, 2, 1, 0].map { b in answers(week(b)).count >= 5 ? low(week(b)).count : nil }
            if counts.compactMap({ $0 }).count >= 2 {
                out.charts[.mornings] = WeekChart276(
                    bars: counts.enumerated().map { i, n in .init(label: i == 3 ? "now" : "", text: n.map(String.init) ?? "\u{2013}", height: Double(n ?? 0) / 7, strong: i == 3) },
                    line: nil, title: tired.count == 1 ? "1 tired morning" : "\(tired.count) tired mornings", note: "Week by week.")
            }
        }

        // F9 how much
        // A week off, or one before the plan began, is not known: never a nought.
        let spent: [Int?] = [3, 2, 1, 0].map { b in offCount(week(b)) >= 4 || sessions(week(b)).isEmpty ? nil : minutes(done(week(b))) }
        func plan(_ m: String) -> Int { sessions(m).filter { !offDays.contains($0.day) }.reduce(0) { $0 + $1.plannedMin } }
        if !earlier.isEmpty, let this = spent[3] {
            // Next week without its days off, against the full weeks before it.
            let most = byWeek.filter { $0.key < nextMonday }.map { $0.value.reduce(0) { $0 + $1.plannedMin } }.max() ?? 0, next = plan(nextMonday)
            let weeksBefore: String = spent.dropLast().map { $0.map(String.init) ?? "not known" }.joined(separator: ", ")
            let soFar: String = openToday.isEmpty ? "" : " so far, today is not over"
            var f9 = "Minutes trained, the 3 weeks before, oldest first: \(weeksBefore); this week \(this)\(soFar)."
            f9 += " Minutes planned: the week before \(plan(week(1))), this week \(plan(monday)), next week \(next)."
            if next > most && next > 0 { f9 += " Next week is the biggest of the plan so far." }
            add("F9", f9)
            let top = Double(max(1, spent.compactMap { $0 }.max() ?? 1))
            let chart = WeekChart276(bars: spent.enumerated().map { i, m in
                .init(label: i == 3 ? "now" : "", text: m.map { String(format: "%d:%02d", $0 / 60, $0 % 60) } ?? "\u{2013}", height: Double(m ?? 0) / top, strong: i == 3)
            }, line: nil, title: hours(this) + " trained", note: "Hours, week by week.")
            out.charts[.block] = chart
            out.charts[.steady] = chart
        }

        // F10 next week: the open sessions, by number
        let open = sessions(nextMonday).filter { $0.status == .open && $0.day >= today && $0.sport != .other && !offDays.contains($0.day) }
            .sorted { ($0.day, $0.row) < ($1.day, $1.row) }.prefix(14)
        var told: [String] = []
        // The last one of each kind, within the 6 weeks that are sent.
        var lastOfKind: [String: RBSession] = [:]
        for s in (0...5).reversed().flatMap({ done(week($0)) }).sorted(by: { $0.day < $1.day }) { lastOfKind[kindName(s)] = s }
        for (i, s) in open.enumerated() {
            let purpose = SessionPurpose.kind(PurposeInput(sport: s.sport.rawValue, title: s.title, intensity: s.intensity, plannedMin: s.plannedMin,
                                                           phase: s.phase, isKey: s.star, weekTag: input.weekInfo(input.week(of: s.day))?.tag))
                .map(SessionPurpose.words(for:))
            let n = "N\(i + 1)"
            out.next.append(WeekNext276(number: n, session: s.id, day: s.day, sport: s.sport.rawValue, name: kindName(s), purpose: purpose))
            var t = "\(n) = \(dayName(s.day)), \(kindName(s)), \(s.plannedMin) min"
            if let e = RuleBook.expectedEffort(s) { t += ", should feel like \(e) of 10" }
            if let last = lastOfKind[kindName(s)] {
                t += "; last one \(last.actualMin ?? last.plannedMin) min" + (last.rpe.map { ", felt \($0)" } ?? "")
            }
            if let purpose { t += "; for: \(purpose)" }
            told.append(t)
        }
        if !open.isEmpty {
            func weight(_ s: RBSession) -> Int {
                let l = RuleBook.labels(s)
                return (l.race ? 100_000 : l.test ? 50_000 : l.sim ? 40_000 : (l.key || l.long) ? 20_000 : RuleBook.sessionClass(s) == .hard ? 10_000 : 0) + s.plannedMin
            }
            let best = open.max { weight($0) < weight($1) }
            out.pick = out.next.first { $0.session == best?.id }?.number
            add("F10", "Next week\u{2019}s sessions: " + told.joined(separator: " | ") + "." + (out.pick.map { " The app\u{2019}s own pick of the one that matters most: \($0)." } ?? ""))
        }

        // F11 days off: said so they are not read as missed
        if off > 0 { add("F11", "Days off this week: \(off). Their sessions are not counted.") }

        // F12 last week's thread
        if let before, before.week == week(1), let letter = before.letter {
            var t = "Last week you told him: \(letter.insight)"
            if let n = letter.next {
                t += " For \(dayName(n.day))\u{2019}s \(n.name) you said: \(letter.how)"
                if let s = input.session(n.session) {
                    t += s.status == .done ? " He did it" + (s.rpe.map { ", it felt \($0)" } ?? "") + "." : s.status == .open && s.day >= today ? (s.day == today ? " It is still open today." : " He moved it to a later day.") : " It was not done; do not bring that up."
                }
            }
            if !letter.question.isEmpty {
                t += " You asked: \(letter.question)" + (letter.answer.map { WeekAsk276.gate($0) == .open ? " He answered: \($0)" : "" } ?? " He did not answer.")
            }
            add("F12", t)
        }

        // F13 the order of signals
        let lastLead = before.flatMap { $0.week == week(1) ? $0.letter?.lead : nil }
        add("F13", "What stands out most, by the app\u{2019}s own limits: " + (out.signals.isEmpty ? "nothing" : out.signals.map(\.rawValue).joined(separator: ", ")) + "."
            + (lastLead.map { " Last week\u{2019}s lead was \($0.rawValue)." } ?? ""))
        return out
    }
}
