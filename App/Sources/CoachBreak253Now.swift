import Foundation
import WorkoutCore

/*
 * 2.53 (A7, A8): what the Coach and the reminders know of his breaks, right now.
 *
 * ONE door to the list of breaks: `breaks()`. Today it reads the illness taps
 * and the illnesses before them; the breaks he enters himself (Travel, Other)
 * join through the shared list — the one line marked REWIRE below.
 * Everything else here is worked out from that list by Core's pure rules.
 */
@MainActor
enum CoachBreak253Now {

    /* Every break, oldest first. */
    static func breaks() -> [TrainingBreak] {
        let keeper = SuggestionKeeper.shared
        guard keeper.readable else { return [] }
        // The shared list, which also holds the breaks he entered (Travel, Other).
        return keeper.breaks
    }

    /* What the Coach is told about illness, rest and breaks (a few plain lines; empty when there is nothing). */
    static func coachLines() -> [String] {
        let keeper = SuggestionKeeper.shared
        guard keeper.readable else { return [] }
        return CoachBreak253.lines(breaks: breaks(), entered: keeper.sickEntered, today: keeper.today)
    }

    /* The app's own doctor line belongs under the Coach's answer now, whatever his sentence says. */
    static func needsDoctorLine() -> Bool {
        let keeper = SuggestionKeeper.shared
        guard keeper.readable else { return false }
        return CoachBreak253.needsDoctorLine(entered: keeper.sickEntered, today: keeper.today)
    }

    /* The input a Coach card is judged by: while a sick break covers today he counts as resting. */
    static func input(_ moment: RBMoment) -> RuleBookInput? {
        // 2.56: the keeper's own input already says "sick" while a sick break covers today; nothing is lighter after it.
        SuggestionKeeper.shared.input(moment)
    }

    /* A break covers today: no reminder is laid. */
    static func breakRuns() -> Bool {
        Reminders.breakRuns(breaks(), today: SuggestionKeeper.shared.today)
    }

    /* Days the morning-after question never asks about: inside a break (sick days are breaks). */
    static func quietDays() -> Set<String> {
        let keeper = SuggestionKeeper.shared
        guard keeper.readable else { return [] }
        let today = keeper.today
        return Breaks253.breakDays(breaks(), today: today)
    }
}
