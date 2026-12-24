import Foundation

/*
 * 2.39 Coach change cards.
 *
 * Claude may end an answer with ONE block
 *   <plan-change>{"headline":"…","moves":[{"move":"shorten","session":"KEY","minutes":40}, …]}</plan-change>
 * The app takes the block out of the words, turns it into rule-book moves
 * (the move menu M1–M7 only), works out before → after per session, and
 * checks the rule book's hard limits. The card shows it; nothing changes
 * until he taps Change my plan; one Undo puts it all back.
 *
 * 2.53 (A7): while he rests after an illness, or the Stop sign is on, a card
 * that only turns sessions INTO rest (drop, rest day) is allowed — before, it
 * was refused with "Rest until …", three times in his own chat. Anything else
 * stays refused then, with a reason that says what is allowed. Claude is told
 * never to send him to a button: a refused card shows its reason and no
 * Change my plan.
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
    /* 2.40: one short line — which of his numbers or notes led to it. */
    public var why: String?
    public var moves: [Move]
    public var rows: [CoachRow]
    /* One plain line when a rule is broken: then no Apply. */
    public var broken: String?
    public var state: State
    public var changeIDs: [String]
    /* The sessions as they stood when the card was made: Apply refuses when they moved since. */
    public var snapshot: [RBSession]
    /* 2.41: the plan week's minutes before → after, when the card changes minutes. */
    public var weekLine: String?
    /* 2.42: the device it was applied on ("iPhone", "Mac", "iPad"), so another device can say so. */
    public var appliedOn: String?

    public init(headline: String, moves: [Move], rows: [CoachRow], broken: String?, snapshot: [RBSession],
                state: State = .open, changeIDs: [String] = [], why: String? = nil) {
        self.why = why; self.headline = headline; self.moves = moves; self.rows = rows; self.broken = broken
        self.snapshot = snapshot; self.state = state; self.changeIDs = changeIDs
    }

    /* 2.41: how he answered this card, in words for the Coach; nil while still open. */
    public var answerWords: String? {
        switch state {
        case .open: return nil
        case .applied: return "taken and kept"
        case .cancelled: return "not taken: he kept his plan"
        case .undone: return "taken, then undone"
        }
    }

    public var canApply: Bool { state == .open && broken == nil }

    /*
     * 2.42: may this device offer Undo? Apply's changes live in the plan's own
     * list of changes, which travels with the plan, so Undo works on every
     * device — once the plan has arrived there. Never a dead button.
     */
    public enum UndoReadiness: Equatable, Sendable {
        /* Every change is in this device's plan and may be undone. */
        case ready
        /* The plan with these changes has not reached this device yet. */
        case notArrived
        /* Undone already, on another device or under Plan changes. */
        case undoneElsewhere
        /* Something changed the same sessions since: Undo would undo more than this card. */
        case changedAgain
    }

    public func undoReadiness(in book: PlanBook) -> UndoReadiness {
        guard !changeIDs.isEmpty else { return .notArrived }
        let known = changeIDs.compactMap { id in book.changes.first { $0.id == id } }
        if known.count < changeIDs.count { return .notArrived }
        if known.allSatisfy(\.undone) { return .undoneElsewhere }
        if known.contains(where: \.undone) || !changeIDs.allSatisfy({ book.canUndo($0) }) { return .changedAgain }
        return .ready
    }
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
    The app shows it as a card with the buttons \(RuleBookWords.keepMyPlan) and \(RuleBookWords.takeIt); nothing changes until he taps \(RuleBookWords.takeIt). If you name a button, use those two names and no other. The app checks every card against its rules: if the app refuses a card it shows the reason, and that card has no \(RuleBookWords.takeIt) button. So never tell him to tap a button: say in one sentence what the card would change, and that the card shows it. While he is resting after an illness or the Stop sign is on, the only card the app accepts turns sessions into rest (drop or restDay). Use only these moves, naming sessions by their key from the list "Sessions you may change":
    {"move":"drop","session":KEY} = rest instead · {"move":"shorten","session":KEY,"minutes":N} (fewer minutes only) · {"move":"easier","session":KEY} (optional "instead":"row" or "spin") · {"move":"moveDay","session":KEY,"day":"yyyy-mm-dd"} (same plan week, never a Friday) · {"move":"swap","session":KEY,"easy":KEY2} (exchange days with a later easy session) · {"move":"restDay","day":"yyyy-mm-dd"} · {"move":"easyWeek","from":"yyyy-mm-dd","week":N} · {"move":"longer","session":KEY,"minutes":N} (more minutes) · {"move":"harder","session":KEY,"zone":"Z3–Z4"} (a zone like Z2, Z3–Z4, or "RPE 7" for strength) · {"move":"add","sport":"swim|bike|run|strength","day":"yyyy-mm-dd","minutes":N,"zone":"Z2"}.
    Add "why": one short line (at most 120 characters) naming the numbers or notes that led to it, e.g. "Sleep under 6 h three nights, HRV 41 (usual 52)". Make sessions longer, harder or add one only when his numbers and notes say he is fresh; the rule book (Friday rest, no two hard days in a row, the starred hard sessions) still applies, and the week may never go over its planned minutes: to add minutes, take the same from another session that week on the same card. Never touch a past, done or missed session. The headline is at most 60 characters. In your words, say what the card does in one sentence; never show the block's text otherwise. Only one block per answer, and none when no change is needed.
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
    public static func parse(_ json: String) -> (headline: String, moves: [Move], why: String?)? {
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
            case "longer":
                guard let s, let n = (m["minutes"] as? NSNumber)?.intValue, n > 0, n <= 600 else { return nil }
                moves.append(.lengthen(session: s, minutes: n))
            case "harder":
                guard let s, let z = m["zone"] as? String, validZone(z) else { return nil }
                moves.append(.setIntensity(session: s, intensity: z))
            case "add":
                guard let sp = (m["sport"] as? String).flatMap(RBSport.init(rawValue:)), [.swim, .bike, .run, .strength].contains(sp),
                      let d = m["day"] as? String, parseDayKey(d) != nil,
                      let n = (m["minutes"] as? NSNumber)?.intValue, n >= 10, n <= 600,
                      let z = m["zone"] as? String, validZone(z) else { return nil }
                moves.append(.addSession(sport: sp, day: d, minutes: n, intensity: z))
            default: return nil
            }
        }
        let head = ClaudeWords.oneLine((root["headline"] as? String) ?? "").prefix(60)
        let why = ClaudeWords.oneLine((root["why"] as? String) ?? "").prefix(140)
        return (head.isEmpty ? "A change to your plan" : String(head), moves, why.isEmpty ? nil : String(why))
    }

    // MARK: judging

    /* "Z2", "Z3–Z4", "RPE 7": something the rule book can read. */
    static func validZone(_ z: String) -> Bool {
        let r = RuleBook.zones(z); return r.top != nil || r.rpeTop != nil
    }

    /* "Thu 17 Dec · Bike · 40 min · easy" or "Rest (your choice)". */
    public static func describe(_ s: RBSession?) -> String {
        guard let s else { return "—" }
        if s.dropped { return dayName(s.day) + " " + shortDay(s.day) + " · " + SuggestionApply.restTitle }
        var out = dayName(s.day) + " " + shortDay(s.day) + " · " + sportWord(s.sport) + " · \(s.plannedMin) min"
        if s.intensity == RuleBook.easyIntensity || s.intensity == RuleBook.easyStrength { out += " · easy" }
        else if !s.intensity.isEmpty, s.intensity != "—" { out += " · " + s.intensity }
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

    /* 2.53: a card that only turns sessions into rest ("rest instead", "a rest day"). */
    public static func restOnly(_ moves: [Move]) -> Bool {
        !moves.isEmpty && moves.allSatisfy {
            switch $0 {
            case .drop, .extraRestDay: return true
            default: return false
            }
        }
    }

    /* 2.53: why a card that is more than rest is refused while he rests / while the Stop sign is on (after "Not allowed: "). */
    public static let restingWords = "while you rest, a card can only turn sessions into rest."
    public static let pausedWords = "while the Stop sign is on, a card can only turn sessions into rest."

    /* The first reason the moves may not be applied, in plain words; nil when they may. */
    public static func problem(_ moves: [Move], input: RuleBookInput) -> String? {
        let after: [RBSession]
        do { after = try RuleBook.apply(moves, to: input.sessions, input: input) } catch RuleBookMoveError.noSession {
            return "the Coach named a session that is not in your plan."
        } catch {
            return "a done or missed session cannot be changed."
        }
        let old = Dictionary(input.sessions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for a in after {
            guard let b = old[a.id] else {
                if a.day < input.today { return "nothing before today can change." }
                continue
            }
            if a == b { continue }
            if b.day < input.today || a.day < input.today { return "nothing before today can change." }
            if b.status == .done || b.status == .missed { return "a done or missed session cannot be changed." }
        }
        // 2.48: on the way back after illness (and while ill) the Coach may make things lighter, never longer, harder or more.
        let step = RuleBook.ladderStep(input).step
        if [.rest, .easyDays, .cold, .week1, .week2, .paused, .outLong].contains(step) {
            for m in moves {
                switch m {
                case .lengthen, .setIntensity, .addSession:
                    return "nothing gets longer, harder or added while you are ill, paused or on the way back."
                default: break
                }
            }
        }
        // A new session only inside a plan week that has a minute limit, and never in an easy, race or wrap-up week.
        for case .addSession(_, let day, _, _) in moves {
            let w = input.week(of: day)
            guard input.weekCaps[w] != nil, let week = input.weeks.first(where: { $0.number == w }) else {
                return "a new session must be inside your plan."
            }
            if week.isTaper || [.easy, .race, .wrapup, .peak2].contains(week.tag) { return "no new session in an easy, taper or race week." }
        }
        for case .shorten(let id, let n) in moves where (old[id]?.plannedMin ?? 0) <= n {
            return "shorter must mean fewer minutes than planned."
        }
        for case .lengthen(let id, let n) in moves where (old[id]?.plannedMin ?? Int.max) >= n {
            return "longer must mean more minutes than planned."
        }
        // 2.53: while he rests (or the Stop sign is on) a card may turn sessions INTO rest, and nothing else.
        // Such a card is judged as the illness steps' own cards are: L10 ("rest until …") and the Monday-swim
        // rule do not stand in the way of resting; a simulation, the race and race week stay protected.
        let resting = step == .rest || step == .paused
        if resting, !restOnly(moves) { return step == .paused ? pausedWords : restingWords }
        let failures = RuleBook.limitFailures(moves, trigger: resting ? .section5 : .t1, input: input)
            .filter { $0.limit != .l11 && $0.limit != .l12 && $0.limit != .l7 && !(resting && ($0.limit == .l10 || $0.limit == .l9)) }
        if let f = failures.first { return f.reason.prefix(1).lowercased() + f.reason.dropFirst() }
        guard let edits = try? SuggestionApply.edits(for: moves, input: input), !edits.isEmpty else {
            return "it would not change anything."
        }
        return nil
    }

    /* The card for a block, judged on the plan as it is now. */
    public static func card(headline: String, moves: [Move], input: RuleBookInput, why: String? = nil) -> CoachCard {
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
        var c = CoachCard(headline: headline, moves: moves, rows: rows,
                          broken: broken.map { notAllowedPrefix + $0 }, snapshot: touched, why: why)
        c.weekLine = weekLine(moves, input: input)
        return c
    }

    /* 2.41, 2.49 in the week card's style: "Week: 6h 57m → 6h 40m" for each plan week whose sessions change minutes; nil when no minutes change. */
    public static func weekLine(_ moves: [Move], input: RuleBookInput) -> String? {
        guard let after = try? RuleBook.apply(moves, to: input.sessions, input: input) else { return nil }
        func counted(_ s: RBSession) -> Int { s.counts ? s.plannedMin : 0 }
        let old = Dictionary(input.sessions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var weeks = Set<Int>()
        for a in after {
            guard let b = old[a.id] else { weeks.insert(input.week(of: a.day)); continue }
            if counted(a) != counted(b) || input.week(of: a.day) != input.week(of: b.day) { weeks.insert(input.week(of: a.day)); weeks.insert(input.week(of: b.day)) }
        }
        guard !weeks.isEmpty else { return nil }
        let parts = weeks.sorted().map { w -> String in
            let before = input.sessions.filter { input.week(of: $0.day) == w }.map(counted).reduce(0, +)
            let now = after.filter { input.week(of: $0.day) == w }.map(counted).reduce(0, +)
            return (weeks.count == 1 ? "Week" : "Week \(w)") + ": \(WeekPace.duration(Double(before) * 60)) \u{2192} \(WeekPace.duration(Double(now) * 60))"
        }
        return parts.joined(separator: " \u{00B7} ")
    }

    /* 2.41: his answers to the Coach's past cards, oldest first, so it learns what he accepts. */
    public static let choicesKept = 12
    public static func pastChoices(_ chat: [CoachMessage]) -> String? {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "d MMM"
        let lines = chat.compactMap { m -> String? in
            guard let c = m.card else { return nil }
            // 2.53: a card the app refused had no button; the Coach learns why, so it does not send the same again.
            if let b = c.broken, c.state != .applied, c.state != .undone {
                return "- " + f.string(from: m.at) + ", \"" + c.headline + "\": refused by the app (" + refusal(b) + ")"
            }
            guard let a = c.answerWords else { return nil }
            return "- " + f.string(from: m.at) + ", \"" + c.headline + "\": " + a
        }.suffix(choicesKept)
        guard !lines.isEmpty else { return nil }
        return "His answers to your past change cards, oldest first. Learn from them: suggest more like the ones he kept, fewer like the ones he did not take or undid, and never repeat a change he turned down unless his numbers changed. A card marked \"refused by the app\" broke a rule and gave him no choice: do not send the same again:\n" + lines.joined(separator: "\n")
    }

    /* "Not allowed: rest until …." → "rest until …" */
    static func refusal(_ broken: String) -> String {
        var s = broken.hasPrefix(notAllowedPrefix) ? String(broken.dropFirst(notAllowedPrefix.count)) : broken
        while let last = s.last, last == "." || last == " " { s.removeLast() }
        return s
    }

    /* Apply only when the sessions stand as they did and nothing is broken now. */
    public static func stillFits(_ card: CoachCard, input: RuleBookInput) -> Bool {
        guard card.canApply, let now = SuggestionApply.touched(card.moves, input: input) else { return false }
        return now == card.snapshot && problem(card.moves, input: input) == nil
    }
}
