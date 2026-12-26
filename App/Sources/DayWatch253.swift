import Combine
import SwiftUI
import UIKit
import WorkoutCore

/*
 * 2.53 lane "find": the ONE place that knows the day has changed.
 *
 * A Mac left open over night kept yesterday: Today, the week and the month were set once, when the
 * window opened. This watch publishes the day (its key, "2026-12-24") and changes it by itself —
 * at midnight (a timer set to the next midnight), when the system says the time changed
 * significantly (midnight, a new time zone, the clock set), and when the app comes to the front.
 * Both roots observe it (`.followsTheDay`): the store reads everything again, and the wide root moves
 * its week and month on unless he had stepped away on purpose (Core DayTurn253).
 */
@MainActor
final class DayWatch253: ObservableObject {
    static let shared = DayWatch253()

    @Published private(set) var day: String = PlanView.todayKey()
    /* 2.64: the Sunday cards come at 17:00 and at his own Sunday time, also when the app has stood open since before. */
    @Published private(set) var evening = DayWatch253.passed()
    private static var moments: [Int] { [17 * 60, ReminderCentre.shared.settings.sundayMinutes] }
    private static func passed(_ now: Date = Date()) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        return moments.filter { $0 <= (c.hour ?? 0) * 60 + (c.minute ?? 0) }.count
    }
    private var timer: Timer?
    private var bag = Set<AnyCancellable>()

    private init() {
        let centre = NotificationCenter.default
        for name in [UIApplication.significantTimeChangeNotification, UIApplication.didBecomeActiveNotification,
                     UIApplication.willEnterForegroundNotification, .NSCalendarDayChanged] {
            centre.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in Task { @MainActor in self?.look() } }
                .store(in: &bag)
        }
        arm()
    }

    /* Looks at the calendar now; publishes only when the day really is another one. */
    func look() {
        let now = PlanView.todayKey()
        if now != day { day = now }
        GarminReader.shared.lookForKey(); ClaudeClient.shared.lookForKey()
        let late = Self.passed()
        if late != evening { evening = late }
        arm()
    }

    private func arm() {
        timer?.invalidate()
        let now = Date()
        var wait = DayTurn253.secondsToMidnight(from: now)
        for m in Self.moments {
            if let at = Calendar.current.date(bySettingHour: m / 60 % 24, minute: m % 60, second: 1, of: now), at > now { wait = min(wait, at.timeIntervalSince(now)) }
        }
        let t = Timer(timeInterval: wait, repeats: false) { [weak self] _ in Task { @MainActor in self?.look() } }
        t.tolerance = 1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
}

/* What a root does when the day turns: read again, and tell its own pages. */
private struct FollowsTheDay: ViewModifier {
    @EnvironmentObject var store: Store
    @ObservedObject private var watch = DayWatch253.shared
    let turned: (_ was: String, _ now: String) -> Void

    func body(content: Content) -> some View {
        content.onChange(of: watch.evening) { store.objectWillChange.send() }
        .onChange(of: watch.day) { was, now in
            store.objectWillChange.send()   // "today" is worked out when a page is drawn: draw them again
            store.refresh()
            ReminderCentre.shared.replan()
            turned(was, now)
        }
    }
}

extension View {
    /* The root follows the calendar: at midnight and on coming to the front. `turned` gets the old and the new day. */
    func followsTheDay(_ turned: @escaping (_ was: String, _ now: String) -> Void = { _, _ in }) -> some View {
        modifier(FollowsTheDay(turned: turned))
    }
}
