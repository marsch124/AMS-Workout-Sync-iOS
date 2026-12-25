import Foundation

/*
 * 2.53 (E3): "My week, every Sunday". A recap of the week, made on the device
 * from the plan itself: no Claude, no network, nothing stored. It shows on
 * Today from Sunday 17:00 until Monday night, and every past week can be read
 * again under Progress (each is worked out again from the plan, so every device
 * says the same).
 *
 * It counts what was done and names what is next. It never counts what was not
 * done, and a break is named, not judged: "You were ill this week. Nothing to do."
 */

/* One plan session as the recap needs it. */
public struct RecapSession253: Equatable, Sendable {
    public var day: String
    /* The discipline id and its label ("run", "Run"). */
    public var sport: String
    public var label: String
    public var title: String
    public var plannedSeconds: Double
    /* Recorded and not marked missed. */
    public var done: Bool
    /* The time recorded; nil when it was marked done without one (the planned time then counts). */
    public var actualSeconds: Double?
    public var isKey: Bool

    public init(day: String, sport: String, label: String, title: String = "", plannedSeconds: Double = 0,
                done: Bool = false, actualSeconds: Double? = nil, isKey: Bool = false) {
        self.day = day; self.sport = sport; self.label = label; self.title = title
        self.plannedSeconds = plannedSeconds; self.done = done; self.actualSeconds = actualSeconds; self.isKey = isKey
    }

    var doneSeconds: Double { actualSeconds ?? plannedSeconds }
}

/* An extra workout that counts as training. */
public struct RecapExtra253: Equatable, Sendable {
    public var day: String
    public var seconds: Double
    public init(day: String, seconds: Double) { self.day = day; self.seconds = seconds }
}

public struct WeekRecap253: Equatable, Sendable, Identifiable {
    public var id: String { monday }
    public let monday: String
    /* "Your week \u{00B7} 9\u{2013}15 Nov". */
    public let title: String
    /* The look back, one sentence a line. */
    public let lines: [String]
    /* "Next week: 9 sessions; the main one is Saturday\u{2019}s long run."; nil when it is not said. */
    public let next: String?
    /* Sessions done in the week (extras not counted). */
    public let sessions: Int
    public let seconds: Double

    /* The whole recap as one text. */
    public var text: String { (lines + [next].compactMap { $0 }).joined(separator: " ") }
}

public enum WeekRecapRule253 {

    /* Shown from Sunday 17:00 until Monday night (the same window as the Coach's Sunday check-in). */
    public static func showing(now: Date, calendar: Calendar = .current) -> Bool {
        ClaudeReview.inWindow(now: now, calendar: calendar)
    }

    /* The Monday of the week looked back at: this week's on Sunday, last week's on Monday. */
    public static func week(today: String) -> String { ClaudeReview.week(today: today) }

    /*
     * The weeks that have a recap, newest first: every plan week that is over,
     * and the running week once its Sunday 17:00 has come.
     */
    public static func pastWeeks(firstDay: String, today: String, sundayEvening: Bool, limit: Int = 60) -> [String] {
        guard parseDayKey(firstDay) != nil, parseDayKey(today) != nil else { return [] }
        let first = PlanView.weekStart(firstDay)
        var monday = PlanView.weekStart(today)
        let isSunday = PlanView.addDays(monday, 6) == today
        if !(isSunday && sundayEvening) { monday = PlanView.addDays(monday, -7) }
        var out: [String] = []
        while monday >= first, out.count < limit {
            out.append(monday)
            monday = PlanView.addDays(monday, -7)
        }
        return out
    }

    /*
     * `breakDays`: the days of a named break (lane `back`); `breakWord`: what it
     * was, as it reads after "You were" ("ill", "away"); nil reads "on a break".
     * `resting`: a break is still running, so next week is not announced.
     * `biggestBefore`: the most time done in any earlier week, for "your biggest week so far".
     */
    public static func make(monday: String, sessions: [RecapSession253], extras: [RecapExtra253] = [],
                            feel: [String: Int] = [:], breakDays: Set<String> = [], breakWord: String? = nil,
                            resting: Bool = false, biggestBefore: Double? = nil) -> WeekRecap253 {
        let days = (0..<7).map { PlanView.addDays(monday, $0) }
        let inWeek = sessions.filter { days.contains($0.day) && $0.sport != "rest" }
        let done = inWeek.filter(\.done)
        let seconds = done.reduce(0) { $0 + $1.doneSeconds }
        let extra = extras.filter { days.contains($0.day) && $0.seconds > 0 }
        let offDays = days.filter { breakDays.contains($0) }
        let word = breakWord ?? "on a break"
        // Four days or more of a break: the week is the break's, and is not measured.
        let wholeBreak = offDays.count >= 4

        var lines: [String] = []
        var figures: [String] = []
        if !done.isEmpty {
            figures.append(Words253.count(done.count, "session"))
            figures.append(Words253.length(seconds))
            if let b = biggestBefore, b > 0, seconds > b, !wholeBreak { figures.append("your biggest week so far") }
            if done.count > 1, let longest = done.max(by: { $0.doneSeconds < $1.doneSeconds }) {
                figures.append("longest: " + longest.label.lowercased() + " " + Words253.length(longest.doneSeconds))
            }
        }
        if !extra.isEmpty {
            figures.append("plus " + Words253.count(extra.count, "extra workout") + " \u{00B7} "
                           + Words253.length(extra.reduce(0) { $0 + $1.seconds }))
        }
        let felt = feltWords(days: days, feel: feel)

        if wholeBreak {
            lines.append(offDays.count == 7 ? "You were \(word) this week." : "You were \(word) for \(offDays.count) days this week.")
            if figures.isEmpty { lines.append("Nothing to do.") } else { lines.append(figures.joined(separator: " \u{00B7} ") + ".") }
        } else if figures.isEmpty {
            var only = "No sessions recorded this week."
            if !offDays.isEmpty { only = Words253.count(offDays.count, "day") + " \(word)." }
            lines.append(only)
            if let felt { lines.append(felt.prefix(1).uppercased() + felt.dropFirst() + ".") }
            lines.append("Nothing to do.")
        } else {
            if !offDays.isEmpty { figures.append(Words253.count(offDays.count, "day") + " \(word)") }
            if let felt { figures.append(felt) }
            lines.append(figures.joined(separator: " \u{00B7} ") + ".")
        }

        let next = resting ? nil : nextWords(monday: PlanView.addDays(monday, 7), sessions: sessions)
        return WeekRecap253(monday: monday, title: "Your week \u{00B7} " + Words253.weekDates(monday: monday),
                            lines: lines, next: next, sessions: done.count, seconds: seconds)
    }

    /* "felt Good 4 mornings": the answer given most often that week (the better one when two tie); nil without answers. */
    static func feltWords(days: [String], feel: [String: Int]) -> String? {
        var counts: [Int: Int] = [:]
        for d in days { if let f = feel[d], Feel(rawValue: f) != nil { counts[f, default: 0] += 1 } }
        guard let top = counts.max(by: { ($0.value, $0.key) < ($1.value, $1.key) }), let f = Feel(rawValue: top.key) else { return nil }
        return "felt \(f.word) " + Words253.count(top.value, "morning")
    }

    /* "Next week: 9 sessions; the main one is Saturday\u{2019}s long run." */
    static func nextWords(monday: String, sessions: [RecapSession253]) -> String {
        let days = (0..<7).map { PlanView.addDays(monday, $0) }
        let coming = sessions.filter { days.contains($0.day) && $0.sport != "rest" }
        guard !coming.isEmpty else { return "Next week: nothing is planned." }
        var out = "Next week: " + Words253.count(coming.count, "session")
        // The main one: the race, else the longest ★ session, else the longest of all.
        let pool = coming.filter { $0.sport == "race" }.isEmpty
            ? (coming.filter(\.isKey).isEmpty ? coming : coming.filter(\.isKey))
            : coming.filter { $0.sport == "race" }
        if coming.count > 1, let main = pool.max(by: { ($0.plannedSeconds, $1.day) < ($1.plannedSeconds, $0.day) }) {
            out += "; the main one is " + SystemWords.weekdayName(main.day) + "\u{2019}s " + name(main)
        }
        return out + "."
    }

    /* "long run", "bike test", "race", "swim". */
    static func name(_ s: RecapSession253) -> String {
        let t = s.title.trimmingCharacters(in: .whitespaces).lowercased()
        if s.sport == "race" { return "race" }
        for long in ["long run", "long ride", "long bike"] where t.hasPrefix(long) || t.hasPrefix("reduced " + long) { return long.bikeWords }
        if t.hasPrefix("test") { return s.label.lowercased() + " test" }
        if t.hasPrefix("race sim") { return "race rehearsal" }
        if s.sport == "brick" || t.hasPrefix("brick") { return "brick" }
        return s.label.lowercased()
    }
}
