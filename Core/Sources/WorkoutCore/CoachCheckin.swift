import Foundation

/*
 * 2.42 Sunday Coach check-in. Once a week, in the same window as "Your week
 * with Claude" (Sunday 17:00 until Monday night), the Coach writes one message
 * into the chat: a look back at the week and what next week should focus on,
 * with at most one change card, for NEXT week only.
 *
 * Written once for all his devices: the message's id comes from the week, so
 * when two devices both write it before they meet, the join keeps one. The
 * iPhone writes from Sunday 17:00; an iPad or Mac waits until Monday 06:00, so
 * the iPhone usually has written it already and the other devices just show it.
 */
public enum CoachCheckin {
    public static let kind = "checkin"
    public static let title = "Sunday check-in"
    /* Stands in for his question when the chat is sent on: Claude sees what it wrote. */
    public static let standIn = "Sunday check-in, please: look back at my week and tell me what next week should focus on."
    /* Tries per week on one device when no answer came (network, a hiccup). */
    public static let triesPerWeek = 3

    /* The same id on every device for one week: "C4EC1000-0000-4000-8000-0000yyyymmdd". */
    public static func id(week: String) -> UUID {
        let digits = week.filter(\.isNumber)
        let tail = String(repeating: "0", count: max(0, 12 - digits.count)) + digits.suffix(12)
        return UUID(uuidString: "C4EC1000-0000-4000-8000-" + tail) ?? UUID()
    }

    /* The Monday the card may change from: the week after the one looked back at. */
    public static func nextMonday(week: String) -> String { PlanView.addDays(week, 7) }

    /* Is this device the one to write it now? The iPhone from Sunday 17:00, the others from Monday 06:00; never after Monday. */
    public static func due(now: Date, isPhone: Bool, calendar: Calendar = .current) -> Bool {
        guard ClaudeReview.inWindow(now: now, calendar: calendar) else { return false }
        if isPhone { return true }
        return calendar.component(.weekday, from: now) == 2 && calendar.component(.hour, from: now) >= 6
    }

    // MARK: when there is none

    public enum Skip: Equatable, Sendable {
        case switchOff, claudeOff, capReached, noPlan
        /* The line on Today's week card; nil = say nothing (he turned it off, or Claude is off and the card is hidden anyway). */
        public var words: String? {
            switch self {
            case .switchOff, .claudeOff: return nil
            case .capReached: return "No Sunday check-in this week: this month\u{2019}s Claude limit is reached."
            case .noPlan: return "No Sunday check-in this week: the plan is not on this device yet."
            }
        }
    }

    public static func skip(switchOn: Bool, claudeOn: Bool, capReached: Bool, hasPlan: Bool) -> Skip? {
        if !switchOn { return .switchOff }
        if !claudeOn { return .claudeOff }
        if !hasPlan { return .noPlan }
        if capReached { return .capReached }
        return nil
    }

    // MARK: what may come with it

    /* Next week is a race or taper week: words only, no card. */
    public static func cardAllowed(input: RuleBookInput, nextMonday: String) -> Bool {
        guard let w = input.weeks.first(where: { $0.number == input.week(of: nextMonday) }) else { return true }
        return !(w.isTaper || w.tag == .race || w.tag == .wrapup)
    }

    /* Unwell this morning, or pain words in his notes of the last three days: only lighter cards. */
    public static func lighterOnly(unwellToday: Bool, recentNotes: [String]) -> Bool {
        unwellToday || recentNotes.contains { ClaudeAsk.isAboutIllness($0) }
    }

    /* The words that go to Claude in his place. */
    public static func question(nextMonday: String, cardAllowed: Bool, lighter: Bool) -> String {
        var s = "Sunday check-in. In at most 120 words: what went well this week, what to watch, and what next week (from Monday \(nextMonday)) should focus on."
        if !cardAllowed {
            s += " Next week is a race or taper week: give no change card."
        } else if lighter {
            s += " He is not well or sore: if a change helps, make next week lighter only (drop, shorten, easier, a rest day), never longer, harder or a new session, and say that pain or illness is a question for a doctor."
        } else {
            s += " If one change to next week would clearly help, add ONE change card for sessions from \(nextMonday) to \(PlanView.addDays(nextMonday, 6)) only; otherwise no card."
        }
        return s
    }

    /* Why a check-in card may not be applied, in plain words; nil when it may (on top of the rule book's own check). */
    public static func problem(_ moves: [Move], input: RuleBookInput, nextMonday: String, lighter: Bool) -> String? {
        let last = PlanView.addDays(nextMonday, 6)
        if lighter, moves.contains(where: \.isHeavier) {
            return "while you are not well or sore, the check-in only makes next week lighter."
        }
        let byID = Dictionary(input.sessions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for m in moves {
            var days = m.sessionIDs.compactMap { byID[$0]?.day }
            if let d = m.targetDay { days.append(d) }
            if days.contains(where: { $0 < nextMonday || $0 > last }) { return "the Sunday check-in only changes next week." }
        }
        return nil
    }

    /* The check-in's card, judged as any Coach card plus the check-in's own limits. */
    public static func card(headline: String, moves: [Move], input: RuleBookInput, why: String?, nextMonday: String, lighter: Bool) -> CoachCard {
        var c = CoachChange.card(headline: headline, moves: moves, input: input, why: why)
        if c.broken == nil, let p = problem(moves, input: input, nextMonday: nextMonday, lighter: lighter) {
            c.broken = CoachChange.notAllowedPrefix + p
        }
        return c
    }

    public static func message(week: String, text: String, card: CoachCard?, at: Date = Date()) -> CoachMessage {
        CoachMessage(id: id(week: week), role: .coach, text: text, at: at, card: card, kind: kind, week: week)
    }

    /* DEBUG pictures: invented, never his. */
    public static let inventedText = "A good week: 6 of 7 sessions, and Saturday\u{2019}s long bike was steady all the way. Your sleep was short on Wednesday and Thursday, and Body Battery stayed under 50 for two mornings.\n\nNext week: keep the easy sessions truly easy, and protect Saturday\u{2019}s long run. One small change below gives you a calmer start to the week."
}

extension Move {
    /* Longer, harder or a new session: never in a lighter-only check-in. */
    var isHeavier: Bool {
        switch self {
        case .lengthen, .setIntensity, .addSession: return true
        default: return false
        }
    }

    /* The day a move names itself (a new day, a rest day, a new session's day). */
    var targetDay: String? {
        switch self {
        case .moveToDay(_, let day): return day
        case .extraRestDay(let day): return day
        case .addSession(_, let day, _, _): return day
        case .bringEasyWeekForward(let from, _): return from
        default: return nil
        }
    }
}
