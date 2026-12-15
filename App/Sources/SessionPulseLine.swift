import SwiftUI
import WorkoutCore

/*
 * 2.50 (T14): on a done session, what the watch measured, in one grey line —
 * "Pulse: 32 of 45 min in zone 2". It takes the place of the score word
 * ("On target" / "A bit hard" / "Too hard"): the word "hard" now belongs only
 * to his own answer, "How hard was it?". The words are `SessionPulse.line` in Core.
 * Zones come from the same reader the score used; the average from the watch's
 * own detail. Nothing measured: no line. Picture: AMSWS_DONE=run AMSWS_FAKE_GARMIN=1
 * (AMSWS_SCORE=on|hard|too picks the invented minutes).
 */
struct SessionPulseLine: View {
    @ObservedObject private var score = SessionScoreReader.shared
    @ObservedObject private var watch = GarminActivityReader.shared
    let workout: Workout
    let mapping: Mapping

    private var scored: Bool { SessionScore.isScored(sport: workout.discipline.id) }
    private var plannedZone: Int? { SessionScore.plannedZone(intensity: workout.planned.intensity) }

    private var zoneSeconds: [Double]? {
        guard scored, GarminKey.isSaved else { return nil }
        #if DEBUG
        if GarminKey.isFake { return SessionScoreReader.invented(key: workout.key, zone: plannedZone ?? 2) }
        #endif
        return score.zones[workout.key]
    }

    var body: some View {
        Group {
            if scored, let line = SessionPulse.line(zoneSeconds: zoneSeconds, plannedZone: plannedZone,
                                                    averageHr: watch.detail(for: workout.key)?.avgHr) {
                Text(line).font(.footnote.monospacedDigit()).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("session-pulse-line")
            } else {
                // A view all the same, or the read below never runs; no room taken (rows are 16 apart).
                Color.clear.frame(height: 0).padding(.top, -16).accessibilityHidden(true)
            }
        }
        .task(id: workout.key) {
            guard scored else { return }
            await score.resolve([.init(key: workout.key, day: workout.dayKey, sport: workout.discipline.id,
                                       seconds: Stats.actualSeconds(workout, mapping))])
        }
    }
}
