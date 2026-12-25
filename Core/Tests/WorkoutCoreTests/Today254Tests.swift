import XCTest
@testable import WorkoutCore

/* 2.54: Today's phase card (two lines and the mark on the season's bar) and the way back's own sign in the Key. */
final class Today254Tests: XCTestCase {

    private func weeks() -> [PhaseWeek253] {
        // Invented: 4 weeks of Base 1, then 6 of Base 2, Mondays from 3 Aug 2026.
        (0..<10).map { i in
            PhaseWeek253(number: i + 1, monday: PlanView.addDays("2026-08-03", i * 7),
                         phase: i < 4 ? "Base 1 \u{2014} Foundation" : "Base 2 \u{2014} Aerobic Development",
                         isEasy: false, isTest: false, plannedSeconds: 5 * 3600)
        }
    }

    func testTheCardSaysTheLineOnTwoLines() {
        // Wed 9 Sep 2026 is in the sixth week: the second week of Base 2.
        let now = Phases253.now(weeks: weeks(), raceDay: "2026-10-11", today: "2026-09-09")
        let head = Phases253.todayHead(now), rest = Phases253.todayRest(now, pause: .ill)
        XCTAssertEqual(head, "Base 2 \u{00B7} Aerobic development")
        XCTAssertEqual(rest?.hasPrefix("sick, training paused"), true)
        XCTAssertEqual(rest?.contains("race in"), true)
        // The two lines together say exactly what the one line said.
        XCTAssertEqual([head, rest].compactMap { $0 }.joined(separator: " \u{00B7} "), Phases253.todayLine(now, pause: .ill))
        XCTAssertEqual([head, Phases253.todayRest(now)].compactMap { $0 }.joined(separator: " \u{00B7} "), Phases253.todayLine(now))
    }

    func testTheMarkStandsOnThisWeek() {
        let now = Phases253.now(weeks: weeks(), raceDay: nil, today: "2026-09-09")
        // Week 6 of 10, its middle: (5 + 0.5) / 10.
        XCTAssertEqual(Phases253.placeInSeason(now) ?? -1, 0.55, accuracy: 0.0001)
        // Before the plan starts, and with no plan at all: no mark, and nothing to say.
        let before = Phases253.now(weeks: weeks(), raceDay: nil, today: "2026-07-01")
        XCTAssertNil(Phases253.placeInSeason(before))
        let none = Phases253.now(weeks: [], raceDay: nil, today: "2026-09-09")
        XCTAssertNil(Phases253.placeInSeason(none))
        XCTAssertNil(Phases253.todayRest(none))
        XCTAssertNil(Phases253.todayHead(none))
    }

    func testTheKeyOnTodayNamesSickAndNoFaces() {
        let marks = KeyTable253.marks(on: .today)
        XCTAssertTrue(marks.contains(.resting))
        XCTAssertEqual(KeyMark.resting.name(on: .today), "Coral card")
        XCTAssertFalse(marks.map { $0.name(on: .today) }.contains("Pink, three rising bars"))
        XCTAssertFalse(marks.map { $0.name(on: .today) }.contains("Six faces"))
    }
}
