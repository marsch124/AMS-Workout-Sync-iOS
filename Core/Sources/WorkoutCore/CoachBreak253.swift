import Foundation

/*
 * 2.53 (A7): what the Coach is told about being sick and about breaks.
 * 2.56: there are no kinds of illness, no steps and no Stop sign any more. The Coach is told
 *   · that he is sick, since when, and that training is paused until he says he is back;
 *   · his sick breaks of the last 30 days by their label ("Ill · 2–23 Dec"). Breaks named
 *     Travel or Other are never sent: the Coach does not need them;
 *   · and what follows: sessions that passed are gone, nobody is behind, and when he is back
 *     the plan goes on in full.
 *
 * Pure: no clock but the `today` handed in, no files. Nothing here is medical: days and the
 * names he chose.
 */
public enum CoachBreak253 {

    /* A break that ended longer ago than this is no longer told. */
    public static let lookBackDays = 30

    public static let heading = "SICK DAYS AND BREAKS (the app's own record, from his own taps):"

    public static let goneRule = "Sessions that passed in a break or while he was sick are gone: never made up, never moved, never owed. After a break never speak of being behind, of catching up or of lost time; start from today."
    public static let restCardRule = "While he is sick, the only change card the app accepts turns sessions into rest (drop or restDay). Send no other card."
    public static let backRule = "When he says he is back, his plan goes on in full, as written. Do not make days lighter because he was sick unless he asks for it."

    /* The sick break that covers today (Today's coral card), or nil. */
    public static func sick(entered: [TrainingBreak], today: String) -> TrainingBreak? { Sick256.now(entered, today: today) }

    /* While he is sick, one plain line goes under the Coach's answer: the illness itself is a doctor's. */
    public static func needsDoctorLine(entered: [TrainingBreak], today: String) -> Bool { sick(entered: entered, today: today) != nil }

    /* `breaks`: the app's list (Breaks253.list); `entered`: the kept breaks themselves. Empty when there is nothing to tell. */
    public static func lines(breaks: [TrainingBreak], entered: [TrainingBreak] = [], today: String) -> [String] {
        var out: [String] = []
        let now = sick(entered: entered, today: today)
        if let now {
            let n = max(1, RuleBook.daysBetween(now.from, today) + 1)
            var line = "He is sick since \(day(now.from)) (day \(n)): training is paused until he says he is back."
            if let to = now.to { line += " He set \(day(to)) as his last sick day." }
            out.append(line + " Propose no training.")
        }

        let from = PlanView.addDays(today, -lookBackDays)
        let recent = breaks.filter { $0.kind == .ill && !$0.removed && $0.from <= today && $0.lastDay(today: today) >= from }
        if !recent.isEmpty {
            let parts = recent.map { b -> String in
                let n = b.dayCount(today: today)
                let days = "\(n) day\(n == 1 ? "" : "s")"
                return b.label(today: today) + (b.isRunning(today: today) ? " (still running, \(days) so far)" : " (\(days))")
            }
            out.append("His sick breaks of the last \(lookBackDays) days: " + parts.joined(separator: "; ") + ".")
        }

        guard !out.isEmpty else { return [] }
        out.append(goneRule)
        out.append(now != nil ? restCardRule : backRule)
        return out
    }

    /* "Tue 29 Dec": the day key read as written, whatever the device's time zone. */
    static func day(_ key: String) -> String {
        guard let d = parseDayKey(key) else { return key }
        let f = DateFormatter(); f.calendar = utc; f.timeZone = utc.timeZone
        f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM"
        return f.string(from: d)
    }
}
