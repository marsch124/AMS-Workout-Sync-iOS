import Foundation

/*
 * 2.53 — the log form picks instead of types.
 *
 * Time, distance, pulse and effort are chosen on one page; nothing here can be
 * "not a number". The form still hands its boxes on as the words the plan's
 * writer reads (Plan.buildEdits), so what lands in the plan is unchanged:
 * minutes as "75", a distance as "8.2" (km) or "1500" (m), a pulse as "138",
 * an effort as "6".
 *
 * Pure: the wheels' choices, how a stored value reads on its row, the five
 * effort steps, the check of the boxes that are still typed, and the one line
 * above Save that says what Save will change.
 */
public enum LogPick {

    // MARK: time

    /* The minutes a time box holds ("75", "1:15", "45.5"), to the whole minute. Nil when it is empty or not a time. */
    public static func minutes(_ text: String) -> Int? {
        guard let s = parseDuration(text), s.isFinite, s >= 0 else { return nil }
        return Int((s / 60).rounded())
    }

    public static let hourChoices = Array(0...12)
    public static let minuteChoices = Array(0...59)

    /* What the wheels write: whole minutes. */
    public static func timeText(hours: Int, minutes: Int) -> String { String(max(0, hours) * 60 + max(0, min(59, minutes))) }

    /* "45 min", "1 h 05 min", "2 h". */
    public static func timeWords(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m < 10 ? "0" : "")\(m) min"
    }

    // MARK: distance

    /* A distance box as a number ("8,2" is 8.2). Nil when empty or not a number. */
    public static func number(_ text: String) -> Double? {
        let t = firstCommaToDot(text.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !t.isEmpty, let n = Double(t), n.isFinite, n >= 0, n <= 1e7 else { return nil }
        return n
    }

    public static let kmChoices = Array(0...300)
    public static let tenthChoices = Array(0...9)
    /* A pool is counted in lengths: every 25 m up to 10 km. */
    public static let metreChoices = Array(stride(from: 0, through: 10_000, by: 25))

    public static func kmText(km: Int, tenths: Int) -> String {
        tenths == 0 ? String(km) : "\(km).\(tenths)"
    }

    /* Where the two km wheels stand for a stored value: 8.24 stands at 8 and .2. */
    public static func kmParts(_ value: Double) -> (km: Int, tenths: Int) {
        let tenths = Int((value * 10).rounded())
        return (min(tenths / 10, kmChoices.last ?? 300), tenths % 10)
    }

    /* The metre choice nearest to a stored value. */
    public static func metreChoice(_ value: Double) -> Int {
        let step = Int((value / 25).rounded()) * 25
        return max(0, min(step, metreChoices.last ?? 10_000))
    }

    /* "8.2 km", "1500 m" — the value as stored, not rounded to a wheel step. */
    public static func distanceWords(_ text: String, unit: String) -> String? {
        guard let n = number(text) else { return nil }
        return jsNumberString((n * 100).rounded() / 100) + " " + unit
    }

    // MARK: pulse

    public static let pulseChoices = Array(40...220)
    public static let pulseStart = 130

    // MARK: effort — five steps, kept as the plan's own 1 to 10

    public struct EffortStep: Equatable, Identifiable {
        public var id: Int { figure }
        public let word: String
        /* What is written into the plan's Effort box. */
        public let figure: Int
    }

    public static let effortSteps = [EffortStep(word: "Easy", figure: 2), EffortStep(word: "Steady", figure: 4),
                                     EffortStep(word: "Firm", figure: 6), EffortStep(word: "Hard", figure: 8),
                                     EffortStep(word: "All out", figure: 10)]

    /* The step a stored effort lights up: 1–2 Easy, 3–4 Steady, 5–6 Firm, 7–8 Hard, 9–10 All out. Half steps read up (6.5 is Hard). */
    public static func effortStep(_ text: String) -> EffortStep? {
        guard let n = number(text), n >= 1, n <= 10 else { return nil }
        return effortSteps[min(4, max(0, Int((n / 2).rounded(.up)) - 1))]
    }

    /* "Firm · 6 of 10"; a stored 7 reads "Hard · 7 of 10" — the figure is the one in the plan. */
    public static func effortWords(_ text: String) -> String? {
        guard let step = effortStep(text), let n = number(text) else { return nil }
        return "\(step.word) \u{00B7} \(jsNumberString(n)) of 10"
    }

    // MARK: "How hard was it?" on Today, once

    /* A done session Today may ask about. */
    public struct Asked: Equatable {
        public var key: String
        public var day: String
        public var sport: String
        /* When it was marked done; nil when not known. */
        public var at: Date?
        public var hasEffort: Bool
        public init(key: String, day: String, sport: String, at: Date?, hasEffort: Bool) {
            self.key = key; self.day = day; self.sport = sport; self.at = at; self.hasEffort = hasEffort
        }
    }

    /*
     * The one session Today asks "How hard was it?" about: done, of today or yesterday, no effort yet,
     * not skipped — the newest first. Never a rest day or a mobility session, and never an older day:
     * what the watch marks when he comes back from a break is not turned into a list of questions.
     */
    public static func effortAsk(_ done: [Asked], skipped: Set<String>, today: String) -> String? {
        let yesterday = PlanView.addDays(today, -1)
        return done.filter { !$0.hasEffort && !skipped.contains($0.key) && $0.day <= today && $0.day >= yesterday
                && $0.sport != "rest" && $0.sport != "mobility" }
            .max { ($0.day, $0.at ?? .distantPast, $0.key) < ($1.day, $1.at ?? .distantPast, $1.key) }?.key
    }

    // MARK: the boxes that are still typed

    private static let clock = Pattern("^\\d{1,2}:[0-5]\\d$")

    /* Nil when the box may be saved; else the few words shown under it. An empty box is always fine (it empties the box). */
    public static func problem(_ field: FormField, _ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }
        switch field.id {
        case "notes": return nil
        case "actualDuration": return minutes(t) == nil ? "Not a time. Write minutes, or 1:15." : nil
        case "avgPace" where field.keys == .text:
            return clock.test(t) || number(t) != nil ? nil : "Not a pace. Write it as 4:52."
        default:
            switch field.keys {
            case .digits, .decimal: return number(t) == nil ? "Not a number." : nil
            case .text, .multiline: return nil
            }
        }
    }

    // MARK: what Save will change

    /*
     * One line above Save: "Saves: time 45 min · effort Firm 6 · pulse removed".
     * `changes` holds only the boxes that differ from how the form opened (an empty value = emptied).
     * `fields` gives the order and the names. Nil when nothing changed.
     */
    public static func summary(changes: [String: String], fields: [FormField], distanceUnit: String) -> String? {
        var parts: [String] = []
        for f in fields {
            guard let raw = changes[f.id] else { continue }
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = f.label.lowercased()
            if value.isEmpty { parts.append("\(name) removed"); continue }
            switch f.id {
            case "actualDuration": parts.append("\(name) " + (minutes(value).map(timeWords) ?? value))
            case "actualDistance": parts.append("\(name) " + (distanceWords(value, unit: distanceUnit) ?? value))
            case "rpe": parts.append("\(name) " + (effortStep(value).map { "\($0.word) " } ?? "") + value)
            case "notes": parts.append("note")
            default: parts.append("\(name) \(value)" + (f.unit.isEmpty || f.id == "avgPace" ? "" : " \(f.unit)"))
            }
        }
        return parts.isEmpty ? nil : "Saves: " + parts.joined(separator: " \u{00B7} ")
    }
}
