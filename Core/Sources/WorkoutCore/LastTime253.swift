import Foundation

/*
 * 2.53 (E2): "Why today + last time". Under the Why line of a session:
 * "Last time: Wed 16 Dec \u{00B7} 30 min \u{00B7} effort 2" \u{2014} the last DONE session of the same kind
 * before it. The same kind = the same sport and the same sort of session: a long
 * run with a long run, a test with a test, an easy swim with an easy swim.
 *
 * The sort is read the way the rule book reads a session (`RuleBook.labels`,
 * `RuleBook.sessionClass`), without the phase and the week: the same session is
 * the same sort in March and in June. Nothing is shown when there is no last time.
 */
public enum SessionSort253: String, Sendable, CaseIterable {
    case race, test, rehearsal, brick, long, hard, moderate, technique
    case strengthHeavy, strength, mobility, easy
}

/* One session as the rule needs it. */
public struct LastTimeSession253: Equatable, Sendable {
    public var key: String
    public var day: String
    /* The discipline id: swim, bike, run, strength, mobility, brick, race \u{2026} */
    public var sport: String
    public var title: String
    public var intensity: String
    public var plannedMin: Int
    public var isKey: Bool
    /* Done: recorded and not marked missed. */
    public var done: Bool
    /* What was recorded; 0 = not recorded. */
    public var minutes: Double
    public var effort: Double
    public var pulse: Double

    public init(key: String, day: String, sport: String, title: String, intensity: String = "", plannedMin: Int = 0,
                isKey: Bool = false, done: Bool = false, minutes: Double = 0, effort: Double = 0, pulse: Double = 0) {
        self.key = key; self.day = day; self.sport = sport; self.title = title; self.intensity = intensity
        self.plannedMin = plannedMin; self.isKey = isKey; self.done = done
        self.minutes = minutes; self.effort = effort; self.pulse = pulse
    }
}

public struct LastTime253: Equatable, Sendable {
    public let key: String
    public let day: String
    /* Minutes done: as recorded, else as planned (a session marked done without a time counts as planned). */
    public let minutes: Int?
    public let effort: Double?
    public let pulse: Int?
}

public enum LastTimeRule253 {

    /* The sort of a session; nil for a rest day or a sport the rules do not know. */
    public static func sort(sport: String, title: String, intensity: String, plannedMin: Int, isKey: Bool,
                            typicalMin: Int?) -> SessionSort253? {
        if sport == "mobility" { return .mobility }
        let rb = RBSport(disciplineID: sport)
        if rb == .rest || rb == .other { return nil }
        let s = RBSession(id: "last", day: "", sport: rb, title: title, plannedMin: plannedMin,
                          intensity: intensity, star: isKey, phase: "", originalWeek: 0)
        let l = RuleBook.labels(s)
        let t = normalise(title)
        if l.race { return .race }
        if l.test || t.hasPrefix("test") { return .test }
        if l.sim { return .rehearsal }
        if l.brick || rb == .brick { return .brick }
        let cls = RuleBook.sessionClass(s)
        if rb == .strength { return cls == .heavyStrength ? .strengthHeavy : .strength }
        if t.contains("mobility") || t.contains("stretch") || t.contains("yoga") { return .mobility }
        if cls == .hard { return .hard }
        let longByLength: Bool = {
            guard rb != .swim, let typical = typicalMin, typical > 0 else { return false }
            return plannedMin >= 60 && Double(plannedMin) >= Double(typical) * 1.3
        }()
        if l.long || longByLength { return .long }
        if rb == .swim, t.contains("technique") || t.contains("drill") { return .technique }
        if cls == .moderate { return .moderate }
        return .easy
    }

    static func sort(_ s: LastTimeSession253, typical: [String: Int]) -> SessionSort253? {
        sort(sport: s.sport, title: s.title, intensity: s.intensity, plannedMin: s.plannedMin, isKey: s.isKey,
             typicalMin: typical[s.sport])
    }

    /* The usual planned minutes per sport (the median), as the Why line counts it. */
    public static func typical(_ sessions: [LastTimeSession253]) -> [String: Int] {
        var by: [String: [Int]] = [:]
        for s in sessions { by[s.sport, default: []].append(s.plannedMin) }
        return by.compactMapValues { SessionPurpose.typicalMinutes($0) }
    }

    /*
     * The last done session of the same sport and sort on an earlier day than
     * `session`; nil when there is none.
     */
    public static func find(for session: LastTimeSession253, among all: [LastTimeSession253]) -> LastTime253? {
        let usual = typical(all)
        guard let mine = sort(session, typical: usual) else { return nil }
        let earlier = all.filter {
            $0.done && $0.key != session.key && $0.day < session.day && $0.sport == session.sport && sort($0, typical: usual) == mine
        }
        guard let last = earlier.max(by: { ($0.day, $0.key) < ($1.day, $1.key) }) else { return nil }
        let minutes = last.minutes > 0 ? Int(last.minutes.rounded()) : (last.plannedMin > 0 ? last.plannedMin : nil)
        return LastTime253(key: last.key, day: last.day, minutes: minutes,
                           effort: last.effort > 0 ? last.effort : nil,
                           pulse: last.pulse > 0 ? Int(last.pulse.rounded()) : nil)
    }

    /* "Last time: Wed 16 Dec \u{00B7} 30 min \u{00B7} effort 2"; the pulse only when no effort was recorded. */
    public static func line(_ last: LastTime253) -> String {
        var parts = ["Last time: " + SystemWords.dayWords(last.day)]
        if let m = last.minutes { parts.append(Words253.length(Double(m) * 60)) }
        if let e = last.effort {
            parts.append("effort " + (e == e.rounded() ? String(Int(e)) : String(format: "%.1f", e)))
        } else if let p = last.pulse {
            parts.append("pulse \(p)")
        }
        return parts.joined(separator: " \u{00B7} ")
    }
}
