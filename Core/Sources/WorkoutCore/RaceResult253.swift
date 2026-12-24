import Foundation

/*
 * 2.53 (E5): the Race result page. What he enters after a race: the total time,
 * the five parts (swim, T1, bike, T2, run), his place overall and in his age
 * group, the conditions and his comments. Pure: nothing here reads the shelf or
 * draws.
 *
 * Kept on the shelf, one entry a race: `race/<race day>/result253`, so it is the
 * same on every device. A value with a higher `format` than this build knows is
 * read as far as it is understood and never written over; an entry that cannot
 * be read at all is left alone too. The page says so.
 *
 * The total is shown as he entered it. The app adds up the parts only to say so
 * beside the total when the two differ ("Splits add to 5h 41m 05s"), with the
 * reason when T1 or T2 is not entered; it never shows two totals without one.
 */
public struct RaceResult253: Codable, Equatable, Sendable {
    public static let currentFormat = 1

    public static func shelfKey(_ raceDay: String) -> String { "race/\(raceDay)/result253" }

    public var format: Int
    /* Seconds; nil = not entered. */
    public var total: Int?
    public var swim: Int?
    public var t1: Int?
    public var bike: Int?
    public var t2: Int?
    public var run: Int?
    /* "412 of 1,280": his place and how many finished; nil = not entered. */
    public var placeOverall: Int?
    public var fieldOverall: Int?
    public var placeAgeGroup: Int?
    public var fieldAgeGroup: Int?
    /* His age group as the race names it: "M55\u{2013}59". */
    public var ageGroup: String
    /* "", sun, cloud, rain */
    public var sky: String
    /* "", calm, breezy, windy */
    public var wind: String
    public var airC: Int?
    public var waterC: Int?
    public var comments: String

    public init(total: Int? = nil, swim: Int? = nil, t1: Int? = nil, bike: Int? = nil, t2: Int? = nil, run: Int? = nil,
                placeOverall: Int? = nil, fieldOverall: Int? = nil, placeAgeGroup: Int? = nil, fieldAgeGroup: Int? = nil,
                ageGroup: String = "", sky: String = "", wind: String = "", airC: Int? = nil, waterC: Int? = nil,
                comments: String = "") {
        format = Self.currentFormat
        self.total = total; self.swim = swim; self.t1 = t1; self.bike = bike; self.t2 = t2; self.run = run
        self.placeOverall = placeOverall; self.fieldOverall = fieldOverall
        self.placeAgeGroup = placeAgeGroup; self.fieldAgeGroup = fieldAgeGroup
        self.ageGroup = ageGroup; self.sky = sky; self.wind = wind; self.airC = airC; self.waterC = waterC
        self.comments = comments
    }

    private enum Key: String, CodingKey {
        case format, total, swim, t1, bike, t2, run, placeOverall, fieldOverall, placeAgeGroup, fieldAgeGroup
        case ageGroup, sky, wind, airC, waterC, comments
    }

    /* Read tolerantly: a field that is missing or of another shape is "not entered", never a failure. */
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        func positive(_ k: Key) -> Int? {
            guard let n = try? c.decodeIfPresent(Int.self, forKey: k), n > 0 else { return nil }
            return n
        }
        func whole(_ k: Key) -> Int? { try? c.decodeIfPresent(Int.self, forKey: k) }
        func text(_ k: Key) -> String { (try? c.decodeIfPresent(String.self, forKey: k)) ?? "" }
        format = whole(.format) ?? 1
        total = positive(.total); swim = positive(.swim); t1 = positive(.t1)
        bike = positive(.bike); t2 = positive(.t2); run = positive(.run)
        placeOverall = positive(.placeOverall); fieldOverall = positive(.fieldOverall)
        placeAgeGroup = positive(.placeAgeGroup); fieldAgeGroup = positive(.fieldAgeGroup)
        ageGroup = text(.ageGroup); sky = text(.sky); wind = text(.wind)
        airC = whole(.airC); waterC = whole(.waterC)
        comments = text(.comments)
    }

    /* Written by a newer build: shown as far as it reads, never changed here. */
    public var isNewer: Bool { format > Self.currentFormat }

    public var isEmpty: Bool {
        total == nil && RaceLeg.allCases.allSatisfy { seconds($0) == nil }
            && placeOverall == nil && placeAgeGroup == nil && fieldOverall == nil && fieldAgeGroup == nil
            && ageGroup.trimmingCharacters(in: .whitespaces).isEmpty && sky.isEmpty && wind.isEmpty
            && airC == nil && waterC == nil && comments.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func seconds(_ leg: RaceLeg) -> Int? {
        switch leg {
        case .swim: return swim
        case .t1: return t1
        case .bike: return bike
        case .t2: return t2
        case .run: return run
        }
    }

    public mutating func set(_ leg: RaceLeg, _ seconds: Int?) {
        let v = seconds.flatMap { $0 > 0 ? $0 : nil }
        switch leg {
        case .swim: swim = v
        case .t1: t1 = v
        case .bike: bike = v
        case .t2: t2 = v
        case .run: run = v
        }
    }

    // MARK: the total and the parts

    /* The parts he entered, added up; nil when none is entered. */
    public var splitsSum: Int? {
        let entered = RaceLeg.allCases.compactMap { seconds($0) }
        return entered.isEmpty ? nil : entered.reduce(0, +)
    }

    /* Swim, bike and run are all entered (T1 and T2 may be left out). */
    public var hasThreeLegs: Bool { swim != nil && bike != nil && run != nil }

    public enum TotalKind: Equatable, Sendable { case entered, fromSplits }

    /* The one big time: his own total; without one, the parts added up (and the page says they are). */
    public var shownTotal: (seconds: Int, kind: TotalKind)? {
        if let total { return (total, .entered) }
        if hasThreeLegs, let sum = splitsSum { return (sum, .fromSplits) }
        return nil
    }

    /*
     * The quiet line beside the total. With his own total: said only when swim,
     * bike and run are entered and the parts come to something else, with the
     * reason when a change-over is missing. Without his own total: that the big
     * time is the parts added up.
     */
    public var totalNote: String? {
        guard let sum = splitsSum else { return nil }
        var missing: [String] = []
        if t1 == nil { missing.append("T1") }
        if t2 == nil { missing.append("T2") }
        let without = missing.isEmpty ? "" : " without " + missing.joined(separator: " and ")
        guard let total else {
            return hasThreeLegs ? "Added up from your splits" + without + "." : nil
        }
        guard hasThreeLegs, sum != total else { return nil }
        return "Splits add to " + Self.words(sum) + without + "."
    }

    /* One bar: each entered part as a share of the parts added up, in race order. */
    public var bar: [(leg: RaceLeg, share: Double)] {
        guard let sum = splitsSum, sum > 0 else { return [] }
        return RaceLeg.allCases.compactMap { l in seconds(l).map { (l, Double($0) / Double(sum)) } }
    }

    // MARK: words

    /* "5h 41m 05s", "38m 05s", "4m 30s", "45s": a race time, to the second. */
    public static func words(_ seconds: Int) -> String {
        let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
        if h > 0 { return "\(h)h " + String(format: "%02dm %02ds", m, s) }
        if m > 0 { return "\(m)m " + String(format: "%02ds", s) }
        return "\(s)s"
    }

    /* "412 of 1,280", "412"; nil when no place is entered. */
    public static func placeWords(_ place: Int?, of field: Int?) -> String? {
        guard let place else { return nil }
        guard let field, field >= place else { return grouped(place) }
        return grouped(place) + " of " + grouped(field)
    }

    static func grouped(_ n: Int) -> String {
        let digits = String(n)
        var out = ""
        for (i, ch) in digits.enumerated() {
            if i > 0, (digits.count - i) % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return out
    }

    public static let skies: [(id: String, word: String)] = [("sun", "Sunny"), ("cloud", "Cloudy"), ("rain", "Rain")]
    public static let winds: [(id: String, word: String)] = [("calm", "Calm"), ("breezy", "Breezy"), ("windy", "Windy")]

    /* "Sunny \u{00B7} breezy \u{00B7} air 24 \u{00B0}C \u{00B7} water 19 \u{00B0}C"; nil when nothing is entered. */
    public var conditionsLine: String? {
        var parts: [String] = []
        if let s = Self.skies.first(where: { $0.id == sky }) { parts.append(s.word) }
        if let w = Self.winds.first(where: { $0.id == wind }) { parts.append(parts.isEmpty ? w.word : w.word.lowercased()) }
        if let a = airC { parts.append("air \(a)\u{00A0}\u{00B0}C") }
        if let w = waterC { parts.append("water \(w)\u{00A0}\u{00B0}C") }
        return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
    }

    // MARK: saving

    /*
     * What to save when he taps Save: the value as it is on the shelf NOW (another
     * device may have changed it while the page was open), with only the fields he
     * changed on this page laid over it. Nil when the shelf holds a newer build's
     * value: nothing is written.
     */
    public static func merged(opened: RaceResult253, edited: RaceResult253, current: RaceResult253?) -> RaceResult253? {
        guard let current else { return edited.stamped() }
        guard !current.isNewer else { return nil }
        var out = current
        if edited.total != opened.total { out.total = edited.total }
        for leg in RaceLeg.allCases where edited.seconds(leg) != opened.seconds(leg) { out.set(leg, edited.seconds(leg)) }
        if edited.placeOverall != opened.placeOverall { out.placeOverall = edited.placeOverall }
        if edited.fieldOverall != opened.fieldOverall { out.fieldOverall = edited.fieldOverall }
        if edited.placeAgeGroup != opened.placeAgeGroup { out.placeAgeGroup = edited.placeAgeGroup }
        if edited.fieldAgeGroup != opened.fieldAgeGroup { out.fieldAgeGroup = edited.fieldAgeGroup }
        if edited.ageGroup != opened.ageGroup { out.ageGroup = edited.ageGroup }
        if edited.sky != opened.sky { out.sky = edited.sky }
        if edited.wind != opened.wind { out.wind = edited.wind }
        if edited.airC != opened.airC { out.airC = edited.airC }
        if edited.waterC != opened.waterC { out.waterC = edited.waterC }
        if edited.comments != opened.comments { out.comments = edited.comments }
        return out.stamped()
    }

    func stamped() -> RaceResult253 {
        var out = self
        out.format = Self.currentFormat
        return out
    }

    /* The watch's own times as a first filling, when Garmin held the race: the five parts, and their sum as the total. */
    public static func from(report: RaceReport) -> RaceResult253? {
        var r = RaceResult253()
        for leg in RaceLeg.allCases {
            if let s = report.leg(leg)?.seconds, s > 0 { r.set(leg, Int(s.rounded())) }
        }
        guard r.hasThreeLegs else { return nil }
        r.total = r.splitsSum
        return r
    }
}
