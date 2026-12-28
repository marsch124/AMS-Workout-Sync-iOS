import Foundation

/*
 * 2.42 "Ask the Coach" from a session's page: the Coach opens with a few
 * ready questions for that one session. Claude is told which session by its
 * key, day, sport, minutes and zone — never its title — and, for a done one,
 * the numbers he logged. A session in the past, done or missed gets words
 * only: the card check (CoachChange.problem) already refuses to touch it.
 */
public struct CoachFocus: Equatable, Sendable {
    public enum State: String, Equatable, Sendable { case open, done, missed, past }
    public var key: String
    /* What he sees: "Run · Tue 8 Dec". */
    public var label: String
    /* What Claude reads in front of his question. */
    public var about: String
    public var state: State
    public var chips: [String]

    public init(key: String, label: String, about: String, state: State, chips: [String]? = nil) {
        self.key = key; self.label = label; self.about = about; self.state = state
        self.chips = chips ?? CoachAsk.chips(state)
    }
}

public enum CoachAsk {
    public static let howToDo = "How should I do this one?"
    public static let lighter = "Make it lighter"
    public static let moveIt = "Move it to another day"
    public static let howDidItGo = "How did this go?"
    /* 2.49, his principle: a missed session is gone for ever — the question never invites making it up. */
    public static let missedOne = "What does missing this one mean?"

    public static func chips(_ state: CoachFocus.State) -> [String] {
        switch state {
        case .open: return [howToDo, lighter, moveIt]
        case .done: return [howDidItGo]
        case .missed, .past: return [missedOne]
        }
    }

    public static func state(day: String, today: String, done: Bool, missed: Bool) -> CoachFocus.State {
        if done { return .done }
        if missed { return .missed }
        return day < today ? .past : .open
    }

    /*
     * "He is asking about session 2026-12-08#2 (Tue 2026-12-08, run, 50 min planned, zone Z2; done: Duration 45:10, Effort 6 / 10)."
     * `figures` are the logged numbers as the session page shows them (label, value); never notes or the title.
     */
    public static func about(key: String, day: String, sport: String, plannedMinutes: Int?, zone: String?,
                             state: CoachFocus.State, figures: [(String, String)]) -> String {
        var parts = [CoachChange.dayName(day) + " " + day, sport.lowercased()]
        if let m = plannedMinutes, m > 0 { parts.append("\(m) min planned") }
        if let z = zone?.trimmingCharacters(in: .whitespaces), !z.isEmpty, z != "\u{2014}" { parts.append("zone " + z) }
        var s = "He is asking about session \(key) (" + parts.joined(separator: ", ")
        switch state {
        case .done:
            let nums = figures.prefix(6).map { "\($0.0) \($0.1)" }
            s += nums.isEmpty ? "; done" : "; done: " + nums.joined(separator: ", ")
        case .missed: s += "; missed"
        case .past: s += "; in the past, not logged"
        case .open: break
        }
        s += ")."
        if state != .open { s += " Words only: this session can no longer be changed, so give no change card."
        if state == .missed || state == .past { s += " A missed session is gone for ever: do not suggest doing it later or adding its minutes elsewhere." } }
        return s
    }

    /* "Run · Tue 8 Dec" */
    public static func label(sport: String, day: String) -> String {
        sport + " \u{00B7} " + CoachChange.dayName(day) + " " + CoachChange.shortDay(day)
    }
}
