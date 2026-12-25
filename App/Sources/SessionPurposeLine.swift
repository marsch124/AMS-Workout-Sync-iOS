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

    /*
     * 2.53 (E2): the last done session of the same kind before this one (`LastTimeRule253`): the same sport
     * and the same sort of session. Nil when there is none, and for a rest day.
     */
    func lastTime(for w: Workout) -> LastTime253? {
        guard w.discipline.id != "rest", let view else { return nil }
        let sport = w.discipline.id
        func session(_ x: Workout) -> LastTimeSession253 {
            let done = x.logged && !x.missed
            let a = done ? Stats.actualsOf(x, view.mapping) : nil
            return LastTimeSession253(key: x.key, day: x.dayKey, sport: sport, title: x.title, intensity: x.planned.intensity,
                                      plannedMin: Int(((Plan.plannedSeconds(x, view.mapping) ?? 0) / 60).rounded()),
                                      isKey: x.isKey, done: done, minutes: a?.minutes ?? 0, effort: a?.rpe ?? 0, pulse: a?.hr ?? 0)
        }
        // The sort is read within one sport, so only that sport's sessions are looked at.
        return LastTimeRule253.find(for: session(w), among: view.plan.filter { $0.discipline.id == sport }.map(session))
    }
}

/*
 * The line itself: grey, footnote size, under the title. Nothing when the rules cannot name the session
 * and the plan gives no purpose. 2.50 (T15): on a session's page the plan's own "Purpose" joins it, so the
 * page shows ONE "Why:" line instead of a Why line and a Purpose block (`SessionWhy.line`).
 * 2.53 (E2): under it, "Last time: \u{2026}" \u{2014} the last done session of the same kind (see `Store.lastTime`).
 */
struct SessionWhyLine: View {
    @EnvironmentObject var store: Store
    let workout: Workout
    /* The plan's own purpose words (its "Purpose" or "Why" blocks), when the page folds them in. */
    var purpose: String? = nil
    /* 2.56: on a card that names its sport above, a line "Mobility — …" shows without it. */
    var sport: String? = nil

    var body: some View {
        if let line = SessionWhy.line(purpose: purpose, reason: store.purposeLine(for: workout)) {
            Text((sport.map { CardWords256.why(line, sport: $0) } ?? line).bikeWords)
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("session-why")
        }
        // 2.53 (E2): "Last time: Wed 16 Dec \u{00B7} 30 min \u{00B7} effort 2", under the Why line; nothing when there is no last time.
        if let last = store.lastTime(for: workout) {
            Text(LastTimeRule253.line(last))
                .font(.footnote).foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("session-last-time")
        }
    }
}
