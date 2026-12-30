import XCTest

/*
 * 2.53, lane "record": "Marked from Garmin · Undo" on the workout's page (2.62), "How hard was it?" on Today, and the log form
 * on one page with picks instead of typing. Invented plan and invented samples only
 * (AMSWS_EFFORT_ASK, AMSWS_FAKE_GARMIN, AMSWS_PLANNED + AMSWS_LOGFORM).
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

    /* 2.62: what the watch marked is said on the workout's page, with Undo; Today has no line of its own for it. */
    func testARealMarkIsUndoneOnTheWorkoutsPage() {
        // An invented Garmin activity for each of today's open sessions marks them.
        let app = launch(["AMSWS_FAKE_GARMIN": "1", "AMSWS_FAKE_GARMIN_MARK": "1", "AMSWS_TODAY": "2026-09-13"])
        let card = app.buttons["today-session-2026-09-13-strength"]
        XCTAssertTrue(card.waitForExistence(timeout: 20), "no strength card today")
        let marked = expectation(for: NSPredicate(format: "label CONTAINS 'Garmin'"), evaluatedWith: card)
        wait(for: [marked], timeout: 25)
        XCTAssertFalse(app.staticTexts["garmin-marked-0"].exists || app.staticTexts["garmin-marked-all"].exists, "the line is back on Today")
        card.tap()
        // 2.84: in the More button, in place of Not done after all.
        let more = app.descendants(matching: .any)["session-more"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 10), "no More button")
        for _ in 0..<4 where !more.isHittable { app.swipeUp() }
        XCTAssertFalse(app.descendants(matching: .any)["session-garmin-undo"].exists, "the panel is back on the page")
        more.tap()
        let undo = app.buttons["Undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "no Undo in More")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "more"; shot.lifetime = .keepAlways; add(shot)
        XCTAssertTrue(app.staticTexts["Marked from Garmin"].exists, "More does not say what Undo takes back")
        XCTAssertFalse(app.buttons["Not done after all"].exists, "two entries for one thing")
        undo.tap()
        XCTAssertTrue(undo.waitForNonExistence(timeout: 5), "Undo did nothing")
        XCTAssertTrue(app.buttons["session-log-details"].waitForExistence(timeout: 5), "the session is not open again")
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
