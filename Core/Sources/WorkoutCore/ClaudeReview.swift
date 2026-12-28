import Foundation

/*
 * "Your week with Claude": the pure part.
 *
 * From Sunday 17:00 until the end of Monday one card on Today may ask Claude what the week means.
 * Since 2.76 the app compares the weeks itself (WeekStudy276) and Claude writes one insight
 * (WeekLetter276), checked there part by part. Nothing in this file touches the network, the Keychain
 * or the disk (except the small store at the foot, which only reads and writes its own preference key).
 */

/* The word check every free-text answer of Claude passes before it is shown. */
public enum ClaudeWords {
    /* Praise and judging words: the review states facts, it does not cheer or grade. */
    static let praise = ["well done", "excellent", "amazing", "fantastic", "brilliant", "congrat", "proud", "good job",
                         "awesome", "superb", "impressive", "fabulous", "wonderful", "no improvement", "disappoint"]

    /* Plain text, never medical, never about sleep, passes the rule book's own word check (L13). */
    public static func passes(_ text: String, allowPraise: Bool = false) -> Bool {
        let lower = text.lowercased()
        guard !text.isEmpty else { return false }
        guard !ClaudePick.blocked.contains(where: { lower.contains($0) }),
              !ClaudePick.notPlain.contains(where: { lower.contains($0) }) else { return false }
        if !allowPraise, praise.contains(where: { lower.contains($0) }) { return false }
        guard !text.unicodeScalars.contains(where: { ClaudePick.markup.contains($0) || CharacterSet.controlCharacters.contains($0) }) else { return false }
        return RuleBook.l13Words([text]) == nil
    }

    /* 2.74: the words Claude is told not to write; the check is the same as before, but now it knows them. */
    static var avoid: String { (ClaudePick.blocked + RuleBook.doctorWords + praise).joined(separator: ", ") }

    /* 2.74: why an answer could not be used, for the log on Settings \u{203A} Claude; never the answer itself. */
    public static func whyUnused(_ data: Data) -> String {
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        switch root?["stop_reason"] as? String {
        case "max_tokens"?: return "The answer was longer than allowed and was cut off, nothing shown"
        case "refusal"?: return "Claude declined to answer, nothing shown"
        default: return "The answer did not pass the app\u{2019}s check, nothing shown"
        }
    }

    /* The digit runs of a text ("120 / 150 min" gives 120, 150). */
    public static func numbers(in text: String) -> Set<String> {
        var out = Set<String>(), run = ""
        for ch in text {
            if ch.isASCII, ch.isNumber { run.append(ch) } else { if !run.isEmpty { out.insert(run) }; run = "" }
        }
        if !run.isEmpty { out.insert(run) }
        return out
    }

    /* One line: whitespace folded. */
    public static func oneLine(_ raw: String) -> String {
        raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}

public struct ClaudeReviewAnswer: Codable, Equatable, Sendable {
    public let lines: [String]
    public let question: String
    public init(lines: [String], question: String) { self.lines = lines; self.question = question }
}

/* One written week, as kept on the device. */
public struct ClaudeSavedReview: Codable, Equatable, Identifiable, Sendable {
    public var id: String { week }
    /* The Monday of the week it is about. */
    public let week: String
    public let writtenAt: Date
    /* The lines a version before 2.76 shows; since 2.76 made from the letter. */
    public let answer: ClaudeReviewAnswer
    /* 2.76: the week as one insight; nil for a week written before. */
    public var letter: WeekLetter276?
    public init(week: String, writtenAt: Date, answer: ClaudeReviewAnswer) {
        self.week = week; self.writtenAt = writtenAt; self.answer = answer
    }
    public init(week: String, writtenAt: Date, letter: WeekLetter276) {
        self.week = week; self.writtenAt = writtenAt; self.answer = letter.asLines; self.letter = letter
    }

    enum CodingKeys: String, CodingKey { case week, writtenAt, answer, letter }
    /* A letter from a newer version that cannot be read here still shows as lines. */
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        week = try c.decode(String.self, forKey: .week)
        writtenAt = try c.decode(Date.self, forKey: .writtenAt)
        answer = try c.decode(ClaudeReviewAnswer.self, forKey: .answer)
        letter = (try? c.decodeIfPresent(WeekLetter276.self, forKey: .letter)) ?? nil
    }

    /*
     * Two copies of one week. The one he got further with counts (answered, replied to); for two different ones
     * equally far, the one written first. The same rule on every device, so they end up with the same.
     */
    func wins(over other: ClaudeSavedReview) -> Bool {
        func step(_ r: ClaudeSavedReview) -> Int { (r.letter?.answer == nil ? 0 : 1) + (r.letter?.reply == nil ? 0 : 1) }
        if step(self) != step(other) { return step(self) > step(other) }
        return other.writtenAt.timeIntervalSince(writtenAt) >= 1
    }
    public func isSame(as other: ClaudeSavedReview) -> Bool { abs(writtenAt.timeIntervalSince(other.writtenAt)) < 1 }
}

public enum ClaudeReview {
    public static let costWords = "Costs a few cents from your Claude credit; never more than 12 US dollars a month."
    public static let didNotPass = "Claude\u{2019}s answer did not pass the app\u{2019}s check \u{2014} nothing shown."
    public static let nothingCame = "No answer came back. Nothing was changed."

    // MARK: when

    /* Sunday from 17:00 until the end of Monday, by the clock on the device. */
    public static func inWindow(now: Date, calendar: Calendar = .current) -> Bool {
        let weekday = calendar.component(.weekday, from: now)
        let hour = calendar.component(.hour, from: now)
        return (weekday == 1 && hour >= 17) || weekday == 2
    }

    /* The Monday of the week being looked back at: this week's on Sunday, last week's on Monday. */
    public static func week(today: String) -> String {
        let monday = PlanView.weekStart(today)
        return monday == today ? PlanView.addDays(monday, -7) : monday
    }

    static let sportOrder: [RBSport] = [.swim, .bike, .run, .strength, .brick, .race, .other]
}

// MARK: - kept on the device

public protocol ClaudeReviewStoring {
    func load() -> [ClaudeSavedReview]
    func save(_ reviews: [ClaudeSavedReview])
}

/* This device's own copy, in UserDefaults. Since 2.75 each review is also on the shelf and follows him between devices. */
public struct UserDefaultsReviewStore: ClaudeReviewStoring {
    static let key = "claude-reviews"
    let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func load() -> [ClaudeSavedReview] {
        guard let data = defaults.data(forKey: Self.key) else { return [] }
        return (try? JSONDecoder().decode([ClaudeSavedReview].self, from: data)) ?? []
    }

    public func save(_ reviews: [ClaudeSavedReview]) {
        if let data = try? JSONEncoder().encode(reviews) { defaults.set(data, forKey: Self.key) }
    }
}

/* 2.75: one shelf key per week, so two devices never write over each other's other weeks. */
public enum ClaudeReviewShare {
    public static let prefix = "claude/review/"
    public static func key(_ week: String) -> String { prefix + week }

    /* What every device shows: its own and the shared ones, newest week first, the last twelve. For the same week the shared one counts. */
    public static func joined(own: [ClaudeSavedReview], shared: [ClaudeSavedReview]) -> [ClaudeSavedReview] {
        let mine = own.reduce([]) { $0.adding($1) }
        return shared.reduce(mine) { all, r in
            // 2.76: his answer is never lost to another copy of the same week.
            if let here = mine.first(where: { $0.week == r.week }), here.wins(over: r) { return all }
            return all.adding(r)
        }
    }

    /* What this device still has to share, and which shared weeks are older than the last twelve. */
    public static func changes(own: [ClaudeSavedReview], shared: [ClaudeSavedReview]) -> (add: [ClaudeSavedReview], remove: [String]) {
        let all = joined(own: own, shared: shared)
        let there = Set(shared.map(\.week)), keep = Set(all.map(\.week))
        return (all.filter { r in !there.contains(r.week) || shared.contains { $0.week == r.week && r.wins(over: $0) } }, there.subtracting(keep).sorted())
    }
}

extension Array where Element == ClaudeSavedReview {
    /* One per week (a second one for the same week replaces the first), newest week first, the last twelve. */
    public func adding(_ review: ClaudeSavedReview) -> [ClaudeSavedReview] {
        (filter { $0.week != review.week } + [review]).sorted { $0.week > $1.week }.prefix(12).map { $0 }
    }
}
