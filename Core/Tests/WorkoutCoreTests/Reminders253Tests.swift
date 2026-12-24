import XCTest
@testable import WorkoutCore

/* 2.53 (A8): two days laid ahead, nothing while a break runs, and one morning-after question without a backlog. Invented plan. */
final class Reminders253Tests: XCTestCase {
    // 2026-03-02 is a Monday.
    private func s(_ key: String, _ day: String, _ id: String, _ sport: String, done: Bool = false, missed: Bool = false) -> ReminderSession {
        ReminderSession(key: key, dayKey: day, disciplineId: id, sport: sport, title: sport, seconds: 45 * 60, done: done, missed: missed)
    }

    func testOnlyTodayAndTomorrowAreLaidAhead() {
        XCTAssertEqual(Reminders.eveningDaysAhead, 2)
        XCTAssertEqual(Reminders.sundayDaysAhead, 2)
        XCTAssertTrue(Reminders.withinReach("2026-03-02", today: "2026-03-02", days: 2))
        XCTAssertTrue(Reminders.withinReach("2026-03-03", today: "2026-03-02", days: 2))
        XCTAssertFalse(Reminders.withinReach("2026-03-04", today: "2026-03-02", days: 2))
        XCTAssertFalse(Reminders.withinReach("2026-03-01", today: "2026-03-02", days: 2))
        // A session every day for three weeks, every reminder on: whichever day the app is opened, nothing lies further than tomorrow.
        let plan = (0..<21).map { s("k\($0)", PlanView.addDays("2026-03-02", $0), "run", "Run") }
        let all = ReminderSettings(eveningOn: true, sundayOn: true, missedOn: true)
        for offset in 0..<7 {
            let today = PlanView.addDays("2026-03-02", offset)
            let out = Reminders.schedule(sessions: plan, today: today, nowMinutes: 6 * 60, settings: all, paused: false)
            XCTAssertFalse(out.isEmpty)
            XCTAssertTrue(out.filter { $0.kind != .last }.allSatisfy { $0.day == today || $0.day == PlanView.addDays(today, 1) }, today)
            XCTAssertEqual(out.filter { $0.kind == .evening }.map(\.day), [today, PlanView.addDays(today, 1)])
        }
        // The Sunday notice: not yet on Thursday, laid on Saturday and on Sunday morning; never the Sunday after next.
        let sunday = ReminderSettings(sundayOn: true)
        XCTAssertTrue(Reminders.schedule(sessions: plan, today: "2026-03-05", nowMinutes: 600, settings: sunday, paused: false).filter { $0.kind == .sunday }.isEmpty)
        func sundays(_ today: String, _ minutes: Int) -> [String] {
            Reminders.schedule(sessions: plan, today: today, nowMinutes: minutes, settings: sunday, paused: false).filter { $0.kind == .sunday }.map(\.day)
        }
        XCTAssertEqual(sundays("2026-03-07", 600), ["2026-03-08"])
        XCTAssertEqual(sundays("2026-03-08", 600), ["2026-03-08"])
        XCTAssertEqual(sundays("2026-03-08", 19 * 60), [])
    }

    func testOneLastQuietNoticeOnTheThirdEvening() {
        let plan = (0..<10).map { s("k\($0)", PlanView.addDays("2026-03-02", $0), "run", "Run") }
        let all = ReminderSettings(eveningOn: true, eveningMinutes: 19 * 60, sundayOn: true, missedOn: true)
        func last(_ sessions: [ReminderSession], _ set: ReminderSettings, paused: Bool = false, quiet: Set<String> = []) -> [PlannedReminder] {
            Reminders.schedule(sessions: sessions, today: "2026-03-02", nowMinutes: 600, settings: set, paused: paused, quietDays: quiet)
                .filter { $0.kind == .last }
        }
        // Opened on Monday: Wednesday evening, once, and it is the very last one laid.
        let one = last(plan, all)
        XCTAssertEqual(one.map(\.day), ["2026-03-04"])
        XCTAssertEqual(one.first?.minutes, 19 * 60)
        XCTAssertEqual(one.first?.body, "No more reminders until you open the app.")
        XCTAssertEqual(one.first?.actions, [])
        XCTAssertEqual(Reminders.schedule(sessions: plan, today: "2026-03-02", nowMinutes: 600, settings: all, paused: false).last?.kind, .last)
        XCTAssertEqual(last(plan, ReminderSettings(missedOn: true)).count, 1, "the morning question alone: it stops too")
        // Second fix round: the notice names the device it is laid on (each device lays its own) …
        for (device, words) in [("iPhone", "No more reminders on this iPhone until you open the app here."),
                                ("iPad", "No more reminders on this iPad until you open the app here."),
                                ("Mac", "No more reminders on this Mac until you open the app here.")] {
            let named = Reminders.schedule(sessions: plan, today: "2026-03-02", nowMinutes: 600, settings: all, paused: false, device: device)
            XCTAssertEqual(named.filter { $0.kind == .last }.map(\.body), [words])
        }
        // … and it is not laid when only the Sunday notice is on: no daily reminder stops then.
        XCTAssertTrue(last(plan, ReminderSettings(sundayOn: true)).isEmpty)
        // Not with reminders off, not during a break, not when the plan has nothing left to remind him of.
        XCTAssertTrue(last(plan, ReminderSettings()).isEmpty)
        XCTAssertTrue(last(plan, all, paused: true).isEmpty)
        XCTAssertTrue(last(plan, all, quiet: ["2026-03-04"]).isEmpty)
        XCTAssertTrue(last(Array(plan.prefix(2)), all).isEmpty)
    }

    func testNothingWhileAnyBreakRuns() {
        let today = "2026-03-04"
        XCTAssertFalse(Reminders.breakRuns([], today: today))
        // Still running (no last day), of any kind; on its last day; not once it is over, and not before it starts.
        XCTAssertTrue(Reminders.breakRuns([TrainingBreak(id: "a", kind: .travel, from: "2026-03-01", to: nil)], today: today))
        XCTAssertTrue(Reminders.breakRuns([TrainingBreak(id: "b", kind: .other, from: "2026-03-01", to: "2026-03-04")], today: today))
        XCTAssertTrue(Reminders.breakRuns([TrainingBreak(id: "c", kind: .ill, from: "2026-02-20", to: "2026-03-09")], today: today))
        XCTAssertFalse(Reminders.breakRuns([TrainingBreak(id: "d", kind: .ill, from: "2026-02-20", to: "2026-03-03")], today: today))
        XCTAssertFalse(Reminders.breakRuns([TrainingBreak(id: "e", kind: .travel, from: "2026-03-05", to: nil)], today: today))
        XCTAssertFalse(Reminders.breakRuns([TrainingBreak(id: "f", kind: .travel, from: "2026-03-01", to: nil, removed: true)], today: today))
        // An illness he tapped is such a break from its first day.
        let ill = Breaks253.list(health: RBHealthTaps(illSince: "2026-03-03", illness: .aboveNeck), today: today)
        XCTAssertTrue(Reminders.breakRuns(ill, today: today))
        // Paused: nothing at all is laid.
        let all = ReminderSettings(eveningOn: true, sundayOn: true, missedOn: true)
        let plan = [s("a", "2026-03-03", "run", "Run"), s("b", "2026-03-05", "swim", "Swim")]
        XCTAssertTrue(Reminders.schedule(sessions: plan, today: today, nowMinutes: 0, settings: all,
                                         paused: Reminders.breakRuns(ill, today: today)).isEmpty)
    }

    func testOneMorningAfterQuestionWithoutABacklog() {
        let set = ReminderSettings(missedOn: true)
        func ask(_ plan: [ReminderSession], quiet: Set<String> = []) -> [PlannedReminder] {
            Reminders.schedule(sessions: plan, today: "2026-03-04", nowMinutes: 6 * 60, settings: set, paused: false, quietDays: quiet)
        }
        // One session: one question, and Done and Missed act on it.
        let one = ask([s("a", "2026-03-03", "run", "Run"), s("c", "2026-03-03", "bike", "Bike", done: true)])
        XCTAssertEqual(one.map(\.body), ["Yesterday: Run. Done or missed?"])
        XCTAssertEqual(one.first?.sessionKey, "a")
        XCTAssertEqual(one.first?.actions.map(\.title), ["Done", "Missed"])
        XCTAssertEqual(one.first?.id, "reminder-missed-2026-03-04")
        // Two sessions: still ONE question; no buttons, no session — a tap opens Today, nothing is marked in bulk.
        let two = ask([s("a", "2026-03-03", "run", "Run"), s("b", "2026-03-03", "swim", "Swim")])
        XCTAssertEqual(two.map(\.body), ["Yesterday: Run and Swim. Done or missed?"])
        XCTAssertEqual(two.first?.actions, [])
        XCTAssertNil(two.first?.sessionKey)
        let three = ask([s("a", "2026-03-03", "run", "Run"), s("b", "2026-03-03", "swim", "Swim"), s("d", "2026-03-03", "strength", "Strength")])
        XCTAssertEqual(three.map(\.body), ["Yesterday: 3 sessions. Done or missed?"])
        // Older days are never asked about, and nothing reads as owed.
        XCTAssertTrue(ask([s("o", "2026-03-01", "run", "Run"), s("p", "2026-03-02", "swim", "Swim")]).isEmpty)
        for text in one.map(\.body) + two.map(\.body) + three.map(\.body) {
            for word in ["not logged", "still", "catch", "behind", "owe"] { XCTAssertFalse(text.lowercased().contains(word), text) }
        }
        // Never about a day inside a break or a rest day of an illness.
        XCTAssertTrue(ask([s("a", "2026-03-03", "run", "Run")], quiet: ["2026-03-03"]).isEmpty)
        let days = Breaks253.breakDays([TrainingBreak(id: "x", kind: .ill, from: "2026-02-25", to: "2026-03-03")], today: "2026-03-04")
        XCTAssertTrue(ask([s("a", "2026-03-03", "run", "Run")], quiet: days).isEmpty)
        // Today's own session is asked about tomorrow morning, once.
        let next = Reminders.schedule(sessions: [s("a", "2026-03-03", "run", "Run")], today: "2026-03-03", nowMinutes: 12 * 60, settings: set, paused: false)
        XCTAssertEqual(next.map(\.day), ["2026-03-04"])
    }
}
