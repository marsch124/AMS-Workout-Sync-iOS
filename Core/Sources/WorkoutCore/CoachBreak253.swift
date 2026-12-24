import Foundation

/*
 * 2.53 (A7): what the Coach is told about an illness, a rest and a break.
 *
 * Until now the Coach knew nothing of them: it proposed training while he was
 * resting, and spoke of "catching up" afterwards. Now the app's own record goes
 * to it in a few plain lines, in the app's own words:
 *   · the Stop sign, when it is on;
 *   · the step he is on ("On the way back after illness: step 4 of 5, Three
 *     quarters, until Tue 29 Dec"), or that he is resting;
 *   · a break of kind Ill he entered himself that still runs: the same as resting;
 *   · one that ended in the last 7 days: coming back (lighter only, no test) — fix round 2;
 *   · his illnesses of the last 30 days by their label ("Ill · 2–23 Dec"). Breaks
 *     named Travel or Other are never sent: the Coach does not need them;
 *   · and what follows from them: sessions that passed are gone, nobody is
 *     behind, and which change cards the app accepts now.
 *
 * Pure: no clock but the `today` handed in, no files. Nothing here is medical:
 * days, steps and the names he chose.
 */
public enum CoachBreak253 {

    /* A break that ended longer ago than this is no longer told. */
    public static let lookBackDays = 30

    public static let heading = "ILLNESS AND BREAKS (the app's own record, from his own taps):"

    public static let goneRule = "Sessions that passed in a break or while he was ill are gone: never made up, never moved, never owed. After a break never speak of being behind, of catching up or of lost time; start from today."
    public static let restCardRule = "While he rests, the only change card the app accepts turns sessions into rest (drop or restDay). Send no other card."
    public static let lighterCardRule = "On this step a change card may only make things lighter: never longer, harder or a new session."
    public static let noTestRule = "Never propose a test (swim, bike or run) before the way back is over and one normal week has passed."

    /* From his taps: the list of breaks is worked out here (illnesses, and the breaks he entered). */
    public static func lines(health: RBHealthTaps, past: [RBHealthTaps] = [], settings: RuleBookSettings = RuleBookSettings(),
                             entered: [TrainingBreak] = [], today: String) -> [String] {
        lines(health: health, settings: settings,
              breaks: Breaks253.list(health: health, past: past, settings: settings, entered: entered, today: today), entered: entered, today: today)
    }

    /*
     * A break of kind Ill he entered himself and left "still running": for the Coach the same as the
     * rest step. An illness from his Not well taps is not one of these: it has its own steps (a cold
     * trains on, easy). `breaks` is the app's list, which has the last word on whether it still runs.
     */
    public static func enteredIll(entered: [TrainingBreak], breaks: [TrainingBreak], today: String) -> TrainingBreak? {
        func runs(_ b: TrainingBreak) -> Bool { !b.removed && b.kind == .ill && b.from <= today && b.isRunning(today: today) }
        guard breaks.contains(where: runs) else { return nil }
        return entered.filter(runs).min { ($0.from, $0.id) < ($1.from, $1.id) }
    }

    /*
     * Fix round 2 (second reviewer, finding 4): a break of kind Ill he entered himself that ENDED — by
     * itself on his first session, or by his own hand — in the last `comingBackDays` days. For the Coach he
     * is coming back: a change card may only make things lighter, no test, and the app's doctor line goes
     * under the answer. Before, the Coach treated him as fully well from the minute the break ended.
     * Nil while an Ill break still runs (that is `enteredIll`, the rest step), and for Travel and Other.
     */
    public static let comingBackDays = 7

    public static func comingBack(entered: [TrainingBreak], breaks: [TrainingBreak], today: String) -> TrainingBreak? {
        if breaks.contains(where: { !$0.removed && $0.kind == .ill && $0.from <= today && $0.isRunning(today: today) }) { return nil }
        let first = PlanView.addDays(today, -comingBackDays)
        return entered.filter { b in
            guard !b.removed, b.kind == .ill, Breaks253.isHisOwn(b), let to = b.to else { return false }
            return to < today && to >= first
        }.max { (($0.to ?? ""), $0.id) < (($1.to ?? ""), $1.id) }
    }

    /*
     * The plan's input as a Coach card is judged: with an entered illness running it stands on the rest step.
     * Fix round 2: with one that ended in the last 7 days (`back`) it stands on a step where a card may only
     * make things lighter — the app's own way-back handling (CoachChange.problem), nothing new.
     */
    public static func judged(_ input: RuleBookInput, illBreak: TrainingBreak?, back: TrainingBreak? = nil) -> RuleBookInput {
        let step = RuleBook.ladderStep(input).step
        if let b = illBreak {
            guard ![.paused, .rest].contains(step) else { return input }
            var out = input
            out.health = RBHealthTaps(illSince: b.from, illness: .belowNeck)
            return out
        }
        // Only where his own taps do not already hold him on a step: none, or "Back on your plan".
        guard let b = back, [.none, .back].contains(step) else { return input }
        var out = input
        out.health = RBHealthTaps(illSince: b.from, illness: .aboveNeck)   // the lighter-only step, with no last day of its own
        return out
    }

    /* The app's own doctor line goes under the answer, whatever his sentence says: the Stop sign, resting, a cold or a way-back step. */
    public static func needsDoctorLine(health: RBHealthTaps, settings: RuleBookSettings = RuleBookSettings(),
                                       breaks: [TrainingBreak] = [], entered: [TrainingBreak] = [], today: String) -> Bool {
        if let stop = health.stopSignSince, stop <= today, PauseShare.stopOn(health) { return true }
        if ReturnLadder.stairs(health: health, settings: settings, today: today).contains(where: { $0.state == .current }) { return true }
        if enteredIll(entered: entered, breaks: breaks, today: today) != nil { return true }
        // Fix round 2: and in the 7 days after an illness he entered himself ended.
        return comingBack(entered: entered, breaks: breaks, today: today) != nil
    }

    /* From a list of breaks already made (the app's shared list). Empty when there is nothing to tell. */
    public static func lines(health: RBHealthTaps, settings: RuleBookSettings = RuleBookSettings(),
                             breaks: [TrainingBreak], entered: [TrainingBreak] = [], today: String) -> [String] {
        var out: [String] = []
        var resting = false, lighterOnly = false, wayBack = false

        if let stop = health.stopSignSince, stop <= today, PauseShare.stopOn(health) {
            out.append("The Stop sign is on since \(day(stop)): a doctor has to see him before he trains again. Propose no training.")
            resting = true
        }

        let stairs = ReturnLadder.stairs(health: health, settings: settings, today: today)
        let now = stairs.first { $0.state == .current }
        if let own = enteredIll(entered: entered, breaks: breaks, today: today), now?.step != .rest {
            resting = true
            out.append("He is ill since \(day(own.from)) (he entered it himself, still running): no training until he says he is well. Propose no training.")
        } else if let now {
            let of = "step \(now.number) of \(stairs.count)"
            let next = stairs.first { $0.number == now.number + 1 }
            switch now.step {
            case .rest:
                resting = true
                var line = "Resting after illness since \(day(now.from.isEmpty ? (health.illSince ?? today) : now.from)) (\(of)): no training until he has felt completely well for 2 full days."
                if let well = health.symptomFreeSince, well <= today {
                    line += " He feels well since \(day(well))"
                    if let back = next?.from, !back.isEmpty { line += "; easy training starts again \(day(back))" }
                    line += "."
                } else {
                    line += " He has not yet said that he feels well."
                }
                out.append(line)
            case .cold:
                wayBack = true; lighterOnly = true
                out.append("He has a cold since \(day(now.from.isEmpty ? (health.illSince ?? today) : now.from)) (\(of)): easy and shorter sessions while it lasts.")
            default:
                wayBack = true; lighterOnly = now.step != .back   // as CoachChange.problem judges it
                var line = "On the way back after illness: \(of), \(now.title)"
                if !now.to.isEmpty { line += ", until \(day(now.to))" }
                line += ". The app\u{2019}s words for this step: \u{201C}\(now.words)\u{201D}"
                if let next, !next.title.isEmpty { line += " Then step \(next.number): \(next.title)." }
                out.append(line)
            }
        }

        // Fix round 2: an illness he entered himself ended in the last 7 days, and his own taps hold him on no
        // lighter step: he is coming back all the same.
        if !resting, !lighterOnly, let b = comingBack(entered: entered, breaks: breaks, today: today), let to = b.to {
            wayBack = true; lighterOnly = true
            out.append("He was ill until \(day(to)) (he entered it himself) and is coming back: treat the days until \(day(PlanView.addDays(to, comingBackDays))) as the first week back, easy and no longer than planned.")
        }

        let from = PlanView.addDays(today, -lookBackDays)
        let recent = breaks.filter { $0.kind == .ill && !$0.removed && $0.from <= today && $0.lastDay(today: today) >= from }
        if !recent.isEmpty {
            let parts = recent.map { b -> String in
                let n = b.dayCount(today: today)
                let days = "\(n) day\(n == 1 ? "" : "s")"
                return b.label(today: today) + (b.isRunning(today: today) ? " (still running, \(days) so far)" : " (\(days))")
            }
            out.append("His illness breaks of the last \(lookBackDays) days: " + parts.joined(separator: "; ") + ".")
        }

        guard !out.isEmpty else { return [] }
        out.append(goneRule)
        if resting {
            out.append(restCardRule)
        } else if wayBack {
            if lighterOnly { out.append(lighterCardRule) }
            out.append(noTestRule)
        }
        return out
    }

    /* "Tue 29 Dec": the day key read as written, whatever the device's time zone. */
    static func day(_ key: String) -> String {
        guard let d = parseDayKey(key) else { return key }
        let f = DateFormatter(); f.calendar = utc; f.timeZone = utc.timeZone
        f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM"
        return f.string(from: d)
    }
}
