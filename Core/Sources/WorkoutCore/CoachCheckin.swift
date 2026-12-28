import Foundation

/*
 * The Sunday Coach check-in (2.42 – 2.75). Since 2.76 none is written: "Your week with Claude" on Today took its
 * place. What stays here lets the ones already in the chat, with their change cards, be read as before.
 */
public enum CoachCheckin {
    public static let kind = "checkin"
    public static let title = "Sunday check-in"
    /* Stands in for his question when the chat is sent on: Claude sees what it wrote. */
    public static let standIn = "Sunday check-in, please: look back at my week and tell me what next week should focus on."
    /* The same id on every device for one week: "C4EC1000-0000-4000-8000-0000yyyymmdd". */
    public static func id(week: String) -> UUID {
        let digits = week.filter(\.isNumber)
        let tail = String(repeating: "0", count: max(0, 12 - digits.count)) + digits.suffix(12)
        return UUID(uuidString: "C4EC1000-0000-4000-8000-" + tail) ?? UUID()
    }

    /* The Monday the card may change from: the week after the one looked back at. */
    public static func nextMonday(week: String) -> String { PlanView.addDays(week, 7) }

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
