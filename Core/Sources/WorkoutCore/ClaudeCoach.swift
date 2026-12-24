import Foundation

/*
 * 2.38 Coach: a back-and-forth chat with Claude about his training.
 *
 * The pure part. The app gathers a "background" (plan, done sessions with his
 * notes, morning answers, Garmin morning numbers) as plain text; it goes in
 * the system prompt with a cache mark, so follow-up questions the same day
 * reuse it cheaply. The conversation (last `keptTurns` messages) follows.
 * The Coach explains and advises; it never changes the plan (2.39 adds that).
 * A warning sign, pain or an injury never leaves the phone: the app answers with
 * ClaudeAsk.doctorLine. 2.53: a plain "I have been ill" is put to the Coach, who is
 * told the break and the step he is on (CoachBreak253) and speaks about training
 * only; the app adds ClaudeAsk.doctorPointer under the answer.
 */

public struct CoachMessage: Codable, Equatable, Identifiable, Sendable {
    public enum Role: String, Codable, Sendable { case you, coach }
    public var id: UUID
    public let role: Role
    public let text: String
    public let at: Date
    /* The app's own fixed answer: nothing was sent. */
    public var local: Bool
    /* 2.39: a change to the plan the Coach proposed with this answer. */
    public var card: CoachCard?
    /* 2.42: when the card's state last changed (Apply, Cancel, Undo): between devices the newest wins. */
    public var changedAt: Date?
    /* 2.42: "checkin" for the Sunday check-in (with `week`, its Monday); nil for an ordinary message. */
    public var kind: String?
    public var week: String?
    /* 2.42: a question asked from a session's page: which session, in words for Claude (key, day, sport, minutes; never its title). */
    public var about: String?
    /* 2.42: what he sees above his question when it was asked from a session ("Run · Tue 8 Dec"). */
    public var aboutLabel: String?

    public init(id: UUID = UUID(), role: Role, text: String, at: Date = Date(), local: Bool = false, card: CoachCard? = nil,
                kind: String? = nil, week: String? = nil, about: String? = nil, aboutLabel: String? = nil) {
        self.id = id; self.role = role; self.text = text; self.at = at; self.local = local; self.card = card
        self.kind = kind; self.week = week; self.about = about; self.aboutLabel = aboutLabel
    }

    public var isCheckin: Bool { kind == CoachCheckin.kind }

    /* The moment that decides which copy wins when two devices hold the same message. */
    public var mark: Date { changedAt ?? at }

    /* What Claude reads for this message: a session question carries which session it is about. */
    public var sentText: String {
        guard role == .you, let about, !about.isEmpty else { return text }
        return "[" + about + "]\n" + text
    }
}

/* One morning: how he felt, his note, and Garmin's numbers. Any part may be missing. */
public struct CoachMorning: Equatable, Sendable {
    public var day: String
    public var feel: String?
    public var note: String?
    public var sleepHours: Double?
    public var hrv: Double?
    public var resting: Double?
    public var bodyBattery: Double?
    public var stress: Double?

    public init(day: String, feel: String? = nil, note: String? = nil, sleepHours: Double? = nil, hrv: Double? = nil,
                resting: Double? = nil, bodyBattery: Double? = nil, stress: Double? = nil) {
        self.day = day; self.feel = feel; self.note = note; self.sleepHours = sleepHours; self.hrv = hrv
        self.resting = resting; self.bodyBattery = bodyBattery; self.stress = stress
    }

    public var isEmpty: Bool {
        feel == nil && (note ?? "").isEmpty && sleepHours == nil && hrv == nil && resting == nil && bodyBattery == nil && stress == nil
    }

    /* "Tue 2026-12-08: felt Tired (legs heavy); sleep 6.4 h, HRV 48, resting 52, Body Battery 61, stress 30" */
    public var line: String {
        var parts: [String] = []
        if let feel { parts.append("felt " + feel + ((note ?? "").isEmpty ? "" : " (\(ClaudeWords.oneLine(note!).prefix(160)))")) }
        else if let note, !note.isEmpty { parts.append("note: " + ClaudeWords.oneLine(note).prefix(160)) }
        var nums: [String] = []
        if let v = sleepHours { nums.append(String(format: "sleep %.1f h", v)) }
        if let v = hrv { nums.append("HRV \(Int(v.rounded()))") }
        if let v = resting { nums.append("resting pulse \(Int(v.rounded()))") }
        if let v = bodyBattery { nums.append("Body Battery \(Int(v.rounded()))") }
        if let v = stress { nums.append("stress \(Int(v.rounded()))") }
        if !nums.isEmpty { parts.append(nums.joined(separator: ", ")) }
        return day + ": " + (parts.isEmpty ? "nothing recorded" : parts.joined(separator: "; "))
    }
}

/* One done session or extra, as the Coach sees it. */
public struct CoachDone: Equatable, Sendable {
    public var day: String
    public var sport: String
    public var minutes: Int?
    public var plannedMinutes: Int?
    public var km: Double?
    public var effort: String?
    public var notes: String?

    public init(day: String, sport: String, minutes: Int? = nil, plannedMinutes: Int? = nil, km: Double? = nil,
                effort: String? = nil, notes: String? = nil) {
        self.day = day; self.sport = sport; self.minutes = minutes; self.plannedMinutes = plannedMinutes
        self.km = km; self.effort = effort; self.notes = notes
    }

    public var line: String {
        var s = day + ": " + sport
        if let m = minutes { s += " \(m) min" }
        if let p = plannedMinutes, p > 0, p != minutes { s += " (planned \(p))" }
        if let k = km, k > 0 { s += String(format: ", %.1f km", k) }
        if let e = effort, !e.isEmpty { s += ", effort \(e)" }
        if let n = notes, !n.isEmpty { s += ", his note: " + ClaudeWords.oneLine(n).prefix(240) }
        return s
    }
}

public struct CoachBackground: Equatable, Sendable {
    public var plan: ClaudeAskPlan
    public var done: [CoachDone]
    public var mornings: [CoachMorning]
    public init(plan: ClaudeAskPlan, done: [CoachDone], mornings: [CoachMorning]) {
        self.plan = plan; self.done = done; self.mornings = mornings
    }
}

public enum ClaudeCoach {
    public static let maxTokens = 2000
    public static let keptTurns = 30
    public static let longestQuestion = 600
    public static let longestAnswer = 5000
    public static let doneDays = 42
    public static let morningDays = 14
    public static let requestTimeout: TimeInterval = 75

    public static let starters = ["How did my last two weeks go?",
                                  "Am I recovering well enough for this week\u{2019}s plan?",
                                  "What should I focus on in Saturday\u{2019}s long session?",
                                  "Make this week lighter"]

    public static let sentWords = "With each question and the Sunday check-in: the chat so far, this week and the next two of your plan, the names of your zones, your done sessions of the last 6 weeks with your notes, your morning answers with their notes and Garmin\u{2019}s morning numbers (sleep, HRV, resting pulse, Body Battery, stress) of the last 14 days, and your answers to the Coach\u{2019}s change cards, with the reason when the app refused one. \(sentWhenIll) Never your name, photographs, session titles, tests or weight, nor breaks named Travel or Other. A question in which the app finds a warning sign, such as chest pain or a high fever, is not sent to Claude: the app answers it with the doctor line. The app knows the usual words for the warning signs, not every way of saying them."
    /* 2.53: the part about illness, complete: everything CoachBreak253.lines can say. */
    public static let sentWhenIll = "When you are ill, resting or coming back, also: the Stop sign and its day, a cold or rest and since when, whether you said you feel well and since when, and your step on the way back. Illness breaks of the last 30 days go too, with their dates."
    public static let neverChanges = "When the Coach proposes a change to your plan, it shows a card: nothing changes until you choose \(RuleBookWords.takeIt), and one Undo puts it back."
    public static let nothingCame = "No answer came back. Try again in a minute."
    public static let didNotPass = "The answer could not be shown. Try asking again."

    /* 2.49, his principle (14 Dec 2026): "a session I missed is gone for ever". */
    public static let missedIsGone = "A session he missed is gone for ever. Never propose making it up, doing it later, moving it to another day, or adding its minutes to another session or week; never say he is behind, owes anything or should catch up. If he asks whether to make one up, say no, kindly, and point to what comes next in the plan. A session he DID do and only logs late is fine."

    public static let system = """
    You are the personal triathlon coach of ONE athlete, inside his training app. Speak plain British English, warm and direct, like a good coach talking to him: short paragraphs, at most 180 words unless he asks for more, no headings, no tables, at most one short list.
    You get his plan, his done sessions with his own notes, his morning answers and his Garmin morning numbers below. Use them: point to the actual days and figures. Say what you see, what it likely means, and one or two concrete things to do. If the data is thin or missing, say so plainly; never invent numbers.
    You never change the plan yourself: you may propose a change on a card (see CHANGE CARDS); he decides with \(RuleBookWords.takeIt). Respect the rule book below; a card that breaks it is shown to him as not allowed.
    \(CoachChange.instructions)
    \(missedIsGone)
    \(illness)
    Never promise or guess race times.
    """

    /*
     * 2.53: "I've been ill" gets a coach's answer, not only a refusal. The Coach speaks about
     * training; everything medical stays a doctor's. The place of the doctor list comes from NotWellWords.
     */
    public static let illness = """
    ILLNESS: You are his coach, not a doctor. Never diagnose, never judge symptoms, never name or advise medicine or treatment, and never say whether he is well enough to train: that is a question for a doctor, and \(NotWellWords.whereStopSign). For pain or an injury say only that.
    When he says he is ill or has been ill, answer about TRAINING only: how to come back (easy first, shorter, no tests, nothing made up), what the app's own steps say (under ILLNESS AND BREAKS below, when there is something), and that he tells the app he is ill, or well again, under \(NotWellWords.door). The app adds its own doctor line under your answer; do not write one yourself.
    """

    // MARK: the gate

    /* The question as it is sent: control marks gone, not too long; nil when nothing is left. */
    public static func cleanQuestion(_ raw: String) -> String? {
        let scalars = raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) || $0 == "\n" }
        let text = String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        return String(text.prefix(longestQuestion))
    }

    // MARK: what is sent

    /* 2.53: `health` = what the app knows of an illness, a rest or a break (CoachBreak253.lines); empty when nothing. */
    public static func backgroundText(_ b: CoachBackground, settings: RuleBookSettings = RuleBookSettings(), changeable: String? = nil, choices: String? = nil,
                                      health: [String] = []) -> String {
        var lines: [String] = []
        lines.append("Today is \(b.plan.today).")
        if !b.plan.phase.isEmpty { lines.append("The phase: \(b.plan.phase).") }
        if !health.isEmpty {
            lines.append("")
            lines.append(CoachBreak253.heading)
            lines.append(contentsOf: health)
        }
        lines.append("")
        lines.append("The app's rule book, in words:")
        lines.append(ClaudeAsk.rulesInWords(settings))
        lines.append("")
        lines.append("His zones (names): " + (b.plan.zoneNames.isEmpty ? "none entered" : b.plan.zoneNames.joined(separator: ", ")) + ".")
        lines.append("")
        lines.append("The plan, this week and the next two (minutes; done or missed where it is):")
        for d in b.plan.days { lines.append(d.day + ": " + d.sessions) }
        if let changeable { lines.append(""); lines.append(changeable) }
        if let choices { lines.append(""); lines.append(choices) }
        lines.append("")
        lines.append("Done in the last \(doneDays) days, oldest first:")
        if b.done.isEmpty { lines.append("nothing done") }
        for d in b.done { lines.append(d.line) }
        lines.append("")
        lines.append("Mornings of the last \(morningDays) days, oldest first (Garmin numbers where the watch had them):")
        let mornings = b.mornings.filter { !$0.isEmpty }
        if mornings.isEmpty { lines.append("nothing recorded") }
        for m in mornings { lines.append(m.line) }
        return lines.joined(separator: "\n")
    }

    /* The last `keptTurns` messages that may be sent: his and Claude's, never the app's own local lines; starts with his. */
    public static func turns(_ chat: [CoachMessage]) -> [CoachMessage] {
        // 2.42: a Sunday check-in has no question of his before it: the app's own request stands in, so Claude knows what it wrote.
        var expanded: [CoachMessage] = []
        for m in chat {
            if m.isCheckin, m.role == .coach {
                expanded.append(CoachMessage(id: m.id, role: .you, text: CoachCheckin.standIn, at: m.at))
            }
            expanded.append(m)
        }
        var sendable = expanded.filter { !$0.local }
        // Drop a local question's pair: a "you" whose answer was local is filtered with the answer only, so remove
        // any "you" not followed by a coach reply except the last one (the question being asked now).
        var cleaned: [CoachMessage] = []
        for (i, m) in sendable.enumerated() {
            if m.role == .you, i + 1 < sendable.count, sendable[i + 1].role == .you { continue }
            if let last = cleaned.last, last.role == m.role { continue }
            cleaned.append(m)
        }
        sendable = Array(cleaned.suffix(keptTurns))
        while let first = sendable.first, first.role != .you { sendable.removeFirst() }
        return sendable
    }

    public static func body(chat: [CoachMessage], background: String) -> Data {
        let messages: [[String: Any]] = turns(chat).map {
            ["role": $0.role == .you ? "user" : "assistant", "content": $0.sentText]
        }
        let root: [String: Any] = [
            "model": ClaudePick.model,
            "max_tokens": maxTokens,
            "fallbacks": "default",
            "output_config": ["effort": "medium"],
            "system": [
                ["type": "text", "text": system],
                ["type": "text", "text": background, "cache_control": ["type": "ephemeral"]],
            ],
            "messages": messages,
        ]
        return (try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])) ?? Data()
    }

    // MARK: what comes back

    /* The answer's text, or nil: a finished turn, some words, not overlong. */
    public static func read(_ data: Data) -> String? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let stop = root["stop_reason"] as? String, stop == "end_turn" || stop == "stop_sequence" || stop == "max_tokens",
              let blocks = root["content"] as? [[String: Any]] else { return nil }
        let text = blocks.filter { ($0["type"] as? String) == "text" }.compactMap { $0["text"] as? String }
            .joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        return String(text.prefix(longestAnswer))
    }

    // MARK: gathering

    /* Done sessions and extras of the last `doneDays` days before and including today, oldest first. */
    public static func done(_ rows: [DoneTable.Row], today: String) -> [CoachDone] {
        let from = PlanView.addDays(today, -doneDays)
        return rows.filter { $0.dayKey > from && $0.dayKey <= today }
            .sorted { $0.dayKey < $1.dayKey }
            .map { r in
                CoachDone(day: r.dayKey, sport: r.sport,
                          minutes: r.minutes.map { Int($0.rounded()) },
                          plannedMinutes: r.plannedMin.map { Int($0.rounded()) },
                          km: r.km, effort: r.effort.isEmpty ? nil : r.effort,
                          notes: r.notes.isEmpty ? nil : r.notes)
            }
    }

    /* The last `morningDays` mornings, oldest first, from his answers, notes and the Garmin history. */
    public static func mornings(today: String, feel: FeelLog, notes: [String: String], history: BodyHistory,
                                battery: [String: Double]) -> [CoachMorning] {
        (0..<morningDays).reversed().map { back in
            let day = PlanView.addDays(today, -back)
            return CoachMorning(day: day, feel: feel.answer(on: day)?.word, note: notes[day],
                                sleepHours: history.sleep[day], hrv: history.hrv[day], resting: history.resting[day],
                                bodyBattery: battery[day], stress: history.stress[day])
        }
    }

    /* DEBUG pictures and the fake switch: invented, never his. */
    public static var inventedChat: [CoachMessage] {
        // A minute apart, so they keep their order once sorted by time.
        let start = Date().addingTimeInterval(-600)
        return inventedLines.enumerated().map { i, m in
            CoachMessage(id: m.id, role: m.role, text: m.text, at: start.addingTimeInterval(Double(i) * 60))
        }
    }

    static let inventedLines: [CoachMessage] = [
        CoachMessage(role: .you, text: "How did my last two weeks go?"),
        CoachMessage(role: .coach, text: "Solid. You did 9 of 10 sessions, and the long ride on Saturday was your longest yet at 2 h 30. Your mornings dipped on Tuesday and Wednesday: shorter sleep and a lower Body Battery, and you wrote \u{201C}legs heavy\u{201D} after Wednesday\u{2019}s run.\n\nTwo things for this week: keep Thursday\u{2019}s ride truly easy, and get to bed half an hour earlier before Saturday. If the legs still feel heavy on Friday, shorten Saturday by 20 minutes with Change on that session."),
        CoachMessage(role: .you, text: "And the swim on Monday?"),
        CoachMessage(role: .coach, text: "Keep it. It is short and easy, and swimming helps the legs recover. Focus on long, relaxed strokes rather than pace."),
    ]

    /* 2.53 pictures: a question about having been ill, the Coach's training answer, and the app's own doctor line under it. Invented. */
    public static let inventedIllQuestion = "I\u{2019}ve been sick for two weeks. How do I start again?"
    public static let inventedIllAnswer = "Welcome back. Start small: the first days are easy only and shorter, with no tests and nothing made up. The sessions that passed are gone, and that is fine.\n\nThe app\u{2019}s steps do this for you: about half your planned time first, then three quarters, then your plan again. If a day feels wrong, take the step again rather than push on."
}

extension Array where Element == CoachMessage {
    /* The newest 60 messages are kept on the device. */
    public func adding(_ m: CoachMessage) -> [CoachMessage] { Array((self + [m]).suffix(60)) }
}
