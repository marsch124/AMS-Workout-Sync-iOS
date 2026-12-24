import XCTest
@testable import WorkoutCore

/* 2.25, At a glance: the week bars, the ★ count, how the plan is built and where the hours went — invented numbers. */
final class GlanceTests: XCTestCase {
    private let mapping = Mapping(sheets: ["S"], headerRow: 1, firstDataRow: 2, lastDataRow: 40, mode: "simple", sectionColumn: nil,
                                  columns: [:], units: Units(duration: "minutes", distance: "km", paceIsTime: false),
                                  doneValue: "Yes", missedValue: "Missed")

    private func session(_ day: String, _ sport: String, planned: Double = 60, did: Double? = nil, missed: Bool = false,
                         key: Bool = false, title: String = "Invented") -> Workout {
        var results: [String: ResultValue] = [:]
        if let did { results["actualDuration"] = ResultValue(text: "", number: did, date: nil) }
        let logged = did != nil || missed
        var w = Workout(key: day + sport, sheet: "S", row: 1, rows: [1], date: parseDayKey(day)!, dayKey: day, disciplineRaw: sport,
                        discipline: Discipline(id: sport, label: sport.capitalized, synonyms: []), title: title, phase: "",
                        sections: [], planned: Planned(durationRaw: planned, distanceRaw: nil, intensity: "", description: ""),
                        results: results, loggedInSheet: logged, missed: missed, logged: logged)
        if key { w.source = ["Key": "\u{2605}"] }
        return w
    }

    /* Three weeks from Mon 7 Sep 2026: rest on Fridays, the third week easy with a race simulation. */
    private var plan: [Workout] {
        [session("2026-09-07", "swim", did: 50), session("2026-09-08", "bike", planned: 90, did: 100, key: true),
         session("2026-09-09", "run", did: 60), session("2026-09-11", "rest", planned: 0),
         session("2026-09-14", "swim", missed: true, key: true), session("2026-09-15", "bike", planned: 90),
         session("2026-09-16", "strength", planned: 30, did: 30), session("2026-09-18", "rest", planned: 0),
         session("2026-09-21", "swim", planned: 40), session("2026-09-25", "rest", planned: 0),
         session("2026-09-26", "brick", planned: 120, title: "RACE SIM 1 \u{2014} bike and run")]
    }

    private var weeksIn: [Glance.WeekIn] {
        [Glance.WeekIn(number: 1, monday: "2026-09-07", phaseIndex: 0, isEasy: false, isTest: true),
         Glance.WeekIn(number: 2, monday: "2026-09-14", phaseIndex: 0, isEasy: false, isTest: false),
         Glance.WeekIn(number: 3, monday: "2026-09-21", phaseIndex: 1, isEasy: true, isTest: false)]
    }

    func testWeekBarsSplitDoneBySportAndMarkTheSimulation() {
        let weeks = Glance.weeks(plan, mapping, weeks: weeksIn)
        XCTAssertEqual(weeks.map(\.planned), [210.0 * 60, 180.0 * 60, 160.0 * 60])
        XCTAssertEqual(weeks[0].done, ["swim": 50.0 * 60, "bike": 100.0 * 60, "run": 60.0 * 60])
        XCTAssertEqual(weeks[1].done, ["strength": 30.0 * 60])   // the missed swim is not done
        XCTAssertEqual(weeks.map(\.hasSim), [false, false, true])
        XCTAssertTrue(weeks[1].isNow("2026-09-20"))
        XCTAssertFalse(weeks[1].isNow("2026-09-21"))
    }

    func testKeySessionsCountOnlyThoseBeforeToday() {
        XCTAssertEqual(Glance.keys(plan, today: "2026-09-14"), Glance.Keys(done: 1, due: 1, missed: 0))
        XCTAssertEqual(Glance.keys(plan, today: "2026-09-20"), Glance.Keys(done: 1, due: 2, missed: 1))
    }

    func testHowThePlanIsBuiltIsCountedFromThePlan() {
        let b = Glance.built(plan, weeks: Glance.weeks(plan, mapping, weeks: weeksIn))
        XCTAssertEqual(b.restDay, "Friday")
        XCTAssertEqual(b.swims, "1 a week")
        XCTAssertEqual(b.loadHours ?? 0, 3.25, accuracy: 0.001)     // (3.5 + 3.0) / 2, the easy week left out
        XCTAssertEqual(b.topHours ?? 0, 3.5, accuracy: 0.001)
        XCTAssertTrue(Glance.rules(restDay: b.restDay).last!.line.hasSuffix("the Friday rest"))
    }

    func testWhereTheHoursWentSetsDoneAgainstThePlansMix() {
        let shares = Glance.shares(plan, mapping, today: "2026-09-21")
        XCTAssertEqual(shares.map(\.sport), ["swim", "bike", "run", "strength"])
        XCTAssertEqual(shares.reduce(0) { $0 + $1.donePart }, 1, accuracy: 0.0001)
        XCTAssertEqual(shares.first { $0.sport == "bike" }!.planPart, 180.0 / 390.0, accuracy: 0.0001)
        XCTAssertEqual(Glance.hours(100 * 60), "1h 40m")
        XCTAssertEqual(Glance.hours(35 * 60), "35m")
    }
}
