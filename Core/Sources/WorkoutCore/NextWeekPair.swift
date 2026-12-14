import Foundation

/*
 * 2.49 Sunday: one place for next week's changes. Two engines can each offer
 * a change to next week — the rules ("Next week, tuned") and the Coach's
 * Sunday check-in card. They stay two engines; this only decides how they
 * stand together under Today's one heading "Next week", the rules' offer
 * first, and what each says once he has applied the other:
 *
 *   - He applied the Coach's card: the rules' offer is withdrawn, with one
 *     line. (It was worked out for the plan as it stood before.) If he undoes
 *     the Coach's change, the rules' offer is judged again and may come back.
 *   - He took the rules' offer: the Coach's card is judged again against the
 *     changed plan (CoachChange.stillFits). It says so, and can only be
 *     applied if it still fits.
 */
public enum NextWeekPair {
    public static let heading = "Next week"

    public enum Rules: Equatable, Sendable {
        /* Nothing from the rules now (not its time, kept, or already answered on another day). */
        case none
        /* "Next week stays as planned". */
        case stays
        /* The card is open. */
        case open
        /* Taken, and still in the plan. */
        case taken
    }

    public enum Coach: Equatable, Sendable {
        /* No check-in card for next week. */
        case none
        case open
        case applied
        /* Cancelled or undone: no longer shown on Today. */
        case closed
    }

    public struct Shown: Equatable, Sendable {
        /* The rules' card (or its "stays" line, or its "Changed — Undo") may show. */
        public var rules: Bool
        /* One grey line in the rules' place, when it is withdrawn. */
        public var rulesLine: String?
        public var coach: Bool
        /* One line on the Coach's card about the other offer. */
        public var coachLine: String?
        /* False: the Coach's card shows no Apply. */
        public var coachMayApply: Bool
    }

    public static let withdrawn = "Withdrawn: you changed next week with the Coach."
    public static let coachStillFits = "You took \u{201C}\(NextWeekTune.title)\u{201D}. This card was checked against the changed plan and still fits."
    public static let coachNoLongerFits = "No longer fits: you changed next week with \u{201C}\(NextWeekTune.title)\u{201D}."

    public static func judge(rules: Rules, coach: Coach, coachFits: Bool) -> Shown {
        // A cancelled or undone Coach card has nothing left to decide: it stays in Coach, not on Today.
        var s = Shown(rules: rules != .none, rulesLine: nil, coach: coach == .open || coach == .applied, coachLine: nil,
                      coachMayApply: coach == .open)
        if coach == .applied, rules == .open || rules == .stays {
            s.rules = false
            s.rulesLine = withdrawn
        }
        if rules == .taken, coach == .open {
            s.coachLine = coachFits ? coachStillFits : coachNoLongerFits
            s.coachMayApply = coachFits
        }
        return s
    }

    /* The Monday the pair is about while it may show on Today: all of Sunday (tomorrow) and all of Monday (today). */
    public static func monday(today: String) -> String? {
        switch RuleBook.weekday(today) {
        case 6: return PlanView.addDays(today, 1)
        case 0: return today
        default: return nil
        }
    }
}
