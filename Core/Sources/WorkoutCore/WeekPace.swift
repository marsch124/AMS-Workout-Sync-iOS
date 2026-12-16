import Foundation

/*
 * The words under the This week bar (2.29, his pick 1): the share of the
 * planned time recorded, and where that stands against the plan by today.
 * Within five minutes either way counts as on track.
 */
public enum WeekPace {
    public static func share(done: Double, planned: Double) -> String {
        guard planned > 0 else { return "" }
        return "\(Int((min(max(done / planned, 0), 9.99) * 100).rounded())) %"
    }

    public static func words(done: Double, dueByToday: Double) -> String {
        let gap = done - dueByToday
        if abs(gap) < 300 { return "on track" }
        return gap < 0 ? "\(duration(-gap)) less than planned" : "\(duration(gap)) more than planned"
    }

    // MARK: 2.49 — a session still due today is not owed yet

    /* One planned session of the week, as the pace rule reads it. */
    public struct Session: Equatable, Sendable {
        public var day: String
        public var seconds: Double
        /* Recorded: done, or marked missed. */
        public var settled: Bool
        public init(day: String, seconds: Double, settled: Bool) { self.day = day; self.seconds = seconds; self.settled = settled }
    }

    /*
     * What the plan expects recorded by NOW (2.49). Every session of the days before today counts.
     * A session planned for today counts only once it is recorded (done or missed); until then it
     * is "planned today", not owed — so the card never says "behind" in the morning for a session
     * he has not had the chance to do. From tomorrow it counts like any past day.
     * Rest days of an illness are never owed (2.48).
     */
    public static func due(_ sessions: [Session], today: String, restDays: Set<String> = []) -> (due: Double, openToday: Double) {
        var due = 0.0, open = 0.0
        for s in sessions where !restDays.contains(s.day) {
            if s.day < today || (s.day == today && s.settled) { due += s.seconds }
            else if s.day == today { open += s.seconds }
        }
        return (due, open)
    }

    /* The small line under the pace words while something planned for today is not recorded yet: "1h planned today". */
    public static func todayWords(openToday: Double) -> String? {
        openToday >= 60 ? "\(duration(openToday)) planned today" : nil
    }

    /* Whether the pace words say "behind": then the card adds what happens next. */
    public static func isBehind(done: Double, dueByToday: Double) -> Bool { done - dueByToday <= -300 }
    /* 2.51: the week card's Next: line only from 30 minutes behind — a few minutes short needs no advice. */
    public static let nextLineFrom: Double = 1800
    public static func showsNextLine(done: Double, dueByToday: Double) -> Bool { done - dueByToday <= -nextLineFrom }

    /* "1h 15m", "30m", "2h" — the card's own way of writing a length. */
    public static func duration(_ seconds: Double) -> String {
        let m = Int((seconds / 60).rounded())
        let h = m / 60, r = m % 60
        if h == 0 { return "\(r)m" }
        return r == 0 ? "\(h)h" : "\(h)h \(r)m"
    }
}
