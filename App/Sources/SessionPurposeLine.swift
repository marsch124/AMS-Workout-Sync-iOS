import SwiftUI
import WorkoutCore

/*
 * "Why this session?" (round 28, pick 41): the one grey line under a planned
 * session's title. The rules are in Core (`SessionPurpose`); this only gathers
 * what they need from the plan.
 */
extension Store {
    func purposeLine(for w: Workout) -> String? {
        guard w.discipline.id != "rest", let view else { return nil }
        let sport = w.discipline.id
        let minutes = { (x: Workout) in Int(((Plan.plannedSeconds(x, view.mapping) ?? 0) / 60).rounded()) }
        let typical = SessionPurpose.typicalMinutes(view.plan.filter { $0.discipline.id == sport }.map(minutes))
        let monday = PlanView.weekStart(w.dayKey)
        let tag = book?.weeks.first { $0.monday == monday }.map { RuleBook.tag(of: $0, raceWeek: RuleBookSettings().raceWeek) }
        return SessionPurpose.line(PurposeInput(
            sport: sport, title: w.title, intensity: w.planned.intensity, plannedMin: minutes(w),
            phase: w.phase, isKey: w.isKey, typicalMin: typical, weekTag: tag))
    }
}

/*
 * The line itself: grey, footnote size, under the title. Nothing when the rules cannot name the session
 * and the plan gives no purpose. 2.50 (T15): on a session's page the plan's own "Purpose" joins it, so the
 * page shows ONE "Why:" line instead of a Why line and a Purpose block (`SessionWhy.line`).
 */
struct SessionWhyLine: View {
    @EnvironmentObject var store: Store
    let workout: Workout
    /* The plan's own purpose words (its "Purpose" or "Why" blocks), when the page folds them in. */
    var purpose: String? = nil

    var body: some View {
        if let line = SessionWhy.line(purpose: purpose, reason: store.purposeLine(for: workout)) {
            Text(line)
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("session-why")
        }
    }
}
