import Foundation

/*
 * 2.76 "Your week with Claude", part 2: what Claude writes, how it is checked, and his answer.
 * One insight, why it matters, the one session of next week where it counts, one question with answers to tap.
 */
public struct WeekLetter276: Codable, Equatable, Sendable {
    public var lead: WeekLead276
    /* The card's head. No figures. */
    public var insight: String
    /* The figures behind it, in words; "" when they failed the check. */
    public var seen: String
    public var matters: String
    public var next: WeekNext276?
    public var how: String
    public var question: String
    public var answers: [String]
    public var chart: WeekChart276?
    /* His answer, and what Claude said to it. */
    public var answer: String?
    public var reply: String?
    /* When he answered: another device waits a while for the reply before it offers Send again. */
    public var answeredAt: Date?

    public init(lead: WeekLead276, insight: String, seen: String, matters: String, next: WeekNext276?, how: String,
                question: String, answers: [String], chart: WeekChart276?, answer: String? = nil, reply: String? = nil) {
        self.lead = lead; self.insight = insight; self.seen = seen; self.matters = matters; self.next = next; self.how = how
        self.question = question; self.answers = answers; self.chart = chart; self.answer = answer; self.reply = reply
    }

    /* "Tuesday’s easy run" */
    public var nextTitle: String? { next.map { "\(WeekStudy276.dayName($0.day))\u{2019}s \($0.name)" } }

    /* Shown under the chart only where the chart does not already say it. */
    public var showsSeen: Bool { !seen.isEmpty && (chart == nil || lead == .block || lead == .steady) }

    /* The same week for a device that still has an older version: it knows lines and a question. */
    public var asLines: ClaudeReviewAnswer {
        ClaudeReviewAnswer(lines: [insight, seen, matters, nextTitle.map { how.isEmpty ? "" : "\($0): \(how)" } ?? ""].filter { !$0.isEmpty }, question: question)
    }
}

/*
 * 2.77: what Claude said about the one session of next week, for that session's own page. Only while it is still
 * the session Claude spoke of: open, today or later, in the week it was meant for, the same sport and kind, and
 * not on a day off. The app's own words (they stand in when Claude's failed the check) are in the Why line already.
 */
public enum WeekAdvice277 {
    public static func words(for s: RBSession, in reviews: [ClaudeSavedReview], today: String, offDays: Set<String> = []) -> String? {
        guard s.status == .open, s.day >= today, !offDays.contains(s.day) else { return nil }
        let week = PlanView.addDays(PlanView.weekStart(s.day), -7)
        // A star given or taken away does not make it another session.
        var other = s
        other.star.toggle()
        guard let letter = reviews.first(where: { $0.week == week })?.letter, let next = letter.next, !letter.how.isEmpty,
              next.session == s.id, next.sport == s.sport.rawValue, [WeekStudy276.kindName(s), WeekStudy276.kindName(other)].contains(next.name),
              letter.how.lowercased() != next.purpose?.lowercased() else { return nil }
        return letter.how
    }
}

public enum WeekAsk276 {
    public static let maxTokens = 6000

    public static let sentWords = "Your training numbers of the last 6 weeks, how you felt each morning, the name of your block, next week\u{2019}s plan and your answer to last week\u{2019}s question \u{2014} no names, no notes, and no pulse, sleep or other health numbers from Garmin. The minutes of a session may come from your watch. When you answer Claude\u{2019}s question, your answer is sent with them, unless the app finds illness or pain in it. It knows the usual words for that, not every way of saying it."

    public static let system = """
    WORDS: The sports are swim, bike, run, mobility and strength, in this order. Always say bike or bike session, never ride, rides or riding, also when the data say ride.
    You are an experienced triathlon coach talking to ONE amateur athlete over fifty at the end of his training week. He is preparing for a half-distance triathlon. He has already seen every figure of his week on screen. Your job is the part he cannot see for himself: what the week means and what to take into the next one.
    You get numbered facts (F1, F2 ...) that the app has worked out: this week, the weeks before it, the block he is in and next week's plan. The sums and comparisons are done. Do none yourself.
    Choose the ONE thing most worth his understanding this week. Prefer, in this order: a change against his own earlier weeks; how the week served what this block is for; a pattern in which sessions or days give way. If nothing stands out, say so plainly: a steady week is a finding (lead "steady"). Never dress a small difference up as a pattern. If F13 names something that stands out, start there unless last week led with the same.
    Reply with the JSON only.
    lead: effort, block, rhythm, mornings, long or steady.
    insight: the one thing, as you would say it to him across a table. One sentence, no figures, at most 70 characters. Not a count of what was done.
    seen: the figures that show it. One sentence, at most four figures, at most 120 characters. No cause.
    matters: what it means for this block or for race day. One sentence, at most 120 characters. Explain, do not instruct.
    session: the number (N1, N2 ...) of the ONE session of next week where this counts, from F10; "none" when F10 is missing.
    next: how to do that session as it is planned: an effort he can feel (breathing, talking, how he should finish), not a new figure. One or two short sentences, at most 130 characters. The app writes its day and name above it, so do not repeat them. Never change the plan: no moving, shortening, dropping, adding or swapping.
    question: one question only he can answer, whose answer would change how he does next week. About a cause, a circumstance or a choice, never "how do you feel about it". At most 100 characters, ends with a question mark.
    answers: two or three short answers he could tap, at most 28 characters each, truly different from each other.
    uses: for seen and matters, the numbers of the facts you used (for example F5). Write every count as a figure, never as a word, and exactly as it stands in one of those facts.
    RULES
    A session not done is gone for good. Never say or hint that it should be made up, that he is behind, or that anything is owed. Speak of what comes next.
    Days off are not missed sessions. Do not comment on them or on why.
    No praise, no cheering, no blame, no grade for the week, no exclamation marks. Say "you".
    You are not a doctor: nothing about his health or what goes on in his body. You may say WHEN he felt tired, never WHY.
    Never promise or guess a race result, and never say he is getting faster or slower.
    Plain British English, short everyday words, no training terms beyond those in the facts.
    The app takes out any part with one of these words, also inside a longer word, so never write them: \(ClaudeWords.avoid). It also takes out links and signs such as # or *.
    """

    // MARK: the requests

    private static func request(_ schema: [String: Any], system: String, user: String) -> Data {
        let root: [String: Any] = [
            "model": ClaudePick.model,
            "max_tokens": maxTokens,
            "fallbacks": "default",
            "output_config": ["effort": "medium", "format": ["type": "json_schema", "schema": schema]],
            "system": system,
            "messages": [["role": "user", "content": user]],
        ]
        return (try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys])) ?? Data()
    }

    public static func body(_ study: WeekStudy276) -> Data {
        let text: [String: Any] = ["type": "string"], list: [String: Any] = ["type": "array", "items": ["type": "string"]]
        let uses: [String: Any] = ["type": "object", "properties": ["seen": list, "matters": list],
                                   "required": ["seen", "matters"], "additionalProperties": false]
        let schema: [String: Any] = [
            "type": "object",
            "properties": ["lead": ["type": "string", "enum": WeekLead276.allCases.map(\.rawValue)],
                           "insight": text, "seen": text, "matters": text,
                           "session": ["type": "string", "enum": study.next.map(\.number) + ["none"]],
                           "next": text, "question": text, "answers": list, "uses": uses],
            "required": ["lead", "insight", "seen", "matters", "session", "next", "question", "answers", "uses"],
            "additionalProperties": false,
        ]
        return request(schema, system: system, user: study.text)
    }

    // MARK: illness and pain stay on the device

    private static let body: Set<String> = ["knee", "knees", "calf", "calves", "ankle", "ankles", "achilles", "hamstring", "hamstrings", "hip", "hips", "shin", "shins",
                                            "shoulder", "shoulders", "stomach", "foot", "feet", "heel", "heels", "toe", "toes", "neck", "groin", "quad", "quads", "glute", "glutes",
                                            "elbow", "elbows", "wrist", "wrists", "rib", "ribs", "strain", "strained", "sprain", "sprained", "cramp", "cramps", "cramping",
                                            "sore", "soreness", "muscle", "muscles", "tendon", "tendons", "blister", "blisters", "dizzy", "migraine", "surgery"]
    private static let bodyPhrases = ["my back", "lower back", "upper back", "bad back", "back was", "back is", "stiff back", "a bug", "had an operation", "my operation"]

    /* The app's own gate, and the parts of the body people name instead of saying pain. */
    public static func gate(_ text: String) -> ClaudeAsk.IllnessGate {
        let g = ClaudeAsk.gate(text)
        if g != .open { return g }
        let words = text.lowercased().split { !$0.isLetter }.map(String.init)
        if words.contains(where: body.contains) || (holds(text, bodyPhrases) && !holds(text, ["bug in"])) { return .doctor }
        return .open
    }

    // MARK: the check, part by part

    static let gone = ["make up", "making up", "made up for", "catch up", "catching up", "behind", "owe", "should have", "back on track"]
    static let cheer = ["good week", "great week", "great job", "solid", "strong week", "nice", "keep it up", "nailed", "smashed", "crushed"]
    /* A change of the plan. The reply may say "instead" or "extra" (extra care), a session's own line may not. */
    static let planChanges = ["move", "moving", "swap", "swapping", "skip", "skipping", "shorten", "shortening", "drop", "dropping", "leave out", "replace", "replacing",
                              "postpone", "cancel", "cut it", "cut the", "cut short", "longer than planned", "shorter than planned"]
    static let changes = planChanges + ["add", "adding", "extra", "instead"]
    static let counts = ["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
    static let causes = ["because", "caused", "due to"]

    static func holds(_ text: String, _ words: [String]) -> Bool {
        let t = " " + text.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : " " }.joined()
            .split(separator: " ").joined(separator: " ") + " "
        return words.contains { t.contains(" " + $0 + " ") }
    }

    /* Always bike, never ride, whatever came back. */
    static func bike(_ text: String) -> String {
        [("(^|[.:;] )Ride\\b", "$1Bike"), ("(?i)\\b(to|you|and|then|or) ride\\b", "$1 bike"), ("(?i)\\bbike rides\\b", "bike sessions"), ("(?i)\\bbike ride\\b", "bike session"), ("(?i)\\brides\\b", "bike sessions"),
         ("(?i)\\bride\\b", "bike session"), ("(?i)\\briding\\b", "biking")]
            .reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1, options: .regularExpression) }
    }

    /* Plain, short enough, nothing owed, no praise; "" when it may not be shown. */
    static func clean(_ raw: String, _ longest: Int) -> String {
        let t = bike(ClaudeWords.oneLine(raw))
        guard t.count <= longest, !t.contains("!"), ClaudeWords.passes(t), !holds(t, gone), !holds(t, cheer) else { return "" }
        return t
    }

    /*
     * Each part is judged alone and left out when it fails; a figure must stand in a fact the part names. Nil (nothing
     * shown) without an insight and at least one of its two reasons, or when no comparing fact stands behind it.
     */
    public static func accepted(_ r: Raw, study: WeekStudy276) -> WeekLetter276? {
        guard let lead = WeekLead276(rawValue: r.lead) else { return nil }
        let block = study.fact("F2").map { $0.text.components(separatedBy: ", week ")[0] } ?? ""
        func figures(_ text: String, _ uses: [String]) -> Bool {
            let known = uses.compactMap { study.fact($0)?.text }.joined(separator: " ") + " " + block
            return ClaudeWords.numbers(in: text).isSubset(of: ClaudeWords.numbers(in: known))
        }
        let named = Set(r.usesSeen + r.usesMatters)
        let needs: [WeekLead276: Set<String>] = [.effort: ["F4", "F5"], .rhythm: ["F7"], .mornings: ["F8"], .long: ["F6"], .block: ["F2", "F9"]]
        if let need = needs[lead], need.isDisjoint(with: named.filter { study.fact($0) != nil }) { return nil }

        let insight = clean(r.insight, 85)
        guard !insight.isEmpty, ClaudeWords.numbers(in: insight).isSubset(of: ClaudeWords.numbers(in: block)) else { return nil }
        // The app has said which way it went; the words may not say the opposite.
        if lead == .effort, let turn = study.effortTurn, turn != 0,
           holds(insight, turn > 0 ? ["easier", "lighter", "lower"] : ["harder", "higher", "heavier"]) { return nil }

        var seen = clean(r.seen, 135)
        if !figures(seen, r.usesSeen) || ClaudeWords.numbers(in: seen).count > 5 || holds(seen, counts) || holds(seen, causes) { seen = "" }
        var matters = clean(r.matters, 135)
        if !figures(matters, r.usesMatters) { matters = "" }
        guard !seen.isEmpty || !matters.isEmpty else { return nil }

        let next = study.next.first { $0.number == r.session } ?? study.next.first { $0.number == study.pick }
        var how = clean(r.next, 150)
        // Only the figures of that very session, and never a change of the plan. Then the app's own words stand in.
        let line = study.fact("F10")?.text.components(separatedBy: " | ").first { $0.contains("\(next?.number ?? "-") = ") } ?? ""
        if next?.number != r.session || holds(how, changes) || !ClaudeWords.numbers(in: how).isSubset(of: ClaudeWords.numbers(in: line)) { how = "" }
        if how.isEmpty, let p = next?.purpose { how = p.prefix(1).uppercased() + p.dropFirst() }

        var question = clean(r.question, 115)
        let everything = study.text
        if !question.hasSuffix("?") || !ClaudeWords.numbers(in: question).isSubset(of: ClaudeWords.numbers(in: everything)) || gate(question) != .open { question = "" }
        var answers: [String] = []
        for a in r.answers.map({ clean($0, 32) }) where !a.isEmpty && !answers.contains(a) && gate(a) == .open { answers.append(a) }
        if question.isEmpty || answers.count < 2 { answers = [] }
        return WeekLetter276(lead: lead, insight: insight, seen: seen, matters: matters, next: how.isEmpty ? nil : next, how: how,
                             question: question, answers: Array(answers.prefix(3)), chart: study.charts[lead])
    }

    public struct Raw: Equatable, Sendable {
        public var lead, insight, seen, matters, session, next, question: String
        public var answers, usesSeen, usesMatters: [String]
    }

    /* The JSON inside an answer; nil after a refusal or a cut-off. */
    static func inner(_ data: Data) -> [String: Any]? {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let stop = root["stop_reason"] as? String, stop == "end_turn" || stop == "stop_sequence",
              let blocks = root["content"] as? [[String: Any]],
              let text = blocks.first(where: { ($0["type"] as? String) == "text" })?["text"] as? String else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any]
    }

    public static func read(_ data: Data, study: WeekStudy276) -> WeekLetter276? {
        guard let j = inner(data) else { return nil }
        func s(_ k: String) -> String { j[k] as? String ?? "" }
        let uses = j["uses"] as? [String: Any] ?? [:]
        return accepted(Raw(lead: s("lead"), insight: s("insight"), seen: s("seen"), matters: s("matters"), session: s("session"), next: s("next"),
                            question: s("question"), answers: j["answers"] as? [String] ?? [],
                            usesSeen: uses["seen"] as? [String] ?? [], usesMatters: uses["matters"] as? [String] ?? []), study: study)
    }

    // MARK: his answer

    static let replySystem = """
    \(system.components(separatedBy: "\n")[0])
    You are an experienced triathlon coach. You told ONE amateur athlete over fifty what his training week means and asked him one question. He has answered. Say what his answer changes in how he does the session you named, or in how he should read his week. If it changes nothing, say so.
    Reply with the JSON only: {"reply": "..."}. At most two short sentences, at most 200 characters, in plain British English. No question. Do not change his plan: no moving, shortening, dropping, adding or swapping; he can talk about that in the Coach.
    A session not done is gone for good: never make it up. No praise, no blame, no exclamation marks. You are not a doctor: nothing about his health. Use only figures that stand in what you are given.
    Never write one of these words, also inside a longer word: \(ClaudeWords.avoid). No links, no signs such as # or *.
    """

    public static func replyBody(_ letter: WeekLetter276, answer: String, study: WeekStudy276) -> Data {
        let user = study.text + "\n\nYou told him: " + letter.asLines.lines.joined(separator: " ") + "\nYou asked: " + letter.question + "\nHis answer: " + answer
        return request(["type": "object", "properties": ["reply": ["type": "string"]], "required": ["reply"], "additionalProperties": false],
                       system: replySystem, user: user)
    }

    public static func readReply(_ data: Data, letter: WeekLetter276, answer: String, study: WeekStudy276) -> String? {
        guard let raw = inner(data)?["reply"] as? String else { return nil }
        let t = clean(raw, 260)
        let known = study.text + " " + letter.asLines.lines.joined(separator: " ") + " " + answer
        // The plan is not changed here, and there is no place to answer a second question.
        guard !t.contains("?"), !holds(t, planChanges) else { return nil }
        guard !t.isEmpty, ClaudeWords.numbers(in: t).isSubset(of: ClaudeWords.numbers(in: known)) else { return nil }
        return t
    }

    /* His own words, one line; nil when nothing is left. */
    public static func cleanAnswer(_ raw: String) -> String? {
        ClaudeAsk.cleanQuestion(raw).map { String($0.prefix(160)) }
    }

    /* What the Coach is told when he goes on talking there. */
    public static func about(_ letter: WeekLetter276, week: String) -> String {
        "He comes from your look back at his week of \(week). You wrote: " + letter.asLines.lines.joined(separator: " ")
            + (letter.question.isEmpty ? "" : " You asked: \(letter.question)") + (letter.answer.map { gate($0) == .open ? " He answered: \($0)" + (letter.reply.map { " You replied: \($0)" } ?? "") : "" } ?? "")
    }

    /* DEBUG pictures: invented, never his. */
    public static let invented = WeekLetter276(
        lead: .effort, insight: "Your easy sessions are no longer easy.",
        seen: "They felt like a 5 this week, up from 3 and 4 in the weeks before; the plan asks for 3.",
        matters: "Base 3 builds endurance at low effort. At 5 you train something else, and have less left for the long bike.",
        next: WeekNext276(number: "N2", session: "invented", day: "2026-09-22", sport: "run", name: "easy run", purpose: nil),
        how: "Slow down until you can talk in full sentences. Finish feeling you could go again.",
        question: "What pushed the easy sessions up?", answers: ["Trained with others", "Hilly route", "It felt easy to me"],
        chart: WeekChart276(bars: [("", 3), ("", 4), ("", 3), ("now", 5)].map { .init(label: $0.0, text: "\($0.1)", height: Double($0.1) / 10, strong: $0.0 == "now") },
                            line: 0.3, title: "Easy sessions felt like 5 of 10", note: "The line is this week\u{2019}s plan: 3."))
    public static let inventedReply = "Then let the hills be slow. Walk the steep parts, and judge the run by your breathing, not your pace."
}
