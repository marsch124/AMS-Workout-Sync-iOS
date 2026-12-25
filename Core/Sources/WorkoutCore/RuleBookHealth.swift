import Foundation

/*
 * 2.56 (his decision, 25 Dec 2026): the app never asks what is wrong with him. Being sick is a
 * break of kind Ill (Sick256, Breaks253): which days, and when he is back. When he is back the
 * plan goes on in full.
 *
 * What is left here of the old illness steps:
 *   · `ladderStep`: ONE question for the rule book — is he sick today (no suggestion to train),
 *     or not. The app hands in the sick break as `health` (Sick256.health); nothing else is read.
 *   · the names of the old steps and taps, so files written before 2.56 (and by a device still on
 *     an older version) keep reading. None of them changes anything any more.
 *   · the moves that make days lighter after days AWAY (BackPlan253) and for the old
 *     "back after a break" card: half and easy, three quarters, easy.
 */

public enum RBLadder: String, Codable, Equatable, Sendable {
    case none
    /* Sick today: no training, no suggestion to train. */ case rest
    /* Before 2.56 (kept so an old value still reads; never a step any more). */
    case paused, easyDays, cold, week1, week2, back, outLong
}

public struct RBLadderState: Equatable, Sendable {
    public let step: RBLadder
    /* First day of the sick break ("" when he is not sick). */
    public let from: String
    public let to: String

    public init(step: RBLadder, from: String, to: String) { self.step = step; self.from = from; self.to = to }
}

public enum RuleBookWords {}

extension RuleBookWords {
    public static let rowInstead = "The same, but row instead of each run"
    public static let sickWords = "You are sick: training is paused."
    static let week2Text = "Three quarters: about three quarters of the planned minutes, one hard session mid-week."
}

extension RuleBook {

    /* The first ill day of an illness tapped before 2.56: that illness, or the earlier one it came on top of. */
    public static func wayBackStart(_ h: RBHealthTaps) -> String? {
        guard let ill = h.illSince else { return nil }
        return min(h.wayBackFrom ?? ill, ill)
    }

    /*
     * Is he sick today? `.rest` from the first day in `health.illSince` until a well day is known
     * (the app hands in a sick break that covers today as exactly that, Sick256.health); `.none`
     * otherwise. Since 2.56 there is no other step: no Stop sign pause, no way back.
     */
    public static func ladderStep(_ input: RuleBookInput) -> RBLadderState {
        let h = input.health
        guard let ill = h.illSince, ill <= input.today, h.symptomFreeSince == nil else { return RBLadderState(step: .none, from: "", to: "") }
        return RBLadderState(step: .rest, from: ill, to: "")
    }

    /* The open sessions on these days that a ladder step may change (never a sim, the race or race week — L6). */
    static func ladderSessions(_ input: RuleBookInput, days: [String], tests: Bool = true) -> [RBSession] {
        input.sessions.filter { s in
            let l = labels(s)
            return days.contains(s.day) && s.counts && s.status == .open && !l.sim && !l.race && (tests || !l.test)
                && input.week(of: s.day) != input.settings.raceWeek
        }
    }

    /*
     * How far cards he took before 2.56 have brought each session down already (percent of the
     * plan's own minutes), so the lighter days after days away never cut the same session twice.
     */
    static func lightened(_ input: RuleBookInput) -> [String: Int] {
        var out: [String: Int] = [:]
        for r in input.log where r.trigger == .section5 {
            guard case .took(let i)? = r.answer, let moves = r.choice(i) else { continue }
            let to = r.key.hasPrefix("week2|") ? 75 : (r.key.hasPrefix("cold|") ? 70 : 50)
            for case .shorten(let id, _) in moves { out[id] = min(out[id] ?? 100, to) }
        }
        return out
    }

    /* Shorter to `n` percent of the plan, and easy — less only what an earlier card of this way back has done. */
    static func lighten(_ s: RBSession, to n: Int, easy: Bool, instead: RBSubstitute?, at: [String: Int]) -> [Move] {
        var moves: [Move] = []
        let now = at[s.id] ?? 100
        if now > n { moves.append(.shorten(session: s.id, minutes: percent(s.plannedMin, n * 100 / now))) }
        if easy && !(at[s.id] != nil && alreadyEasy(s)) { moves.append(.makeEasier(session: s.id, instead: instead)) }
        return moves
    }

    /* Week 1 back: half, all easy; keys, bricks and tests dropped. */
    static func ladderWeek1(_ input: RuleBookInput, days: [String], rowInstead: Bool = false, tests: Bool = true,
                            at: [String: Int] = [:]) -> [Move] {
        var moves: [Move] = []
        for s in ladderSessions(input, days: days, tests: tests) {
            let l = labels(s)
            if l.key || l.brick || l.test { moves.append(.drop(session: s.id)); continue }
            moves += lighten(s, to: 50, easy: true, instead: rowInstead && s.sport == .run ? .row : nil, at: at)
        }
        return moves
    }

    /* Week 2 back: three quarters; all easy but the one mid-week quality session of highest priority. */
    static func ladderWeek2(_ input: RuleBookInput, days: [String], rowInstead: Bool = false, tests: Bool = true,
                            at: [String: Int] = [:]) -> [Move] {
        let list = ladderSessions(input, days: days, tests: tests)
        let quality = list.first { $0.slot == .bikeQuality && !labels($0).test } ?? list.first { $0.slot == .runQuality && !labels($0).test }
        var moves: [Move] = []
        for s in list {
            // A test in this time is dropped, not shortened (spec: tests missed then are not repeated).
            if labels(s).test { moves.append(.drop(session: s.id)); continue }
            moves += lighten(s, to: 75, easy: s.id != quality?.id, instead: rowInstead && s.sport == .run ? .row : nil, at: at)
        }
        return moves
    }

    /* Easy and shorter at `percent`; keys and tests dropped when `dropKeys`. */
    static func ladderEasy(_ input: RuleBookInput, days: [String], percent n: Int, dropKeys: Bool, at: [String: Int] = [:]) -> [Move] {
        var moves: [Move] = []
        for s in ladderSessions(input, days: days) {
            let l = labels(s)
            if dropKeys && (l.key || l.test) { moves.append(.drop(session: s.id)); continue }
            moves += lighten(s, to: n, easy: true, instead: nil, at: at)
        }
        return moves
    }

    static func days(from: String, count: Int) -> [String] { (0..<max(0, count)).map { PlanView.addDays(from, $0) } }
}
