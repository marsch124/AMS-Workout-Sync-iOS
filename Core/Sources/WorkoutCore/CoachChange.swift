import Foundation

/*
 * 2.39 Coach change cards.
 *
 * Claude may end an answer with ONE block
 *   <plan-change>{"headline":"…","moves":[{"move":"shorten","session":"KEY","minutes":40}, …]}</plan-change>
 * The app takes the block out of the words, turns it into rule-book moves
 * (the move menu M1–M7 only), works out before → after per session, and
 * checks the rule book's hard limits. The card shows it; nothing changes
 * until he taps Apply; one Undo puts it all back.
 */

public struct CoachRow: Codable, Equatable, Sendable {
    public var key: String
    public var before: String
    public var after: String
    public init(key: String, before: String, after: String) { self.key = key; self.before = before; self.after = after }
}

public struct CoachCard: Codable, Equatable, Sendable {
    public enum State: String, Codable, Sendable { case open, applied, cancelled, undone }
    public var headline: String
    public var moves: [Move]
    public var rows: [CoachRow]
    /* One plain line when a rule is broken: then no Apply. */
    public var broken: String?
    public var state: State
    public var changeIDs: [String]
    /* The sessions as they stood when the card was made: Apply refuses when they moved since. */
    public var snapshot: [RBSession]

    public init(headline: String, moves: [Move], rows: [CoachRow], broken: String?, snapshot: [RBSession],
                state: State = .open, changeIDs: [String] = []) {
        self.headline = headline; self.moves = moves; self.rows = rows; self.broken = broken
        self.snapshot = snapshot; self.state = state; self.changeIDs = changeIDs
    }

    public var canApply: Bool { state == .open && broken == nil }
}

public enum CoachChange {
    public static let open = "<plan-change>"
    public static let close = "</plan-change>"
    public static let horizonDays = 14
    public static let changedSince = "Your plan has changed since; ask the Coach again."
    public static let notAllowedPrefix = "Not allowed: "

    public static func why(_ headline: String) -> String { "Coach: " + headline }

    /* What Claude is told about cards. */
    public static let instructions = """
    CHANGE CARDS: When he asks for a change, or a change would clearly help, you may end your answer with ONE block, exactly:
    <plan-change>{"headline":"Thu bike 60 → 40 min","moves":[ … ]}</plan-change>
    The app shows it as a card with Cancel and Apply; nothing changes until he taps Apply. Use only these moves, naming sessions by their key from the list "Sessions you may change":
    {"move":"drop","session":KEY} = rest instead · {"move":"shorten","session":KEY,"minutes":N} (fewer minutes only) · {"move":"easier","session":KEY} (optional "instead":"row" or "spin") · {"move":"moveDay","session":KEY,"day":"yyyy-mm-dd"} (same plan week, never a Friday) · {"move":"swap","session":KEY,"easy":KEY2} (exchange days with a later easy session) · {"move":"restDay","day":"yyyy-mm-dd"} · {"move":"easyWeek","from":"yyyy-mm-dd","week":N}.
    Never make a session longer or harder, never touch a past, done or missed session. The headline is at most 60 characters. In your words, say what the card does in one sentence; never show the block's text otherwise. Only one block per answer, and none when no change is needed.
    """

    /* The changeable sessions as Claude sees them: key, day, sport, minutes, zone; never titles. */
    public static func sessionsText(_ input: RuleBookInput) -> String {
        let last = PlanView.addDays(input.today, horizonDays)
        let rows = input.sessions.filter { $0.day >= input.today && $0.day <= last && $0.counts && $0.status == .open }
        guard !rows.isEmpty else { return "Sessions you may change: none." }
        return (["Sessions you may change (key | day | sport | minutes | zone | plan week):"] + rows.map {
            "\($0.id) | \($0.day) \(dayName($0.day)) | \($0.sport.rawValue) | \($0.plannedMin) | \($0.intensity) | \($0.originalWeek)"
        }).joined(separator: "\n")
    }

    // MARK: reading the answer

    /* The words without the block, and the block's JSON if there is one. */
    public static func split(_ answer: String) -> (text: String, block: String?) {
        guard let a = answer.range(of: open), let b = answer.range(of: close, range: a.upperBound..<answer.endIndex) else {
            if let a = answer.range(of: open) {
                // A half block (cut off): drop it, no card.
                return (String(answer[..<a.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines), nil)
            }
            return (answer, nil)
        }
        let json = String(answer[a.upperBound..<b.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        // Only one card per answer: any later block is dropped from the words too.
        let text = split(String(answer[..<a.lowerBound]) + String(answer[b.upperBound...])).text.trimmingCharacters(in: .whitespacesAndNewlines)
        return (text, json)
    }

    /* The block as moves and a headline; nil when it cannot be read or holds a move off the menu. */
    public static func parse(_ json: String) -> (headline: String, moves: [Move])? {
        guard let data = json.data(using: .utf8),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let list = root["moves"] as? [[String: Any]], !list.isEmpty, list.count <= 7 else { return nil }
        var moves: [Move] = []
        for m in list {
            let s = m["session"] as? String
            switch m["move"] as? String {
            case "drop": guard let s else { return nil }; moves.append(.drop(session: s))
            case "shorten":
                guard let s, let n = (m["minutes"] as? NSNumber)?.intValue, n > 0 else { return nil }
                moves.append(.shorten(session: s, minutes: n))
            case "easier":
                guard let s else { return nil }
                let instead: RBSubstitute? = (m["instead"] as? String).flatMap { $0 == "row" ? .row : $0 == "spin" ? .easySpin : nil }
                moves.append(.makeEasier(session: s, instead: instead))
            case "moveDay":
                guard let s, let d = m["day"] as? String, parseDayKey(d) != nil else { return nil }
                moves.append(.moveToDay(session: s, day: d))
            case "swap":
                guard let s, let e = m["easy"] as? String else { return nil }
                moves.append(.swapWithNextEasy(session: s, easy: e))
            case "restDay":
                guard let d = m["day"] as? String, parseDayKey(d) != nil else { return nil }
                moves.append(.extraRestDay(day: d))
            case "easyWeek":
                guard let d = m["from"] as? String, parseDayKey(d) != nil, let w = (m["week"] as? NSNumber)?.intValue else { return nil }
                moves.append(.bringEasyWeekForward(from: d, easyWeek: w))
            default: return nil
            }
        }
        let head = ClaudeWords.oneLine((root["headline"] as? String) ?? "").prefix(60)
        return (head.isEmpty ? "A change to your plan" : String(head), moves)
    }

    // MARK: judging

    /* "Thu 17 Dec · Bike · 40 min · easy" or "Rest (your choice)". */
    public static func describe(_ s: RBSession?) -> String {
        guard let s else { return "—" }
        if s.dropped { return dayName(s.day) + " " + shortDay(s.day) + " · " + SuggestionApply.restTitle }
        var out = dayName(s.day) + " " + shortDay(s.day) + " · " + sportWord(s.sport) + " · \(s.plannedMin) min"
        if s.intensity == RuleBook.easyIntensity || s.intensity == RuleBook.easyStrength { out += " · easy" }
        return out
    }

    static func sportWord(_ s: RBSport) -> String {
        switch s.rawValue { case "other": return "Row"; default: return s.rawValue.prefix(1).uppercased() + s.rawValue.dropFirst() }
    }

    static func dayName(_ day: String) -> String { ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][max(0, min(6, RuleBook.weekday(day)))] }

    static func shortDay(_ day: String) -> String {
        guard let d = parseDayKey(day) else { return day }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "d MMM"
        return f.string(from: d)
    }

    /* The first reason the moves may not be applied, in plain words; nil when they may. */
    public static func problem(_ moves: [Move], input: RuleBookInput) -> String? {
        let after: [RBSession]
        do { after = try RuleBook.apply(moves, to: input.sessions, input: input) } catch RuleBookMoveError.noSession {
            return "the Coach named a session that is not in your plan."
        } catch {
            return "a done or missed session cannot be changed."
        }
        let old = Dictionary(input.sessions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func top(_ x: RBSession) -> Int {
            x.sport == .strength ? (RuleBook.zones(x.intensity).rpeTop ?? 0) : (RuleBook.zones(x.intensity).top ?? 0)
        }
        for a in after {
            guard let b = old[a.id] else {
                if a.day < input.today { return "nothing before today can change." }
                continue
            }
            if a == b { continue }
            if b.day < input.today || a.day < input.today { return "nothing before today can change." }
            if b.status == .done || b.status == .missed { return "a done or missed session cannot be changed." }
            if !a.dropped, a.plannedMin > b.plannedMin { return "the Coach may only make a session shorter, never longer." }
            if !a.dropped, top(a) > top(b) { return "the Coach may only make a session easier, never harder." }
        }
        for case .shorten(let id, let n) in moves where (old[id]?.plannedMin ?? 0) <= n {
            return "the Coach may only make a session shorter, never longer."
        }
        let failures = RuleBook.limitFailures(moves, trigger: .t1, input: input).filter { $0.limit != .l11 && $0.limit != .l12 }
        if let f = failures.first { return f.reason.prefix(1).lowercased() + f.reason.dropFirst() }
        guard let edits = try? SuggestionApply.edits(for: moves, input: input), !edits.isEmpty else {
            return "it would not change anything."
        }
        return nil
    }

    /* The card for a block, judged on the plan as it is now. */
    public static func card(headline: String, moves: [Move], input: RuleBookInput) -> CoachCard {
        let broken = problem(moves, input: input)
        let touched = SuggestionApply.touched(moves, input: input) ?? []
        var rows: [CoachRow] = []
        if let after = try? RuleBook.apply(moves, to: input.sessions, input: input) {
            let new = Dictionary(after.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let known = Set(input.sessions.map(\.id))
            for b in touched { rows.append(CoachRow(key: b.id, before: describe(b), after: describe(new[b.id]))) }
            for a in after where !known.contains(a.id) { rows.append(CoachRow(key: a.id, before: "—", after: describe(a))) }
        }
        if rows.isEmpty {
            rows = moves.flatMap(\.sessionIDs).map { id in CoachRow(key: id, before: describe(input.sessions.first { $0.id == id }), after: "—") }
        }
        return CoachCard(headline: headline, moves: moves, rows: rows,
                         broken: broken.map { notAllowedPrefix + $0 }, snapshot: touched)
    }

    /* Apply only when the sessions stand as they did and nothing is broken now. */
    public static func stillFits(_ card: CoachCard, input: RuleBookInput) -> Bool {
        guard card.canApply, let now = SuggestionApply.touched(card.moves, input: input) else { return false }
        return now == card.snapshot && problem(card.moves, input: input) == nil
    }
}
