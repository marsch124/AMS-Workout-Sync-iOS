import XCTest

/* Round 30, lane raceweek: the tune-up page, race week and the race report, with invented data. Found by identifier only. Written, not run here. */
final class Raceweek30UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func launch(_ switches: [String], home: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        // The room card is offered only when the app is the plan's home (Store.canChangePlan).
        if home { app.launchEnvironment["AMSWS_HOME"] = "app" }
        for s in switches { app.launchEnvironment[s] = "1" }
        app.launch()
        return app
    }

    func testTheTuneUpPageHasCancelAndSave() {
        let app = launch(["AMSWS_TUNEUP_EDIT"])
        XCTAssertTrue(any(app, "tuneup-name").waitForExistence(timeout: 15))
        for id in ["tuneup-date", "tuneup-size", "tuneup-place", "tuneup-start", "tuneup-cancel", "tuneup-save"] {
            XCTAssertTrue(any(app, id).exists, "missing \(id)")
        }
    }

    func testTheRoomCardOffersTakeItAndKeepMyPlanOrOneGreyLine() {
        let app = launch(["AMSWS_TUNEUP_ROOM"], home: true)
        XCTAssertTrue(any(app, "tuneup-tile-" + "2026-10-11").waitForExistence(timeout: 15))
        let card = any(app, "tuneup-room-card"), grey = any(app, "tuneup-room-grey")
        XCTAssertTrue(card.waitForExistence(timeout: 5) || grey.exists, "neither the card nor the grey line")
        if card.exists {
            XCTAssertTrue(any(app, "tuneup-room-take").exists)
            XCTAssertTrue(any(app, "tuneup-room-keep").exists)
            any(app, "tuneup-room-take").tap()
            XCTAssertTrue(any(app, "tuneup-room-undo").waitForExistence(timeout: 5))
        }
    }

    func testRaceWeekShowsDaysTicksAndTheMorningTimeline() {
        let app = launch(["AMSWS_RACEWEEK"])
        XCTAssertTrue(any(app, "raceweek-page").waitForExistence(timeout: 15))
        any(app, "raceweek-kit").tap()
        XCTAssertTrue(any(app, "race-kit-page").waitForExistence(timeout: 5), "Kit did not open the kit list")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(any(app, "raceweek-head").waitForExistence(timeout: 5))
        XCTAssertEqual(any(app, "raceweek-item-d7-bike-check").value as? String, "done")
        let tick = any(app, "raceweek-item-d1-rack")
        for _ in 0..<5 where !(tick.exists && tick.isHittable) { app.swipeUp() }
        tick.tap()
        XCTAssertEqual(tick.value as? String, "done")
        XCTAssertTrue(any(app, "raceweek-day-1").exists)
        let wake = any(app, "raceweek-morning-04:30")
        for _ in 0..<3 where !wake.exists { app.swipeUp() }
        XCTAssertTrue(wake.exists, "wake-up is 3 hours before a 07:30 start")
    }

    func testRaceWeekCardAlone() {
        let app = launch(["AMSWS_RACEWEEK_CARD"])
        XCTAssertTrue(any(app, "raceweek-card").waitForExistence(timeout: 15))
    }

    func testTheRaceReportShowsEveryLegAndWhatToKeep() {
        let app = launch(["AMSWS_RACE_REPORT"])
        XCTAssertTrue(any(app, "race-report-page").waitForExistence(timeout: 15))
        for leg in ["swim", "t1", "bike", "t2", "run"] { XCTAssertTrue(any(app, "race-report-leg-" + leg).exists, "no tile for \(leg)") }
        XCTAssertTrue(any(app, "race-report-keep").exists)
        XCTAssertTrue(any(app, "race-report-share").exists)
    }

    /* 2.81: a plan writes a whole paragraph as the race's name; no page prints it. */
    func testALongRaceTextNeverStandsAsTheHeading() {
        let long = "RACE \u{2014} IRONMAN 70.3 Lakeville, Sunday 11 July 2027: 1.9 km swim (Lake Blue) / 90 km bike (rolling hills, ~900 m climbing) / 21.1 km run (lakeside, flatter). Execute the plan: steady swim, controlled climbing effort on the bike, run off strong legs."
        for (page, head) in [("AMSWS_RACE_PAGE", "race-countdown"), ("AMSWS_RACEWEEK", "raceweek-head"), ("AMSWS_RACE_REPORT", "race-report-total"), ("AMSWS_RACE_RESULT", "race-result-total")] {
            let app = XCUIApplication()
            app.launchEnvironment["AMSWS_FILE"] = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!.path
            app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
            app.launchEnvironment["AMSWS_RESET"] = "1"
            app.launchEnvironment["AMSWS_RACE_TITLE"] = long
            app.launchEnvironment[page] = "1"
            app.launch()
            let top = any(app, head)
            XCTAssertTrue(top.waitForExistence(timeout: 15), "no heading on \(page)")
            XCTAssertTrue(top.label.contains("IRONMAN 70.3 Lakeville"), top.label)
            XCTAssertFalse(top.label.contains("RACE") || top.label.contains("1.9 km") || top.label.contains("Execute"), top.label)
            XCTAssertLessThan(top.frame.height, 150, "the heading of \(page) is too tall")
        }
    }
}
