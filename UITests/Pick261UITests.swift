import XCTest

/* 2.61: the workout's page (buttons at the foot, Missed in one tap with Undo, results first) and a tap on a day of This week. Invented data. */
final class Pick261UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ env: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_WEATHER"] = "1"   // never ask the simulator where it is: its location service can hang and hold the app
        for (k, v) in env { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func openRun(_ app: XCUIApplication) {
        let run = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(run.waitForExistence(timeout: 15), "no session card for today")
        run.tap()
        XCTAssertTrue(app.staticTexts["session-title"].waitForExistence(timeout: 5), "the session did not open")
    }

    func testMissedIsOneTapAtTheFootAndUndoTakesItBack() {
        let app = launch()
        openRun(app)
        let missed = app.buttons["session-missed"]
        XCTAssertTrue(missed.waitForExistence(timeout: 5) && missed.isHittable, "Missed is not at the foot of the page")
        XCTAssertTrue(app.buttons["session-done-as-planned"].isHittable && app.buttons["session-log-details"].isHittable)
        missed.tap()
        let undo = app.buttons["today-action-undo-0"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "no Undo after Missed")
        XCTAssertEqual(app.alerts.count, 0, "Missed still asks")
        XCTAssertTrue(any(app, "today-action-0").label.hasPrefix("Marked missed"))
        XCTAssertFalse(missed.exists)
        undo.tap()
        XCTAssertTrue(missed.waitForExistence(timeout: 5), "Undo did not take Missed back")
        XCTAssertFalse(any(app, "session-marked-missed").exists)
    }

    func testADoneSessionShowsResultsFirstAndFoldsThePlan() {
        let app = launch()
        openRun(app)
        XCTAssertTrue(any(app, "session-why").exists)
        app.buttons["session-done-as-planned"].tap()
        let fold = app.buttons["session-plan-fold"]
        XCTAssertTrue(fold.waitForExistence(timeout: 5), "no folded plan")
        XCTAssertTrue(app.staticTexts["Duration"].exists, "no figures")
        XCTAssertFalse(any(app, "session-why").exists, "the plan is not folded")
        for _ in 0..<5 where !fold.isHittable { app.swipeUp() }
        fold.tap()
        XCTAssertTrue(any(app, "session-why").waitForExistence(timeout: 3), "the plan did not unfold")
        // Back on Today the card says what he did, without Why.
        app.navigationBars.buttons.firstMatch.tap()
        let facts = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(facts.waitForExistence(timeout: 5))
        XCTAssertFalse(facts.label.contains("Why:"), facts.label)
        XCTAssertFalse(facts.label.contains("Z2"), facts.label)
    }

    /* 2.63: a day opens as a page with all its workouts; a card opens its workout. A rest day opens too. */
    func testATapOnADayShowsItsWorkouts() {
        let app = launch()
        let line = any(app, "week-line")
        XCTAssertTrue(line.waitForExistence(timeout: 15))
        XCTAssertFalse(line.label.contains("planned"), line.label)
        let day = app.buttons["week-day-2026-09-19"]
        XCTAssertTrue(day.waitForExistence(timeout: 5), "Saturday cannot be tapped")
        for _ in 0..<4 where !day.isHittable { app.swipeUp() }
        day.tap()
        let card = app.buttons["day-session-2026-09-19-bike"]
        XCTAssertTrue(card.waitForExistence(timeout: 5), "the day did not show its workout")
        card.tap()
        XCTAssertTrue(app.staticTexts["session-title"].waitForExistence(timeout: 5), "the card did not open the workout")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        let rest = app.buttons["week-day-2026-09-18"]
        XCTAssertTrue(rest.waitForExistence(timeout: 5))
        rest.tap()
        XCTAssertTrue(any(app, "day-rest").waitForExistence(timeout: 5), "a rest day does not open")
    }
}
