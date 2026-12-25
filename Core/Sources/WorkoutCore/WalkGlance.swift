import Foundation

/*
 * 2.52: the Training tile on AMS Walk Through's Board. One small file, `Documents/Glance/training.json`, in Walk
 * Through's iCloud container (contract: Walk Through's `GlanceFile`, Walk Through 0.6). All pure: the file's content
 * from today's note, the minutes trained per day and whether "How do you feel?" waits. The writing is in the app
 * (WalkGlanceWriter.swift). Plain words, the plan's own; no health numbers.
 */
public struct WalkGlanceFile: Codable, Equatable {
    public var tile = "training"
    /* Today's session ("Run 35 min"), "Rest day" or "Free day". */
    public var figure: String
    /* One line under it: the session's title, "Done · 38 min", "Then Swim 30 min" or tomorrow. */
    public var line: String
    /* Minutes trained per day, the last 7 days, oldest first (today last). */
    public var week: [Int]
    /* Every planned session of today is done (a rest day or a free day counts as done). */
    public var doneToday: Bool
    /* "How do you feel?" is not answered today. */
    public var needsYou: Bool
    /* Minutes trained today against yesterday ("+8 min", "−7 min"); absent until today has trained minutes. */
    public var change: String?
    public var trend: String?
    public var details: [String]
    public var updated: String
    public var day: String
}

public enum WalkGlanceMaker {
    /*
     * `minutesByDay`: minutes trained per day (yyyy-MM-dd), done sessions and extra workouts together.
     * `feelWaits`: today's "How do you feel?" has no answer and no other app's answer is waiting to be taken over.
     */
    public static func make(note: TodayNote, minutesByDay: [String: Double], feelWaits: Bool,
                            now: Date = Date()) -> WalkGlanceFile {
        let today = note.day
        let work = note.sessions.filter { $0.state != "rest" }
        let open = work.filter { $0.state == "todo" }
        let doneToday = work.allSatisfy { $0.state == "done" }

        let figure: String
        let line: String
        let trainedToday = Int((minutesByDay[today] ?? 0).rounded())
        if let first = open.first {
            figure = short(first)
            if open.count > 1 { line = "Then " + short(open[1]) }
            else if !first.title.isEmpty && first.title.lowercased() != first.sportWord.lowercased() { line = cut(first.title.bikeWords, 30) }
            else { line = cut(note.week, 30) }
        } else if let first = work.first {
            figure = short(first)
            if doneToday { line = trainedToday > 0 ? "Done · \(trainedToday) min" : "Done" }
            else { line = "Missed" }
        } else {
            figure = note.sessions.isEmpty ? "Free day" : "Rest day"
            line = note.tomorrow.map { "Tomorrow: " + $0 } ?? "Nothing planned tomorrow"
        }

        let week = (0..<7).map { i in Int((minutesByDay[PlanView.addDays(today, i - 6)] ?? 0).rounded()) }

        var details: [String] = work.isEmpty
            ? ["Today: " + figure]
            : work.prefix(2).map { "Today: \(short($0)), " + stateWord($0.state) }
        details.append("Tomorrow: " + (note.tomorrow ?? "nothing planned"))
        details.append("This week: " + note.week.prefix(1).lowercased() + note.week.dropFirst())
        if feelWaits { details.append("How do you feel? Not answered yet") }

        return WalkGlanceFile(figure: figure, line: line, week: week, doneToday: doneToday, needsYou: feelWaits,
                              change: change(today: week[6], yesterday: week[5]),
                              trend: trend(today: week[6], yesterday: week[5]),
                              details: Array(details.prefix(5)),
                              updated: ISO8601DateFormatter().string(from: now), day: today)
    }

    /* Minutes trained today against yesterday: "+8 min", "−7 min", "±0 min"; nil until today has trained minutes
       (else every morning would read as a drop against yesterday's whole day). */
    static func change(today: Int, yesterday: Int) -> String? {
        guard today > 0 else { return nil }
        let d = today - yesterday
        return d > 0 ? "+\(d) min" : d < 0 ? "\u{2212}\(-d) min" : "\u{00B1}0 min"
    }

    static func trend(today: Int, yesterday: Int) -> String? {
        guard today > 0 else { return nil }
        return today > yesterday ? "up" : today < yesterday ? "down" : "flat"
    }

    /* "Run 35 min"; the sport alone when the plan gives no length. */
    static func short(_ s: TodayNote.Session) -> String {
        s.length.isEmpty ? s.sportWord : "\(s.sportWord) \(s.length)"
    }

    static func stateWord(_ state: String) -> String {
        switch state {
        case "done": return "done"
        case "missed": return "missed"
        default: return "to do"
        }
    }

    static func cut(_ text: String, _ n: Int) -> String {
        text.count <= n ? text : String(text.prefix(n - 1)) + "…"
    }

    /*
     * Minutes trained per day from `from` to `to` (both included): done sessions (the watch's time where known, else
     * the planned time, as everywhere else in the app) and extra workouts with minutes (also those still being written).
     */
    public static func minutesByDay(_ plan: [Workout], _ mapping: Mapping, extras: [ExtraSummary],
                                    from: String, to: String) -> [String: Double] {
        var out: [String: Double] = [:]
        for w in plan where w.dayKey >= from && w.dayKey <= to && w.discipline.id != "rest" && w.logged && !w.missed {
            out[w.dayKey, default: 0] += (Stats.actualSeconds(w, mapping) ?? Plan.plannedSeconds(w, mapping) ?? 0) / 60
        }
        for e in extras where e.dayKey >= from && e.dayKey <= to {
            out[e.dayKey, default: 0] += max(e.minutes ?? 0, 0)
        }
        return out
    }

    /* What counts as "the same" for rewriting: everything but the moment of writing. */
    public static func sameContent(_ a: WalkGlanceFile, _ b: WalkGlanceFile) -> Bool {
        var x = a; x.updated = ""
        var y = b; y.updated = ""
        return x == y
    }

    public static func encoded(_ f: WalkGlanceFile) -> Data? {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return try? e.encode(f)
    }
}
