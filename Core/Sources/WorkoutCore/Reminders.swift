import Foundation

/*
 * Reminders (round 28): what the app tells him, and when. Pure counting: given
 * the plan's sessions, today, the clock and his switches, the list of local
 * notifications to schedule, and the card on Today for next week. Nothing here
 * touches iOS, the plan or any file; the app schedules the list on the device
 * and works it out again whenever the plan changes or the app comes to the front.
 *
 * Three kinds:
 *   - the evening reminder: tomorrow's session(s) in one line;
 *   - the Sunday card: next week in one line, and a card on Today from then
 *     until Monday morning;
 *   - the morning-after question: ONE a morning, about yesterday's planned
 *     session(s) that have neither a log nor a "missed" ("Yesterday: Run. Done
 *     or missed?"). Never about a day inside a break or a rest day of an illness.
 * While a pause, an illness or any break is on, nothing is scheduled at all (no nagging).
 *
 * 2.53 (A8): a notice laid on one device cannot be taken back from another, so
 * only TWO days are laid ahead (today's and tomorrow's). "Not well" tapped on
 * the Mac can then leave at most two days of notices on an iPhone that is not
 * opened — before, a week of evenings and two Sundays. On the third evening ONE
 * last notice, without a sound, says that they stop: they never fall silent
 * without a word.
 */

public struct ReminderSettings: Equatable, Codable, Sendable {
    public var eveningOn = false
    /* Minutes after midnight. */
    public var eveningMinutes = 20 * 60
    public var sundayOn = false
    public var sundayMinutes = 18 * 60
    public var missedOn = false
    public var missedMinutes = 8 * 60

    public init(eveningOn: Bool = false, eveningMinutes: Int = 20 * 60, sundayOn: Bool = false,
                sundayMinutes: Int = 18 * 60, missedOn: Bool = false, missedMinutes: Int = 8 * 60) {
        self.eveningOn = eveningOn; self.eveningMinutes = eveningMinutes
        self.sundayOn = sundayOn; self.sundayMinutes = sundayMinutes
        self.missedOn = missedOn; self.missedMinutes = missedMinutes
    }

    public var anyOn: Bool { eveningOn || sundayOn || missedOn }
}

/* A session as the reminders see it: no cells, no sheet. */
public struct ReminderSession: Equatable, Sendable {
    public var key: String
    public var dayKey: String
    public var disciplineId: String
    public var sport: String
    public var title: String
    /* The easy / hard word of the plan ("easy", "Z2" ...), may be empty. */
    public var intensity: String
    public var seconds: Double?
    public var done: Bool
    public var missed: Bool

    public init(key: String, dayKey: String, disciplineId: String, sport: String, title: String = "",
                intensity: String = "", seconds: Double? = nil, done: Bool = false, missed: Bool = false) {
        self.key = key; self.dayKey = dayKey; self.disciplineId = disciplineId; self.sport = sport
        self.title = title; self.intensity = intensity; self.seconds = seconds
        self.done = done; self.missed = missed
    }

    public var isRest: Bool { disciplineId == "rest" }
}

public struct ReminderWeek: Equatable, Sendable {
    public var monday: String
    public var phase: String
    public var isEasy: Bool
    public var isTest: Bool
    public init(monday: String, phase: String, isEasy: Bool = false, isTest: Bool = false) {
        self.monday = monday; self.phase = phase; self.isEasy = isEasy; self.isTest = isTest
    }
}

public enum ReminderAction: String, Equatable, Sendable {
    case skip = "reminder-skip"
    /* 2.49.3: no longer offered. Kept only so a notice laid by an older version still opens its session. */
    case moveToToday = "reminder-move"
    case itIsDone = "reminder-done"

    public var title: String {
        switch self {
        case .skip: return "Missed"          // 2.53: was "Skip it"
        case .moveToToday: return "Move to today"
        case .itIsDone: return "Done"        // 2.53: was "It is done"
        }
    }
}

public enum ReminderKind: String, Equatable, Sendable {
    case evening, sunday, missed
    /* The last notice before they stop: quiet, no buttons; a tap opens Today. */
    case last
}

public struct PlannedReminder: Equatable, Sendable {
    public var id: String
    public var kind: ReminderKind
    /* The day it fires and the minute of that day. */
    public var day: String
    public var minutes: Int
    public var title: String
    public var body: String
    public var actions: [ReminderAction]
    /* The session a morning-after question is about; nil when it asks about several (a tap then opens Today). */
    public var sessionKey: String?
}

public struct SundayCard: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public var dayKey: String
        public var disciplineId: String
        public var title: String
        public var seconds: Double?
    }
    public var monday: String
    public var rows: [Row]
    public var totalSeconds: Double
    public var phase: String
    /* "E" or "T" as the season bars mark the week, or nil. */
    public var letter: String?
    public var weekWord: String? { letter == "T" ? "test week" : (letter == "E" ? "easy week" : nil) }
}

public enum Reminders {

    public static let idPrefix = "reminder-"
    /*
     * 2.53: how many days of notices are laid ahead, today included: today's and tomorrow's.
     * They are laid again at every opening, and whenever the plan or a break changes while the app runs.
     * Was 7 evenings and 2 Sundays (up to 13 days), which kept coming after "Not well" on another device.
     */
    public static let eveningDaysAhead = 2
    /* The Sunday notice keeps the same short reach: it is laid on Saturday or on Sunday itself. */
    public static let sundayDaysAhead = 2
    /* The last notice comes on the evening after those days: the third, today counted as the first. */
    public static let lastAfterDays = 2
    public static let lastWords = "No more reminders until you open the app."
    /*
     * Second fix round: the notice names its device. Each device lays its own notices, so with the iPhone opened
     * every day a Mac last opened on Monday says on Wednesday that ITS reminders have stopped — not all of them.
     * `device` = "iPhone", "iPad" or "Mac" (the app's Device.word); without one, the plain sentence.
     */
    public static func lastWords(device: String?) -> String {
        guard let device, !device.isEmpty else { return lastWords }
        return "No more reminders on this \(device) until you open the app here."
    }
    /* The longest any notice lies ahead. */
    public static var daysAhead: Int { max(eveningDaysAhead, sundayDaysAhead, 2, lastAfterDays + 1) }

    /* Whether a notice for `fireDay` may be laid on `today` with a reach of `days` days (today counts as the first). */
    public static func withinReach(_ fireDay: String, today: String, days: Int) -> Bool {
        fireDay >= today && RuleBook.daysBetween(today, fireDay) < days
    }

    /* 2.53: a break that covers today (Ill, Travel or Other; still running, or on its last day) keeps every notice back. */
    public static func breakRuns(_ breaks: [TrainingBreak], today: String) -> Bool {
        Breaks253.breakOn(today, in: breaks, today: today) != nil
    }
    /* The Sunday card stays until this minute on Monday. */
    public static let cardUntilMinutes = 8 * 60

    // MARK: words

    /* "45 min" under an hour, else his usual "1h 05m". */
    public static func lengthWords(_ seconds: Double?) -> String? {
        guard let seconds, seconds > 0 else { return nil }
        let minutes = Int((seconds / 60).rounded())
        if minutes < 60 { return "\(max(minutes, 1)) min" }
        return formatDuration(seconds)
    }

    /* "Tomorrow: Run · 45 min easy", "Tomorrow: Swim 40 min · Strength 30 min", "Tomorrow: rest day"; nil when nothing is planned. */
    public static func tomorrowLine(_ sessions: [ReminderSession]) -> String? {
        let training = sessions.filter { !$0.isRest }
        if training.isEmpty { return sessions.isEmpty ? nil : "Tomorrow: rest day" }
        if training.count == 1 {
            let s = training[0]
            var line = "Tomorrow: " + s.sport
            let tail = [lengthWords(s.seconds), s.intensity.trimmingCharacters(in: .whitespaces).lowercased()]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
            if !tail.isEmpty { line += " \u{00B7} " + tail }
            return line
        }
        let parts = training.map { s in ([s.sport, lengthWords(s.seconds)].compactMap { $0 }).joined(separator: " ") }
        return "Tomorrow: " + parts.joined(separator: " \u{00B7} ")
    }

    /* "Next week: 7 sessions · 8h 40m". */
    public static func sundayLine(_ sessions: [ReminderSession]) -> String {
        let training = sessions.filter { !$0.isRest }
        let total = training.reduce(0) { $0 + ($1.seconds ?? 0) }
        let count = "\(training.count) session\(training.count == 1 ? "" : "s")"
        return total > 0 ? "Next week: \(count) \u{00B7} \(formatDuration(total))" : "Next week: \(count)"
    }

    /*
     * 2.53: the morning after, in one line and without a backlog. "Yesterday: Run. Done or missed?",
     * "Yesterday: Run and Swim. Done or missed?", "Yesterday: 3 sessions. Done or missed?".
     * Was "Yesterday's Run was not logged.", up to three a morning.
     */
    public static func missedLine(_ sessions: [ReminderSession]) -> String {
        let what: String
        switch sessions.count {
        case 1: what = sessions[0].sport
        case 2: what = sessions[0].sport + " and " + sessions[1].sport
        default: what = "\(sessions.count) sessions"
        }
        return "Yesterday: \(what). Done or missed?"
    }

    // MARK: days

    public static func isSunday(_ day: String) -> Bool { PlanView.addDays(PlanView.weekStart(day), 6) == day }
    public static func isMonday(_ day: String) -> Bool { PlanView.weekStart(day) == day }

    // MARK: the schedule

    /*
     * Every notification to have waiting, soonest first. `nowMinutes` is the
     * clock today in minutes after midnight: a time already gone is not laid.
     * While `paused` (Stop sign, illness or any break that runs) the answer is empty.
     * `quietDays`: days inside a break and rest days of an illness — never asked about the morning after.
     */
    public static func schedule(sessions: [ReminderSession], today: String, nowMinutes: Int,
                                settings: ReminderSettings, paused: Bool, quietDays: Set<String> = [],
                                device: String? = nil) -> [PlannedReminder] {
        guard !paused, settings.anyOn else { return [] }
        var out: [PlannedReminder] = []
        func future(_ day: String, _ minutes: Int) -> Bool { day > today || (day == today && minutes > nowMinutes) }

        if settings.eveningOn {
            for offset in 0..<eveningDaysAhead {
                let day = PlanView.addDays(today, offset)
                guard future(day, settings.eveningMinutes) else { continue }
                let tomorrow = PlanView.addDays(day, 1)
                guard let line = tomorrowLine(sessions.filter { $0.dayKey == tomorrow }) else { continue }
                out.append(PlannedReminder(id: idPrefix + "evening-" + day, kind: .evening, day: day,
                                           minutes: settings.eveningMinutes, title: "Training", body: line,
                                           actions: [], sessionKey: nil))
            }
        }

        if settings.sundayOn {
            // This coming Sunday, once it is within reach (2.53: laid on Saturday, or on Sunday before its time).
            let firstSunday = PlanView.addDays(PlanView.weekStart(today), 6)
            for sunday in [firstSunday, PlanView.addDays(firstSunday, 7)] {
                guard withinReach(sunday, today: today, days: sundayDaysAhead), future(sunday, settings.sundayMinutes) else { continue }
                let monday = PlanView.addDays(sunday, 1)
                let week = sessions.filter { $0.dayKey >= monday && $0.dayKey <= PlanView.addDays(monday, 6) }
                guard week.contains(where: { !$0.isRest }) else { continue }
                out.append(PlannedReminder(id: idPrefix + "sunday-" + sunday, kind: .sunday, day: sunday,
                                           minutes: settings.sundayMinutes, title: "Next week", body: sundayLine(week),
                                           actions: [], sessionKey: nil))
            }
        }

        if settings.missedOn {
            // The morning after a day: asked about yesterday's sessions at the fire time of today or tomorrow.
            for fireDay in [today, PlanView.addDays(today, 1)] {
                guard future(fireDay, settings.missedMinutes) else { continue }
                let yesterday = PlanView.addDays(fireDay, -1)
                // Only yesterday is ever asked about: an older day is gone, and nothing is asked twice.
                guard !quietDays.contains(yesterday) else { continue }
                let open = sessions.filter { !$0.isRest && !$0.done && !$0.missed && $0.dayKey == yesterday }
                guard !open.isEmpty else { continue }
                // 2.53: ONE question a morning. About one session, Done and Missed act on it; about several,
                // there are no buttons and a tap opens Today — nothing is ever marked in bulk.
                let one = open.count == 1 ? open[0] : nil
                out.append(PlannedReminder(id: idPrefix + "missed-" + fireDay, kind: .missed, day: fireDay,
                                           minutes: settings.missedMinutes, title: "Training", body: missedLine(open),
                                           actions: one == nil ? [] : [.itIsDone, .skip], sessionKey: one?.key))
            }
        }

        // The app was not opened for two days: one last quiet notice, and only while the plan still has sessions
        // to remind him of. An opening before then lays everything again, so it never comes to one who opens the app.
        // Only when a daily reminder is on (the evening one or the morning question): with the Sunday notice alone
        // he would get this notice more often than a reminder.
        let lastDay = PlanView.addDays(today, lastAfterDays)
        if settings.eveningOn || settings.missedOn, !quietDays.contains(lastDay),
           sessions.contains(where: { !$0.isRest && !$0.done && !$0.missed && $0.dayKey >= lastDay }) {
            out.append(PlannedReminder(id: idPrefix + "last-" + lastDay, kind: .last, day: lastDay, minutes: settings.eveningMinutes,
                                       title: "Training", body: lastWords(device: device), actions: [], sessionKey: nil))
        }
        return out.sorted { ($0.day, $0.minutes, $0.id) < ($1.day, $1.minutes, $1.id) }
    }

    // MARK: the card on Today

    /* The Monday of the week the card is about while it shows (Sunday from its time until Monday morning), else nil. */
    public static func cardWeek(today: String, nowMinutes: Int, settings: ReminderSettings) -> String? {
        guard settings.sundayOn else { return nil }
        if isSunday(today), nowMinutes >= settings.sundayMinutes { return PlanView.addDays(today, 1) }
        if isMonday(today), nowMinutes < cardUntilMinutes { return today }
        return nil
    }

    /* Next week's sessions day by day, the total, the phase and E / T. Rest days stay out; nil when the week has no session. */
    public static func card(monday: String, sessions: [ReminderSession], weeks: [ReminderWeek]) -> SundayCard? {
        let last = PlanView.addDays(monday, 6)
        let training = sessions.filter { !$0.isRest && $0.dayKey >= monday && $0.dayKey <= last }
            .sorted { ($0.dayKey, $0.key) < ($1.dayKey, $1.key) }
        guard !training.isEmpty else { return nil }
        let week = weeks.first { $0.monday == monday }
        return SundayCard(
            monday: monday,
            rows: training.map { .init(dayKey: $0.dayKey, disciplineId: $0.disciplineId, title: $0.title, seconds: $0.seconds) },
            totalSeconds: training.reduce(0) { $0 + ($1.seconds ?? 0) },
            phase: week?.phase ?? "",
            letter: week.flatMap { PlanOverview.weekLetter(isEasy: $0.isEasy, isTest: $0.isTest) })
    }
}
