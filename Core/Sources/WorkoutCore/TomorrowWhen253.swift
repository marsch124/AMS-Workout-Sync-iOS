import Foundation

/*
 * 2.53 (E4): "Plan tomorrow tonight". The Tomorrow line on Today asks
 * "When? Morning \u{00B7} Midday \u{00B7} Evening"; the next morning Today's
 * cards say "MORNING \u{00B7} RUN" (2.73; before, a heading above them).
 *
 * The answer is for one day, is the same on every device (one entry on the
 * shelf, `today/when253`), and is gone when the day is over: a day before today
 * is dropped at the next answer and never read. It changes no plan and times no
 * reminder.
 *
 * A value written by a newer build (a higher `format`) is left alone: this
 * build reads what it understands and writes nothing over it.
 */
public enum DayPart253: String, Codable, CaseIterable, Sendable {
    case morning, midday, evening

    public var word: String {
        switch self {
        case .morning: return "Morning"
        case .midday: return "Midday"
        case .evening: return "Evening"
        }
    }
}

public struct DayPartPlan253: Codable, Equatable, Sendable {
    public static let currentFormat = 1
    public static let shelfKey = "today/when253"

    public var format: Int
    /* Day key to the part of the day, as its raw word; a word this build does not know is kept and not shown. */
    public var days: [String: String]

    public init(format: Int = DayPartPlan253.currentFormat, days: [String: String] = [:]) {
        self.format = format; self.days = days
    }

    private enum Key: String, CodingKey { case format, days }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        format = (try? c.decodeIfPresent(Int.self, forKey: .format)) ?? 1
        days = (try? c.decodeIfPresent([String: String].self, forKey: .days)) ?? [:]
    }

    /* Written by a newer build: never written over here. */
    public var isNewer: Bool { format > Self.currentFormat }

    public func part(on day: String) -> DayPart253? { days[day].flatMap(DayPart253.init(rawValue:)) }

    /* The answer for a day (nil takes it away); days before `today` are dropped. Nothing changes in a newer build's value. */
    public func setting(_ part: DayPart253?, on day: String, today: String) -> DayPartPlan253 {
        guard !isNewer else { return self }
        var out = self
        out.days = days.filter { $0.key >= today }
        out.days[day] = part?.rawValue
        return out
    }
}
