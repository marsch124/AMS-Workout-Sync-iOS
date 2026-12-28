import Foundation

/*
 * 2.50 Today, simpler. Two small rules of the page, kept here so a test can
 * hold them: the ONE line of the week card, and which of Today's note-like
 * cards is open while the others wait as small buttons with their names.
 */

/* The week card's one line: "1h 15m of 3h 40m" (2.61, his pick: no "less than planned" after it; nothing is owed). */
public enum WeekLine250 {
    public static func words(done: Double, planned: Double) -> String {
        guard planned >= 60 else {
            return done >= 60 ? "\(WeekPace.duration(done)) done \u{00B7} nothing planned" : "Nothing planned this week"
        }
        return "\(WeekPace.duration(max(done, 0))) of \(WeekPace.duration(planned))"
    }

    /* The word beside the chevron that unfolds the sports. */
    public static func foldWord(open: Bool) -> String { open ? "Hide sports" : "Show sports" }
}

/*
 * Today's note-like cards, most important first (the raw value is the rank).
 * Only the first one present is open; the others wait as buttons under it.
 * `health` (the illness card and the way-back band) is never folded: it
 * stands at the top of Today by its own rules and is here only so the order
 * says so.
 */
public enum TodayCard250: Int, CaseIterable, Comparable, Hashable, Sendable {
    /* The illness card or the way-back band. Never folded, never counted. */
    case health = 1
    /* "Is your … still sore?" and its reply. */
    case stillSore
    /* Today's suggestion card (also the week-jump card) and the paused line. */
    case suggestion
    /* A race near: the tune-up question, race week, the race report. */
    case race
    /* "Since yesterday": what the app did by itself. */
    case sinceYesterday
    /* "Next week": the rules' offer and the card of the Coach's Sunday check-in, under their one heading. */
    case coachCheckin
    /* Sunday evening: next week's sessions. */
    case nextWeek
    /* "Your week with Claude". */
    case weekReview
    /* "New block", its first three days. */
    case newBlock
    /* "Earlier days, not marked": sessions still waiting for his mark, so above the plain notes (reviewer, 2.50). */
    case earlierDays
    /* "Zones from your sessions". */
    case zones
    /* "Garmin not read since …". */
    case garminOld
    /* Shoes or a bike past the limit. */
    case gear

    public static func < (a: TodayCard250, b: TodayCard250) -> Bool { a.rawValue < b.rawValue }

    /* Whether the card takes part in "one at a time". */
    public var folds: Bool { self != .health }

    /* Every card that can fold, in order. */
    public static var notes: [TodayCard250] { allCases.filter(\.folds) }

    /* The cards that are there, most important first, each once. */
    public static func order(_ cards: [TodayCard250]) -> [TodayCard250] { Array(Set(cards)).sorted() }

    /* The one note that is open: the most important one that can fold. */
    public static func first(_ cards: [TodayCard250]) -> TodayCard250? { order(cards).first(where: \.folds) }

    /* The notes that wait as buttons, in order. */
    public static func waiting(_ cards: [TodayCard250]) -> [TodayCard250] { Array(order(cards).filter(\.folds).dropFirst()) }

    /* 2.75: the name on a waiting note's own button (before: "1 more note", which did not say what waits). */
    public var name: String {
        switch self {
        case .health: return "Not well"
        case .stillSore: return "Still sore?"
        case .suggestion: return "Suggestion"
        case .race: return "Race"
        case .sinceYesterday: return "Since last time"           // the card itself says since which day
        case .coachCheckin: return "Changes for next week"
        case .nextWeek: return "Next week"
        case .weekReview: return "Your week with Claude"
        case .newBlock: return "New block"
        case .earlierDays: return "Earlier days"
        case .zones: return "New zones"
        case .garminOld: return "Garmin not read"
        case .gear: return "Shoes and bikes"
        }
    }
}
