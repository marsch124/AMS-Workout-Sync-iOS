import SwiftUI
import WorkoutCore

/*
 * 2.53 (his pick, 24 Dec 2026: "One Change button"): the Move page is part of the one Change sheet now
 * (Change253.swift: Move · Swap · Shorten · Rest day). This name stays so that anything that still
 * opens "the Move page" lands in that one place, on Move.
 *
 * What changed on the way (the fault of 14 Dec 2026, a missed session is gone for ever): the quick
 * button says "Tomorrow" (it was "+1 day"), the day wheel starts today, and the swap list offers only
 * sessions of today and later — it used to offer sessions up to ten days back ("3 days ago").
 */
struct MoveView: View {
    let workout: Workout
    var body: some View { ChangeSheet253(workout: workout, start: .move) }
}
