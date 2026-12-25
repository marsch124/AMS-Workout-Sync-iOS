import Foundation

/*
 * 2.53 (E1): "an understanding of what training phase we are in".
 *
 * The pure part of Today's phase line and of the Phases page: the phases of the
 * plan in order (each run of weeks with the same phase name), where today is,
 * what kind of week it is, and the words. Everything is read from the plan's own
 * weeks: their phase names ("Base 2 \u{2014} Aerobic Development"), their tags
 * (easy week, test week) and their planned time.
 *
 * No coaching claim is made up here. What a phase is for comes from the words
 * the app already uses for a block (`BlockIntro.text`), and only for a phase
 * whose name the app knows (Base, Build, Peak, Taper, Race, Post). For any other
 * name the page says only what the plan itself holds: weeks, easy and test
 * weeks, and the time planned.
 */

/* Words for a length of time, used by the season lane: "48 min", "1h 03m". */
public enum Words253 {
    public static func length(_ seconds: Double) -> String {
        let m = max(0, Int((seconds / 60).rounded()))
        if m < 60 { return "\(m) min" }
        return "\(m / 60)h " + String(format: "%02dm", m % 60)
    }

    /* "9\u{2013}15 Nov", "30 Nov \u{2013} 6 Dec": a week by its Monday. */
    public static func weekDates(monday: String) -> String {
        range(monday, PlanView.addDays(monday, 6))
    }

    /* "2\u{2013}23 Dec", "30 Nov \u{2013} 6 Dec", "28 Dec 2026 \u{2013} 3 Jan 2027". */
    public static func range(_ first: String, _ last: String) -> String {
        guard let a = parts(first), let b = parts(last) else { return first + " \u{2013} " + last }
        if a.year != b.year { return "\(a.day) \(a.month) \(a.year) \u{2013} \(b.day) \(b.month) \(b.year)" }
        if a.month == b.month { return "\(a.day)\u{2013}\(b.day) \(b.month)" }
        return "\(a.day) \(a.month) \u{2013} \(b.day) \(b.month)"
    }

    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    static func parts(_ key: String) -> (day: Int, month: String, year: Int)? {
        guard let d = parseDayKey(key) else { return nil }
        let c = utc.dateComponents([.year, .month, .day], from: d)
        guard let y = c.year, let m = c.month, let day = c.day, (1...12).contains(m) else { return nil }
        return (day, months[m - 1], y)
    }

    /* "1 week", "3 weeks". */
    public static func count(_ n: Int, _ one: String, _ many: String? = nil) -> String {
        "\(n) " + (n == 1 ? one : (many ?? one + "s"))
    }
}

/* One plan week as the phases need it. */
public struct PhaseWeek253: Equatable, Sendable {
    public let number: Int
    public let monday: String
    public let phase: String
    public let isEasy: Bool
    public let isTest: Bool
    public let plannedSeconds: Double

    public init(number: Int, monday: String, phase: String, isEasy: Bool = false, isTest: Bool = false, plannedSeconds: Double = 0) {
        self.number = number; self.monday = monday; self.phase = phase
        self.isEasy = isEasy; self.isTest = isTest; self.plannedSeconds = plannedSeconds
    }
}

/* One phase: a run of weeks with the same name. */
public struct PhaseSpan253: Equatable, Sendable, Identifiable {
    public var id: Int { index }
    public let index: Int
    /* The plan's own name, whole. */
    public let name: String
    /* "Base 2". */
    public let short: String
    /* "Aerobic development": what the plan's name says after its dash; empty when it says nothing more. */
    public let about: String
    /* The kind the app knows; nil for a name it does not. */
    public let kind: BlockKind?
    public let first: String
    public let last: String
    public let weeks: Int
    public let easyWeeks: Int
    public let testWeeks: Int
    public let plannedSeconds: Double
    /* The planned time of an ordinary week of this phase (its easy weeks left out); nil when nothing is planned. */
    public let usualWeekSeconds: Double?
    public let holdsRace: Bool
}

public enum WeekKind253: String, Sendable {
    case normal, easy, test, race
}

/*
 * A break or a way back that is running. Lane `back` owns that state; this lane
 * only reads it, so Today's line never says "easy week" over a rest.
 */
public enum PhasePause253: Equatable, Sendable {
    case ill
    case wayBack
    /* A named break that is not an illness: "away", "on a break". */
    case other(String)
}

/* Where today is in the plan. */
public struct PhaseNow253: Equatable, Sendable {
    public let phases: [PhaseSpan253]
    /* The phase today is in; nil before the plan starts, after it ends, or when the week has no phase name. */
    public let phase: PhaseSpan253?
    /* The place of today's week in the plan, counted from 1; nil outside the plan. */
    public let weekNumber: Int?
    public let weekCount: Int
    /* The place of today's week in its phase, counted from 1. */
    public let weekInPhase: Int?
    public let weekKind: WeekKind253
    public let daysToRace: Int?
    public let next: PhaseSpan253?
    /* The plan's first day, when today is before it. */
    public let startsOn: String?
}

public enum Phases253 {

    /* "Base 2 \u{2014} Aerobic Development" gives "Aerobic development"; a name with nothing after its dash gives "". */
    public static func about(_ phase: String) -> String {
        let t = phase.trimmingCharacters(in: .whitespaces)
        var rest = ""
        for cut in [" \u{2014} ", " \u{2013} ", " - ", ": "] {
            if let r = t.range(of: cut), t.distance(from: t.startIndex, to: r.lowerBound) >= 2 {
                rest = String(t[r.upperBound...]); break
            }
        }
        if rest.isEmpty, let open = t.range(of: " ("), t.hasSuffix(")"), t.distance(from: t.startIndex, to: open.lowerBound) >= 2 {
            rest = String(t[open.upperBound...].dropLast())
        }
        return sentenceCase(rest.trimmingCharacters(in: .whitespaces))
    }

    /* "Aerobic Development" reads "Aerobic development"; a word with a figure or in capitals ("VO2", "FTP") is left as it is. */
    static func sentenceCase(_ s: String) -> String {
        let words = s.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard !words.isEmpty else { return "" }
        return words.enumerated().map { i, w in
            let keeps = w.contains(where: \.isNumber) || (w.count >= 2 && w == w.uppercased() && w.contains(where: \.isLetter))
            if keeps { return w }
            return i == 0 ? w.prefix(1).uppercased() + w.dropFirst().lowercased() : w.lowercased()
        }.joined(separator: " ")
    }

    /* The phases of the plan in order. Weeks without a phase name belong to none. */
    public static func spans(weeks: [PhaseWeek253], raceDay: String?) -> [PhaseSpan253] {
        let sorted = weeks.sorted { $0.monday < $1.monday }
        var runs: [(name: String, weeks: [PhaseWeek253])] = []
        var previous: String?
        for w in sorted {
            let name = w.phase.trimmingCharacters(in: .whitespaces)
            defer { previous = name }
            if name.isEmpty { continue }
            if name == previous, !runs.isEmpty { runs[runs.count - 1].weeks.append(w) } else { runs.append((name, [w])) }
        }
        return runs.enumerated().map { i, run in
            let first = run.weeks[0].monday
            let last = PlanView.addDays(run.weeks[run.weeks.count - 1].monday, 6)
            let ordinary = run.weeks.filter { !$0.isEasy && $0.plannedSeconds > 0 }
            let usual = ordinary.isEmpty ? nil : ordinary.reduce(0) { $0 + $1.plannedSeconds } / Double(ordinary.count)
            return PhaseSpan253(index: i, name: run.name, short: BlockIntro.shortName(run.name), about: about(run.name),
                                kind: BlockIntro.kind(ofPhase: run.name), first: first, last: last, weeks: run.weeks.count,
                                easyWeeks: run.weeks.filter { $0.isEasy && !$0.isTest }.count,
                                testWeeks: run.weeks.filter(\.isTest).count,
                                plannedSeconds: run.weeks.reduce(0) { $0 + $1.plannedSeconds },
                                usualWeekSeconds: usual,
                                holdsRace: raceDay.map { $0 >= first && $0 <= last } ?? false)
        }
    }

    public static func now(weeks: [PhaseWeek253], raceDay: String?, today: String) -> PhaseNow253 {
        let sorted = weeks.sorted { $0.monday < $1.monday }
        let all = spans(weeks: sorted, raceDay: raceDay)
        let monday = PlanView.weekStart(today)
        let place = sorted.firstIndex { $0.monday == monday }
        let week = place.map { sorted[$0] }
        let phase = all.first { today >= $0.first && today <= $0.last }
        var kind = WeekKind253.normal
        if let raceDay, raceDay >= monday, raceDay <= PlanView.addDays(monday, 6), raceDay >= today { kind = .race }
        else if week?.isTest == true { kind = .test }
        else if week?.isEasy == true { kind = .easy }
        let inPhase = phase.map { Stats.daysBetween($0.first, monday) / 7 + 1 }
        let after = phase?.last ?? today
        let next = all.first { $0.first > after }
        let days = raceDay.map { Stats.daysBetween(today, $0) }
        let startsOn = sorted.first.flatMap { $0.monday > today ? $0.monday : nil }
        // "week 14 of 28": the season runs to the race week, as Progress counts it; weeks the plan holds after the race are not in the count.
        let toRace = raceDay.map { r in sorted.filter { $0.monday <= r }.count } ?? sorted.count
        // After the race week the plan's own count stands (before: "week 29 of 29", then "week 30 of 30").
        let count = toRace == 0 || (place ?? -1) + 1 > toRace ? sorted.count : toRace
        return PhaseNow253(phases: all, phase: phase, weekNumber: place.map { $0 + 1 }, weekCount: count,
                           weekInPhase: inPhase, weekKind: kind, daysToRace: days.flatMap { $0 >= 0 ? $0 : nil },
                           next: next, startsOn: startsOn)
    }

    // MARK: words

    /* The kind of week, or what stands in its place while he rests or comes back. */
    public static func weekWords(_ kind: WeekKind253, pause: PhasePause253? = nil) -> String {
        switch pause {
        case .ill: return "resting while ill"
        case .wayBack: return "on your way back"
        case .other(let words): return words
        case nil: break
        }
        switch kind {
        case .normal: return "normal week"
        case .easy: return "easy week"
        case .test: return "test week"
        case .race: return "race week"
        }
    }

    /* "race in 29 weeks" (the same count of weeks as Progress), "race in 5 days", "race tomorrow", "race today". */
    public static func raceWords(daysToRace: Int?) -> String? {
        guard let d = daysToRace, d >= 0 else { return nil }
        if d == 0 { return "race today" }
        if d == 1 { return "race tomorrow" }
        if d <= 14 { return "race in \(d) days" }
        return "race in \((d + 6) / 7) weeks"
    }

    /*
     * Today's one line: "Base 2 \u{00B7} Aerobic development \u{00B7} easy week \u{00B7} race in 29 weeks".
     * Nil when the plan has nothing to say (no weeks, no phase names and no race).
     */
    public static func todayLine(_ now: PhaseNow253, pause: PhasePause253? = nil) -> String? {
        var parts: [String] = []
        if let p = now.phase {
            parts.append(p.short)
            if !p.about.isEmpty, p.about.lowercased() != p.short.lowercased() { parts.append(p.about) }
        } else if let start = now.startsOn {
            parts.append("Your plan starts " + SystemWords.dayWords(start))
        }
        if now.weekNumber != nil || pause != nil { parts.append(weekWords(now.weekKind, pause: pause)) }
        if let race = raceWords(daysToRace: now.daysToRace) { parts.append(race) }
        guard now.phase != nil || now.daysToRace != nil || now.startsOn != nil else { return nil }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    /*
     * 2.54: Today's phase card says what `todayLine` says, on two lines: the phase first
     * ("Base 2 \u{00B7} Aerobic development"), then the kind of week and the race
     * ("on your way back \u{00B7} race in 29 weeks"). Either may be nil; both nil when todayLine is.
     */
    public static func todayHead(_ now: PhaseNow253) -> String? {
        if let p = now.phase {
            return !p.about.isEmpty && p.about.lowercased() != p.short.lowercased() ? p.short + " \u{00B7} " + p.about : p.short
        }
        return now.startsOn.map { "Your plan starts " + SystemWords.dayWords($0) }
    }

    public static func todayRest(_ now: PhaseNow253, pause: PhasePause253? = nil) -> String? {
        guard todayLine(now, pause: pause) != nil else { return nil }
        var parts: [String] = []
        if now.weekNumber != nil || pause != nil { parts.append(weekWords(now.weekKind, pause: pause)) }
        if let race = raceWords(daysToRace: now.daysToRace) { parts.append(race) }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    /* Where this week stands in the season, 0 to 1 (the middle of the week), for the mark on the season's bar. Nil outside the plan. */
    public static func placeInSeason(_ now: PhaseNow253) -> Double? {
        guard let p = now.phase, let inPhase = now.weekInPhase else { return nil }
        let total = now.phases.reduce(0) { $0 + $1.weeks }
        guard total > 0 else { return nil }
        let before = Double(now.phases.prefix(p.index).reduce(0) { $0 + $1.weeks }) + Double(inPhase) - 0.5
        return min(max(before / Double(total), 0), 1)
    }

    /* "You are here \u{00B7} week 16 of 48". */
    public static func hereLine(_ now: PhaseNow253) -> String? {
        guard let n = now.weekNumber, now.weekCount > 0 else { return nil }
        return "You are here \u{00B7} week \(n) of \(now.weekCount)"
    }

    /* "Mon 28 Sep \u{2013} Sun 22 Nov \u{00B7} 8 weeks". */
    public static func datesLine(_ p: PhaseSpan253) -> String {
        SystemWords.dayWords(p.first) + " \u{2013} " + SystemWords.dayWords(p.last) + " \u{00B7} " + Words253.count(p.weeks, "week")
    }

    /* What the plan itself holds for a phase: "8 weeks, with 2 easy weeks and 1 test week." */
    public static func factsLine(_ p: PhaseSpan253) -> String {
        var special: [String] = []
        if p.easyWeeks > 0 { special.append(Words253.count(p.easyWeeks, "easy week")) }
        if p.testWeeks > 0 { special.append(Words253.count(p.testWeeks, "test week")) }
        let head = Words253.count(p.weeks, "week") + " in your plan"
        return special.isEmpty ? head + "." : head + ", with " + special.joined(separator: " and ") + "."
    }

    /*
     * What a phase builds, in two or three one-sentence lines. A phase the app
     * knows: what it is for and what feels different (the block intro's own
     * words), then the plan's facts. Any other name: the plan's facts only.
     */
    public static func builds(_ p: PhaseSpan253) -> [String] {
        var out: [String] = []
        if let kind = p.kind {
            let t = BlockIntro.text(kind)
            out.append(t.forIt)
            out.append(t.different)
        }
        out.append(factsLine(p))
        if p.kind == nil, let usual = p.usualWeekSeconds {
            out.append("A usual week holds about " + Words253.length(roundToFive(usual)) + ".")
        }
        return out
    }

    /* What this week is, in one sentence; nil for an ordinary week. */
    public static func weekLine(_ kind: WeekKind253) -> String? {
        switch kind {
        case .normal: return nil
        case .easy: return "This is an easy week: " + lowerFirst(BlockIntro.text(.easyWeek).forIt)
        case .test: return "This is a test week: the tests give your zones fresh numbers to work from."
        case .race: return "This is race week: " + lowerFirst(BlockIntro.text(.raceWeek).forIt)
        }
    }

    /*
     * What comes next and when: "Next: Base 3 \u{00B7} Build to volume starts Mon 28 Dec, in 4 days." and, when the
     * plan supports it, what changes: the next kind's own words, or (same kind) the usual week's planned time.
     */
    public static func nextLines(_ now: PhaseNow253, today: String) -> [String] {
        guard let next = now.next else {
            if now.phase != nil, now.daysToRace != nil { return ["This is the last phase before the race."] }
            return []
        }
        var name = next.short
        if !next.about.isEmpty, next.about.lowercased() != next.short.lowercased() { name += " \u{00B7} " + next.about }
        let days = Stats.daysBetween(today, next.first)
        let when: String
        if days <= 0 { when = "" }
        else if days == 1 { when = ", tomorrow" }
        else if days <= 13 { when = ", in \(days) days" }
        else { when = ", in \((days + 6) / 7) weeks" }
        var out = ["Next: " + name + " starts " + SystemWords.dayWords(next.first) + when + "."]
        if let kind = next.kind, kind != now.phase?.kind {
            out.append("What changes: " + lowerFirst(BlockIntro.text(kind).different))
        } else if let a = now.phase?.usualWeekSeconds, let b = next.usualWeekSeconds, abs(roundToFive(a) - roundToFive(b)) >= 600 {
            out.append("What changes: a usual week goes from about " + Words253.length(roundToFive(a))
                       + " to about " + Words253.length(roundToFive(b)) + ".")
        }
        return out
    }

    static func roundToFive(_ seconds: Double) -> Double { (seconds / 300).rounded() * 300 }

    static func lowerFirst(_ s: String) -> String { s.prefix(1).lowercased() + s.dropFirst() }
}
