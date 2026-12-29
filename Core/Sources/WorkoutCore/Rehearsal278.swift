import Foundation

/*
 * 2.78 (his pick, 29 December 2026): the dress rehearsal. One day already in his plan, best a race simulation, is
 * done like race day: same start, breakfast, kit, fuel and pace. Afterwards he says for each part Works, Change or
 * Not tried, and what he wants to change stands on the race page until he has done it. Pure rules: nothing here
 * reads the shelf, and nothing changes the plan.
 *
 * Shelf keys, under the race's own day, one small entry each, so two devices never overwrite each other's parts:
 *   race/<race day>/rehearsal            -> Rehearsal          the day he chose
 *   race/<race day>/rehearsal/<part>     -> RehearsalAnswer    what he said about one part
 */
public enum RehearsalKeys {
    public static func pick(_ raceDay: String) -> String { "race/\(raceDay)/rehearsal" }
    public static func answer(_ raceDay: String, _ part: RehearsalPart) -> String { "race/\(raceDay)/rehearsal/\(part.rawValue)" }
}

public struct Rehearsal: Codable, Equatable, Sendable {
    /* Answers belong to one rehearsal. Made from its session and day, so two devices choosing the same day agree. */
    public var id: String
    public var day: String
    /* The session it hangs on, so a moved session takes the rehearsal with it. */
    public var key: String
    public var title: String
    /* "07:30"; empty = as the race. */
    public var start: String

    public init(id: String? = nil, day: String, key: String = "", title: String = "", start: String = "") {
        self.id = id ?? key + "@" + day; self.day = day; self.key = key; self.title = title; self.start = start
    }

    private enum Key: String, CodingKey { case id, day, key, title, start }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        day = (try? c.decodeIfPresent(String.self, forKey: .day)) ?? ""
        key = (try? c.decodeIfPresent(String.self, forKey: .key)) ?? ""
        title = (try? c.decodeIfPresent(String.self, forKey: .title)) ?? ""
        start = (try? c.decodeIfPresent(String.self, forKey: .start)) ?? ""
    }
}

public enum RehearsalPart: String, CaseIterable, Codable, Sendable, Identifiable {
    case breakfast, kit, swim, changeovers, bike, fuel, run
    public var id: String { rawValue }

    public var word: String {
        switch self {
        case .breakfast: return "Breakfast"
        case .kit: return "Kit"
        case .swim: return "Swim"
        case .changeovers: return "Changeovers"
        case .bike: return "Bike"
        case .fuel: return "Food and drink on the way"
        case .run: return "Run"
        }
    }
}

public struct RehearsalAnswer: Codable, Equatable, Sendable {
    public enum Verdict: String, Codable, CaseIterable, Sendable {
        case works, change, notTried
        public var word: String {
            switch self {
            case .works: return "Works"
            case .change: return "Change"
            case .notTried: return "Not tried"
            }
        }
    }
    /* The rehearsal it was said about. */
    public var rehearsal: String
    public var verdict: Verdict
    public var note: String
    /* A change he has made since. */
    public var done: Bool
    /* What an earlier rehearsal still asked to change, when this one did not try the part. */
    public var waiting: String?

    public init(rehearsal: String, verdict: Verdict, note: String = "", done: Bool = false, waiting: String? = nil) {
        self.rehearsal = rehearsal; self.verdict = verdict; self.note = note; self.done = done; self.waiting = waiting
    }

    /* What to change, in his words; nil when there is nothing to change. */
    public var change: String? {
        switch verdict {
        case .change: return note
        case .notTried: return waiting
        case .works: return nil
        }
    }

    private enum Key: String, CodingKey { case rehearsal, verdict, note, done, waiting }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        rehearsal = (try? c.decodeIfPresent(String.self, forKey: .rehearsal)) ?? ""
        verdict = (try? c.decodeIfPresent(Verdict.self, forKey: .verdict)) ?? .notTried
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        done = (try? c.decodeIfPresent(Bool.self, forKey: .done)) ?? false
        waiting = try? c.decodeIfPresent(String.self, forKey: .waiting)
    }
}

public enum RehearsalRules {
    /* A day he can choose. */
    public struct Candidate: Equatable, Identifiable, Sendable {
        public let day: String
        public let key: String
        public let title: String
        /* Every session of that day, short. */
        public let words: String
        public let isSimulation: Bool
        public let daysToRace: Int
        public var id: String { day }

        public init(day: String, key: String, title: String, words: String, isSimulation: Bool, daysToRace: Int) {
            self.day = day; self.key = key; self.title = title; self.words = words
            self.isSimulation = isSimulation; self.daysToRace = daysToRace
        }
    }

    /* Closer than this there is no time left to change anything and recover. */
    public static let nearest = 14
    /* Further away than this only a race simulation is offered. */
    public static let furthest = 84
    /* About four weeks before the race suits best. */
    static let best = 28
    static let longMinutes = 120.0
    static let most = 8

    private static func open(_ w: Workout) -> Bool {
        !w.logged && !w.missed && w.pending == nil && w.results.isEmpty && !["rest", "race"].contains(w.discipline.id)
    }

    /*
     * The days that suit: the plan's race simulations (by a session's name, or the longest day of a week the plan
     * calls a simulation). Without any, the long days (a brick, or two hours and more) from twelve to two weeks
     * before the race, the latest eight. Soonest first.
     */
    public static func candidates(_ sessions: [Workout], weeks: [PlanWeek], raceDay: String, today: String, mapping: Mapping) -> [Candidate] {
        guard parseDayKey(raceDay) != nil else { return [] }
        let byDay = Dictionary(grouping: sessions.filter { open($0) && $0.dayKey >= today && $0.dayKey < raceDay }, by: \.dayKey)
        func minutes(_ day: String) -> Double {
            (byDay[day] ?? []).filter { ["swim", "bike", "run", "brick"].contains($0.discipline.id) }
                .reduce(0) { $0 + (Plan.plannedSeconds($1, mapping) ?? 0) / 60 }
        }
        func make(_ day: String, sim: Bool) -> Candidate? {
            guard let list = byDay[day], !list.isEmpty else { return nil }
            let main = list.first(where: Glance.isSim)
                ?? list.max { (Plan.plannedSeconds($0, mapping) ?? 0) < (Plan.plannedSeconds($1, mapping) ?? 0) } ?? list[0]
            let left = Stats.daysBetween(day, raceDay)
            return left >= nearest ? Candidate(day: day, key: main.key, title: main.title,
                                               words: list.map { ShortName273.short($0.title) }.joined(separator: " \u{00B7} "),
                                               isSimulation: sim, daysToRace: left) : nil
        }
        var sims = Set(byDay.filter { $0.value.contains(where: Glance.isSim) }.keys)
        for w in weeks where RuleBook.tag(of: w, raceWeek: -1) == .sim {
            let monday = PlanView.weekStart(w.monday)
            // A simulation named in that week, done or not, is the simulation.
            if sessions.contains(where: { PlanView.weekStart($0.dayKey) == monday && Glance.isSim($0) }) { continue }
            // The week's longest day, done or not: once that is done, a short day after it is no simulation.
            var long: [String: Double] = [:]
            for s in sessions where PlanView.weekStart(s.dayKey) == monday && ["swim", "bike", "run", "brick"].contains(s.discipline.id) {
                long[s.dayKey, default: 0] += Plan.plannedSeconds(s, mapping) ?? 0
            }
            if let day = long.keys.sorted().max(by: { long[$0]! < long[$1]! }), minutes(day) > 0 { sims.insert(day) }
        }
        let named = sims.sorted().compactMap { make($0, sim: true) }
        if !named.isEmpty { return named }
        let long = byDay.keys.filter { d in
            let left = Stats.daysBetween(d, raceDay)
            return left <= furthest && (minutes(d) >= longMinutes || (byDay[d] ?? []).contains { $0.discipline.id == "brick" })
        }
        return Array(long.sorted().compactMap { make($0, sim: false) }.suffix(most))
    }

    /* The one that suits best: nearest to four weeks before the race. */
    public static func suggested(_ list: [Candidate]) -> Candidate? {
        list.min { abs($0.daysToRace - best) < abs($1.daysToRace - best) }
    }

    /* "9 weeks before your race". */
    public static func distanceWords(_ days: Int) -> String {
        if days < 14 { return days == 1 ? "the day before your race" : "\(days) days before your race" }
        return "\(Int((Double(days) / 7).rounded())) weeks before your race"
    }

    /* Where the rehearsal stands now: with its session, if that was moved; else on the day he chose. */
    public static func day(_ r: Rehearsal, sessions: [Workout]) -> String {
        if let s = session(r, in: sessions) { return s.dayKey }
        return r.day
    }

    public static func session(_ r: Rehearsal, in sessions: [Workout]) -> Workout? {
        guard !r.key.isEmpty else { return nil }
        return sessions.first { $0.key == r.key && $0.title == r.title }
    }

    public enum Phase: Equatable, Sendable { case ahead(Int), today, after(Int) }

    public static func phase(day: String, today: String) -> Phase {
        let n = Stats.daysBetween(today, day)
        return n > 0 ? .ahead(n) : (n == 0 ? .today : .after(-n))
    }

    public static func phaseWords(_ p: Phase) -> String {
        switch p {
        case .ahead(1): return "Tomorrow"
        case .ahead(let n): return n < 14 ? "In \(n) days" : "In \(n / 7) weeks"
        case .today: return "Today"
        case .after(1): return "Yesterday"
        case .after(let n): return "\(n) days ago"
        }
    }

    /* On Today: the day before, the day, and for a week after until every part has its answer. Never when it was missed. */
    public static func isOnToday(_ p: Phase, answered: Int, missed: Bool) -> Bool {
        if missed { return false }
        switch p {
        case .ahead(let n): return n == 1
        case .today: return answered < RehearsalPart.allCases.count
        case .after(let n): return n <= 7 && answered < RehearsalPart.allCases.count
        }
    }

    /* The morning, worked back from the start with race morning's own times; the way to the race is left out. */
    public static func morning(start: String) -> [RaceWeek.MorningStep] {
        let s = ClockText.minutes(start) ?? ClockText.minutes(RaceWeek.defaultStart) ?? 480
        return Array(RaceWeek.morning(start: start).prefix(2)) + [
            RaceWeek.MorningStep(clock: ClockText.text(s - 45), text: "Kit on, bike and bottles ready"),
            RaceWeek.MorningStep(clock: ClockText.text(s), text: "Start"),
        ]
    }

    /* What race day asks of a part, in his own words from the race page; empty when he has typed nothing. */
    public static func plan(_ part: RehearsalPart, pacing p: RacePacing, fuel: RaceFuel, kit: RaceChecklist) -> [String] {
        func rows(_ legs: [RaceFuelLeg]) -> [String] {
            legs.flatMap { leg in
                fuel.rows.filter { $0.leg == leg }.map { r in
                    let what = r.what.isEmpty ? "\(r.carbs) g" : r.what
                    let at = legs.count > 1 ? leg.word + ": " : ""
                    return at + what + (r.when.isEmpty ? "" : ", " + r.when)
                }
            }
        }
        func leg(_ l: RaceLeg) -> [String] {
            var out: [String] = []
            if !p.note(l).isEmpty { out.append(p.note(l)) }
            if let s = p.seconds(l) { out.append("On race day " + RacePacing.words(s, changeOver: false)) }
            return out
        }
        switch part {
        case .breakfast: return rows([.before])
        case .fuel: return rows([.bike, .run])
        case .kit: return kit.items.isEmpty ? [] : [kit.ordered.filter { $0.group != .after }.map(\.name).filter { !$0.isEmpty }.joined(separator: ", ")].filter { !$0.isEmpty }
        case .swim: return leg(.swim)
        case .bike: return leg(.bike)
        case .run: return leg(.run)
        case .changeovers:
            let t = [RaceLeg.t1, .t2].compactMap { l in p.seconds(l).map { l.word + " " + RacePacing.words($0, changeOver: true) } }
            return t.isEmpty ? [] : [t.joined(separator: " \u{00B7} ")]
        }
    }

    /*
     * A tap on Works, Change or Not tried. In the same rehearsal his words stay. In a new one, an earlier change he has
     * not made yet is never lost: Change starts from its words, Not tried keeps it waiting; only Works settles it.
     */
    public static func answer(_ verdict: RehearsalAnswer.Verdict, in rehearsal: String, over old: RehearsalAnswer?) -> RehearsalAnswer {
        if var mine = old, mine.rehearsal == rehearsal {
            if mine.verdict != verdict { mine.verdict = verdict; mine.done = false }
            if verdict == .change, mine.note.isEmpty { mine.note = mine.waiting ?? "" }
            return mine
        }
        let open = old.flatMap { $0.done ? nil : $0.change }
        return RehearsalAnswer(rehearsal: rehearsal, verdict: verdict, note: verdict == .change ? open ?? "" : "", waiting: open)
    }

    /* What is still to change, and what he has changed, in the day's order; from any rehearsal for this race. */
    public static func changes(_ answers: [RehearsalPart: RehearsalAnswer]) -> [(part: RehearsalPart, answer: RehearsalAnswer)] {
        RehearsalPart.allCases.compactMap { p in
            guard let a = answers[p], a.change != nil else { return nil }
            return (p, a)
        }
    }

    /* Parts answered about this very rehearsal. */
    public static func answered(_ answers: [RehearsalPart: RehearsalAnswer], of r: Rehearsal) -> Int {
        answers.values.filter { $0.rehearsal == r.id }.count
    }
}
