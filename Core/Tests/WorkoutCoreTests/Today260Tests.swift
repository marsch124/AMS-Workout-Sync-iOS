import XCTest
@testable import WorkoutCore

/* 2.60: the weather card's figures, and where "Changed your plan … Undo" stands. Invented values only. */
final class Today260Tests: XCTestCase {
    func testWeatherFigures() {
        func h(_ hour: Int, _ rain: Double, feels: Double = 11) -> WeatherHour { WeatherHour(hour: hour, tempC: 11, feelsC: feels, windMs: 1.2, rainPercent: rain) }
        let dry = WeatherLine.facts([h(9, 0), h(10, 39)], from: 9, to: 10)
        XCTAssertEqual(dry?.temp, 11); XCTAssertEqual(dry?.wind, 1); XCTAssertNil(dry?.rain); XCTAssertNil(dry?.feels)
        XCTAssertEqual(WeatherLine.facts([h(14, 40, feels: 7), h(15, 0, feels: 7), h(16, 80, feels: 7)], from: 8, to: 18)?.rain, "14–16")
        XCTAssertEqual(WeatherLine.facts([h(14, 40, feels: 7)], from: 8, to: 18)?.feels, 7)
        XCTAssertEqual(WeatherLine.facts([h(14, 40)], from: 8, to: 18)?.rain, "14")
        XCTAssertNil(WeatherLine.facts([h(14, 40)], from: 20, to: 21))
    }

    func testATakenCardStandsOnItsSessionsAndOnTodayOnlyWithoutOne() {
        let today = "2026-09-16"
        let took = TodayAction(day: today, kind: .took, subject: "card", detail: "Sun bike: 75 \u{2192} 55 min")
        let missed = TodayAction(day: today, kind: .missed, subject: "run", name: "Wed run")
        let list = [took, missed], cards: [String: Set<String>] = ["card": ["bike", "swim"]]
        func ids(_ key: String, _ l: [TodayAction]) -> [String] { TodayActions.lines(forSession: key, in: l, today: today, cards: cards).map(\.id) }
        XCTAssertEqual(ids("bike", list), [took.id]); XCTAssertEqual(ids("swim", list), [took.id])
        XCTAssertEqual(ids("run", list), [missed.id]); XCTAssertEqual(ids("other", list), [])
        // A newer mark on the changed session never hides the card's Undo; Done itself has no line.
        let later = Date().addingTimeInterval(60)
        let done = TodayAction(day: today, kind: .done, subject: "bike", name: "Sun bike", at: later)
        let moved = TodayAction(day: today, kind: .moved, subject: "bike", name: "Sun bike", toDay: "2026-09-21", at: later)
        XCTAssertEqual(ids("bike", list + [done]), [took.id]); XCTAssertEqual(ids("bike", list + [moved]), [moved.id, took.id])
        let rest = TodayAction(day: today, kind: .notDone, subject: "run", name: "Wed run", detail: TodayActions.restAgainDetail)
        XCTAssertEqual(TodayActions.leftOnToday(list + [rest], today: today, cards: cards) { _ in true }.map(\.id), [rest.id])
        // Nothing on Today while a page holds the Undo; the line stays only when none does and it can still be undone.
        XCTAssertTrue(TodayActions.leftOnToday(list, today: today, cards: cards) { _ in true }.isEmpty)
        XCTAssertEqual(TodayActions.leftOnToday(list, today: today, cards: ["card": []]) { _ in true }.map(\.id), [took.id])
        XCTAssertTrue(TodayActions.leftOnToday(list, today: today, cards: [:]) { _ in false }.isEmpty)
        XCTAssertTrue(TodayActions.leftOnToday(list, today: "2026-09-17", cards: [:]) { _ in true }.isEmpty)
    }
}
