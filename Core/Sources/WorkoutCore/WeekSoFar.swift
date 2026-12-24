import Foundation

/*
 * The week so far, per sport: done of planned, Monday to Sunday. It is the
 * Plan page's own "By sport" count (PlanOverview.bySport: rest days left out,
 * done = what the watch said, else what was planned).
 *
 * 2.53 (D5): the rows hold the plan's sessions only, so they add up to the
 * week line above them. Extras that count as training used to be added to the
 * rows and ALSO stood in their own amber line: they were shown twice, and the
 * rows came to more than the line. They now stand in the amber line alone.
 * `extras` is still taken so the call on Today stays as it is; it is not used.
 */
public enum WeekSoFar {
    public static func sums(plan: [Workout], extras: [ExtraSummary], mapping: Mapping, today: String) -> [PlanOverview.SportHours] {
        let monday = PlanView.weekStart(today)
        return PlanOverview.bySport(plan, mapping, from: monday, to: PlanView.addDays(monday, 6))
    }

    /* The week line above the rows: planned and done time of the plan's sessions, Monday to Sunday. */
    public static func line(plan: [Workout], mapping: Mapping, today: String) -> PlanOverview.Hours {
        let monday = PlanView.weekStart(today)
        return PlanOverview.hours(plan, mapping, from: monday, to: PlanView.addDays(monday, 6))
    }
}
