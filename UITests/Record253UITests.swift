import XCTest

/*
 * 2.53, lane "record": "Marked from Garmin · Undo" and "How hard was it?" on Today, and the log form
 * on one page with picks instead of typing. Invented plan and invented samples only
 * (AMSWS_GARMIN_MARKS, AMSWS_EFFORT_ASK, AMSWS_FAKE_GARMIN, AMSWS_PLANNED + AMSWS_LOGFORM).
 */
final class Record253UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ more: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        for (k, v) in more { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    func testOneLineSaysWhatTheWatchMarked() {
        let app = launch(["AMSWS_GARMIN_MARKS": "1"])
        let line = app.staticTexts["garmin-marked-0"]
        XCTAssertTrue(line.waitForExistence(timeout: 20), "no Marked from Garmin line on Today")
        XCTAssertTrue(line.label.hasPrefix("Marked from Garmin: "), line.label)
    }

    func testManyMarksAreOneLineWithAListBehindIt() {
        let app = launch(["AMSWS_GARMIN_MARKS": "9"])
        let line = app.staticTexts["garmin-marked-all"]
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        XCTAssertEqual(line.label, "Marked from Garmin: 9 sessions.")
        app.buttons["garmin-marked-look"].tap()
        XCTAssertTrue(app.buttons["garmin-marked-list-done"].waitForExistence(timeout: 5), "the list did not open")
        XCTAssertTrue(app.staticTexts["garmin-marked-list-says"].exists)
        app.buttons["garmin-marked-list-done"].tap()
    }

    func testARealMarkCanBeUndone() {
        // An invented Garmin activity for each of today's open sessions marks them; each mark has its Undo.
        let app = launch(["AMSWS_FAKE_GARMIN": "1", "AMSWS_FAKE_GARMIN_MARK": "1", "AMSWS_TODAY": "2026-09-13"])
        let one = app.staticTexts["garmin-marked-0"], many = app.staticTexts["garmin-marked-all"]
        let deadline = Date().addingTimeInterval(25)
        while !one.exists && !many.exists && Date() < deadline { usleep(300_000) }
        XCTAssertTrue(one.exists || many.exists, "nothing was marked from the invented activities")
        if one.exists {
            XCTAssertTrue(app.buttons["garmin-marked-undo-0"].exists, "a mark without its Undo")
        } else {
            XCTAssertTrue(app.buttons["garmin-marked-look"].exists, "many marks without the way to look at them")
        }
    }

    func testTodayAsksHowHardInFiveStepsOrSkip() {
        let app = launch(["AMSWS_EFFORT_ASK": "1"])
        XCTAssertTrue(app.staticTexts["effort-ask-question"].waitForExistence(timeout: 20), "Today does not ask How hard was it?")
        for figure in [2, 4, 6, 8, 10] { XCTAssertTrue(app.buttons["effort-ask-step-\(figure)"].exists, "step \(figure) is missing") }
        XCTAssertTrue(app.buttons["effort-ask-skip"].exists)
    }

    func testTheLogFormPicksOnOnePage() {
        let app = launch(["AMSWS_PLANNED": "run", "AMSWS_LOGFORM": "1"])
        let time = app.buttons["pick-actualDuration"]
        XCTAssertTrue(time.waitForExistence(timeout: 20), "the log form has no Time row")
        XCTAssertTrue(time.label.hasPrefix("Time, "), time.label)
        XCTAssertTrue(app.buttons["log-cancel"].exists)
        XCTAssertTrue(app.buttons["log-save"].isEnabled, "the main button must never be grey")
        // The plan's time is already in, so Save has something to save and says what.
        XCTAssertTrue(app.staticTexts["log-saves"].waitForExistence(timeout: 5))
        time.tap()
        XCTAssertTrue(app.buttons["pick-actualDuration-done"].waitForExistence(timeout: 5), "the wheels did not open")
        XCTAssertTrue(app.buttons["pick-actualDuration-clear"].exists)
        app.buttons["pick-actualDuration-done"].tap()
        let firm = app.buttons["log-effort-step-6"]
        if firm.exists {
            firm.tap()
            XCTAssertTrue(app.staticTexts["log-saves"].label.contains("effort Firm 6"), app.staticTexts["log-saves"].label)
        }
    }
}
