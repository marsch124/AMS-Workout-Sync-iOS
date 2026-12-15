import Foundation

/*
 * 2.50 Today, simpler. Two small rules of the page, kept here so a test can
 * hold them: the ONE line of the week card, and which of Today's note-like
 * cards is open while the others wait behind "3 more notes".
 */

/* The week card's one line: "1h 15m of 3h 40m · 5m less than planned". */
public enum WeekLine250 {
    /*
     * `paceDelta` is the time done minus the time the plan expects by now
     * (WeekPace.due — a session planned for today is owed only once it is
     * recorded). Within five minutes either way is "as planned", as before.
     */
    public static func words(done: Double, planned: Double, paceDelta: Double) -> String {
        guard planned >= 60 else {
            return done >= 60 ? "\(WeekPace.duration(done)) done \u{00B7} nothing planned" : "Nothing planned this week"
        }
        return "\(WeekPace.duration(max(done, 0))) of \(WeekPace.duration(planned)) \u{00B7} \(pace(paceDelta))"
    }

    /* The words after the dot: the same five minutes and the same lengths as WeekPace.words. */
    public static func pace(_ delta: Double) -> String {
        if abs(delta) < 300 { return "as planned" }
        return delta < 0 ? "\(WeekPace.duration(-delta)) less than planned" : "\(WeekPace.duration(delta)) more than planned"
    }

    /* The word beside the chevron that unfolds the sports. */
    public static func foldWord(open: Bool) -> String { open ? "Hide sports" : "Show sports" }
}

/*
 * Today's note-like cards, most important first (the raw value is the rank).
 * Only the first one present is open; the others wait behind one line.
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

    /* The notes that wait behind the line, in order. */
    public static func waiting(_ cards: [TodayCard250]) -> [TodayCard250] { Array(order(cards).filter(\.folds).dropFirst()) }

    /* "1 more note", "3 more notes"; nothing with none waiting. */
    public static func moreWords(_ count: Int) -> String? {
        count <= 0 ? nil : (count == 1 ? "1 more note" : "\(count) more notes")
    }

    public static let fewerWords = "Show fewer"
}
