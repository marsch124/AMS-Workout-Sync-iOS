import Foundation

/*
 * At a glance (2.25, his pick 30 Nov 2026): the whole season on one page, the
 * way his plan workbook's Overview, Progress and Tests tabs showed it. Every
 * figure here is counted from the plan as it is now; nothing is stored and
 * nothing is written.
 */
public enum Glance {

    /* The sports the bars are split into, bottom to top, and the colour id each takes. */
    public static let sportOrder = ["swim", "bike", "run", "strength", "other"]

    public static func sportGroup(_ id: String) -> String {
        switch id {
        case "swim": return "swim"
        case "bike", "brick": return "bike"
        case "run": return "run"
        case "strength": return "strength"
        default: return "other"
        }
    }

    public struct WeekIn: Equatable {
        public let number: Int
        public let monday: String
        public let phaseIndex: Int
        public let isEasy: Bool
        public let isTest: Bool
        public init(number: Int, monday: String, phaseIndex: Int, isEasy: Bool, isTest: Bool) {
            self.number = number; self.monday = monday; self.phaseIndex = phaseIndex; self.isEasy = isEasy; self.isTest = isTest
        }
    }

    public struct Week: Identifiable, Equatable {
        public var id: Int { number }
        public let number: Int
        public let monday: String
        public let phaseIndex: Int
        public let isEasy: Bool
        public let isTest: Bool
        public let hasSim: Bool
        public let hasRace: Bool
        public let planned: Double            // seconds
        public let done: [String: Double]     // seconds by sport group
        public var doneAll: Double { done.values.reduce(0, +) }
        public func isNow(_ today: String) -> Bool { today >= monday && today <= addDays(monday, 6) }
    }

    /* A race simulation: a session whose title names one ("Race sim 1", "RACE SIMULATION"). */
    public static func isSim(_ w: Workout) -> Bool {
        let t = w.title.lowercased()
        return t.contains("race sim") || t.contains("simulation") || t.hasPrefix("sim ") || t.contains(" sim ")
    }

    public static func weeks(_ plan: [Workout], _ mapping: Mapping, weeks: [WeekIn]) -> [Week] {
        var planned: [String: Double] = [:], done: [String: [String: Double]] = [:]
        var sims = Set<String>(), races = Set<String>()
        for w in plan where w.discipline.id != "rest" {
            let monday = weekStart(w.dayKey)
            planned[monday, default: 0] += Plan.plannedSeconds(w, mapping) ?? 0
            if w.logged && !w.missed {
                let s = Stats.actualSeconds(w, mapping) ?? Plan.plannedSeconds(w, mapping) ?? 0
                done[monday, default: [:]][sportGroup(w.discipline.id), default: 0] += s
            }
            if isSim(w) { sims.insert(monday) }
            if w.discipline.id == "race" { races.insert(monday) }
        }
        return weeks.map { x in
            Week(number: x.number, monday: x.monday, phaseIndex: x.phaseIndex, isEasy: x.isEasy, isTest: x.isTest,
                 hasSim: sims.contains(x.monday), hasRace: races.contains(x.monday),
                 planned: planned[x.monday] ?? 0, done: done[x.monday] ?? [:])
        }
    }

    // MARK: the tiles

    public struct Keys: Equatable {
        public let done: Int, due: Int, missed: Int
    }

    /* ★ sessions before today: done, due, and missed (marked missed or never answered). */
    public static func keys(_ plan: [Workout], today: String) -> Keys {
        let due = plan.filter { $0.isKey && $0.discipline.id != "rest" && $0.dayKey < today }
        let done = due.filter { $0.logged && !$0.missed }.count
        return Keys(done: done, due: due.count, missed: due.count - done)
    }

    public struct ExtrasSum: Equatable {
        public let count: Int, seconds: Double, training: Int
    }

    public static func extras(_ list: [ExtraRecord], from: String, to: String) -> ExtrasSum {
        let inside = list.filter { $0.date >= from && $0.date <= to }
        return ExtrasSum(count: inside.count, seconds: inside.reduce(0) { $0 + ($1.minutes ?? 0) * 60 },
                         training: inside.filter(\.isTraining).count)
    }

    // MARK: how the plan is built

    public struct Built: Equatable {
        public var restDay: String?          // "Friday"
        public var swims: String?            // "1 a week"
        public var strength: String?         // "2 a week" or "1–2 a week"
        public var rhythm: String?           // "3 weeks build : 1 easy"
        public var loadHours: Double?        // average planned hours of a load week
        public var topHours: Double?         // the biggest week
    }

    public static func built(_ plan: [Workout], weeks: [Week]) -> Built {
        var b = Built()
        // The weekday that holds the most rest days.
        // Counted from a Monday by day keys, so no time zone can move a day.
        var restCount = [Int: Int]()
        for w in plan where w.discipline.id == "rest" {
            let i = ((Stats.daysBetween("2024-01-01", w.dayKey) % 7) + 7) % 7
            restCount[i, default: 0] += 1
        }
        if let best = restCount.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) }), best.value >= 3 {
            let names = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
            b.restDay = names[best.key]
        }
        // Swims and strength in a load week: the usual count, or its range.
        let load = Set(weeks.filter { !$0.isEasy && !$0.hasRace }.map(\.monday))
        func perWeek(_ sport: String) -> String? {
            var n = [String: Int]()
            for m in load { n[m] = 0 }
            for w in plan where w.discipline.id == sport {
                let m = weekStart(w.dayKey)
                if load.contains(m) { n[m, default: 0] += 1 }
            }
            let counts = n.values.filter { $0 > 0 }
            guard !counts.isEmpty else { return nil }
            var tally = [Int: Int]()
            for c in counts { tally[c, default: 0] += 1 }
            let common = tally.filter { $0.value * 5 >= counts.count }.map(\.key).sorted()
            guard let lo = common.first, let hi = common.last else { return nil }
            return lo == hi ? "\(lo) a week" : "\(lo)\u{2013}\(hi) a week"
        }
        b.swims = perWeek("swim")
        b.strength = perWeek("strength")
        // Rhythm: the usual number of weeks between two easy weeks.
        let easyAt = weeks.enumerated().filter { $0.element.isEasy }.map(\.offset)
        if easyAt.count >= 2 {
            var gaps = [Int: Int]()
            for (a, c) in zip(easyAt, easyAt.dropFirst()) where c - a >= 2 { gaps[c - a - 1, default: 0] += 1 }
            if let g = gaps.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) })?.key {
                b.rhythm = "\(g) weeks build : 1 easy"
            }
        }
        let loadHours = weeks.filter { !$0.isEasy && !$0.hasRace && $0.planned > 0 }.map { $0.planned / 3600 }
        if !loadHours.isEmpty { b.loadHours = loadHours.reduce(0, +) / Double(loadHours.count) }
        b.topHours = weeks.map { $0.planned / 3600 }.max().flatMap { $0 > 0 ? $0 : nil }
        return b
    }

    // MARK: where the hours went

    public struct Share: Identifiable, Equatable {
        public var id: String { sport }
        public let sport: String
        public let done: Double        // seconds
        public let donePart: Double    // 0…1 of all done
        public let planPart: Double    // 0…1 of all planned to date
    }

    /* Done time per sport against the plan's own mix, both up to today. */
    public static func shares(_ plan: [Workout], _ mapping: Mapping, today: String) -> [Share] {
        var done = [String: Double](), planned = [String: Double]()
        for w in plan where w.discipline.id != "rest" && w.dayKey < today {
            let g = sportGroup(w.discipline.id)
            planned[g, default: 0] += Plan.plannedSeconds(w, mapping) ?? 0
            if w.logged && !w.missed {
                done[g, default: 0] += Stats.actualSeconds(w, mapping) ?? Plan.plannedSeconds(w, mapping) ?? 0
            }
        }
        let allDone = done.values.reduce(0, +), allPlanned = planned.values.reduce(0, +)
        return sportOrder.compactMap { s in
            let d = done[s] ?? 0, p = planned[s] ?? 0
            guard d > 0 || p > 0 else { return nil }
            return Share(sport: s, done: d, donePart: allDone > 0 ? d / allDone : 0, planPart: allPlanned > 0 ? p / allPlanned : 0)
        }
    }

    // MARK: the rules (from the workbook's Adjustment Guide: the same for every plan)

    public static func rules(restDay: String?) -> [(title: String, line: String)] {
        [("Protect \u{2605}", "the long ride, the long run, bricks, the hard bike session and both race simulations"),
         ("Drop first", "an easy run, a second strength session, sessions in an easy week"),
         ("Missed a day", "skip it and carry on where the calendar is \u{2014} never stack it on later"),
         ("Back from illness", "rest until you have felt well for 2 full days; then half the minutes and all easy, then three quarters"),
         ("Warning signs", "resting pulse 5 up for 3 days, heavy legs for 4: take an extra rest day"),
         ("Never shrinks", "the taper, the easy weeks, the race simulations" + (restDay.map { ", the \($0) rest" } ?? ""))]
    }

    // MARK: small helpers

    public static func weekStart(_ day: String) -> String { PlanView.weekStart(day) }

    public static func addDays(_ day: String, _ n: Int) -> String { PlanView.addDays(day, n) }

    /* "48h 36m", "0m". */
    public static func hours(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        if m < 60 { return "\(m)m" }
        return String(format: "%dh %02dm", m / 60, m % 60)
    }
}
