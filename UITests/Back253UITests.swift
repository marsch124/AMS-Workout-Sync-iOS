import XCTest

/*
 * 2.53, lane "back": the Welcome back card and its page, the quiet line for passed sessions,
 * the break sheet, the ONE Not well sheet. Invented plan and invented state (AMSWS_BACK).
 */
final class Back253UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ env: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        for (k, v) in env { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func reveal(_ e: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !(e.exists && e.isHittable) { app.swipeUp() }
    }

    /* Welcome back at the top of Today, the question about the days away, the week counted from today, and the quiet line. */
    func testWelcomeBackCardWeekLineAndQuietLine() {
        let app = launch(["AMSWS_BACK": "welcome"])
        XCTAssertTrue(any(app, "back-welcome").waitForExistence(timeout: 15), "no Welcome back card")
        XCTAssertTrue(any(app, "back-welcome-line").label.hasPrefix("Welcome back. Last session:"))
        XCTAssertTrue(any(app, "back-gap-question").exists, "the days away are not asked about")
        for id in ["back-gap-ill", "back-gap-travel", "back-gap-other", "back-gap-skip"] { XCTAssertTrue(app.buttons[id].exists, id) }
        let week = any(app, "week-line")
        reveal(week, in: app)
        XCTAssertTrue(week.label.hasPrefix("From today:"), "the week line still counts what was not done")
        XCTAssertFalse(any(app, "week-next").exists)
        let line = any(app, "passed-line")
        reveal(line, in: app)
        XCTAssertEqual(line.label, "14 sessions passed while you were away. Nothing to do.")
        XCTAssertTrue(app.buttons["passed-look"].exists, "no Look at them button")
        XCTAssertFalse(any(app, "earlier-next").exists, "the cards of earlier days are back")
    }

    /* A3: "Look at them" opens Sessions on its Missed list — also on a fresh start, when Sessions has not been shown yet. */
    func testLookAtThemOpensTheMissedList() {
        let app = launch()
        let look = app.buttons["passed-look"]
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 15))
        reveal(look, in: app)
        XCTAssertTrue(look.exists && look.isHittable, "Today has no Look at them button for the sessions that passed without a mark")
        look.tap()
        let missed = app.buttons["sessions-filter-missed"]
        XCTAssertTrue(missed.waitForExistence(timeout: 10), "Look at them did not open Sessions")
        let chosen = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: missed)
        XCTAssertEqual(XCTWaiter.wait(for: [chosen], timeout: 5), .completed,
                       "Look at them opened Sessions, but not on its Missed list (Upcoming chosen: \(app.buttons["sessions-filter-upcoming"].isSelected))")
        XCTAssertTrue(any(app, "sessions-session-2026-09-13-strength").waitForExistence(timeout: 5), "the Missed list does not show a session that passed")
    }

    /* The break sheet: kind, From, To, Cancel and Save. */
    func testTheBreakSheetHasCancelAndSave() {
        let app = launch(["AMSWS_BACK": "welcome"])
        XCTAssertTrue(app.buttons["back-gap-travel"].waitForExistence(timeout: 15))
        app.buttons["back-gap-travel"].tap()
        XCTAssertTrue(any(app, "break-kind").waitForExistence(timeout: 5), "the break sheet did not open")
        XCTAssertTrue(any(app, "break-from").exists && any(app, "break-running").exists)
        XCTAssertTrue(app.buttons["break-save"].exists)
        app.buttons["break-cancel"].tap()
        XCTAssertFalse(any(app, "break-kind").waitForExistence(timeout: 2))
    }

    /* "While you were away": what passed and the lighter days, before → after, with one Undo. */
    func testWhileYouWereAwayPage() {
        let app = launch(["AMSWS_BACK": "done", "AMSWS_BACK_PAGE": "1"])
        XCTAssertTrue(any(app, "back-page-gone").waitForExistence(timeout: 15), "the page did not open")
        XCTAssertTrue(any(app, "back-page-gap").exists)
        XCTAssertTrue(any(app, "back-page-kept").exists, "his own changes are not mentioned")
        let undo = app.buttons["back-undo"]
        reveal(undo, in: app)
        XCTAssertTrue(undo.exists, "no Undo")
        app.buttons["back-page-done"].tap()
        XCTAssertEqual(any(app, "back-welcome-line").label, "Day 1 done. First session in 8 days.")
    }

    /* The tests offered again, and the lighter days waiting for iCloud. */
    func testTestsOfferedAgainAndWaitingForICloud() {
        var app = launch(["AMSWS_BACK": "tests"])
        XCTAssertTrue(any(app, "back-tests-question").waitForExistence(timeout: 15), "no tests card")
        XCTAssertTrue(app.buttons["back-tests-yes"].exists && app.buttons["back-tests-no"].exists)
        app.terminate()
        app = launch(["AMSWS_BACK": "waiting"])
        XCTAssertTrue(any(app, "back-waiting-line").waitForExistence(timeout: 15), "no line saying why the lighter days wait")
        XCTAssertTrue(app.buttons["back-lighten-now"].exists)
    }

    /* ONE Not well button beside the title; its one sheet has Rest today, I am ill and When to see a doctor. */
    func testOneNotWellButtonOneSheet() {
        let app = launch(["AMSWS_NOTWELL": "1"])
        XCTAssertTrue(app.buttons["not-well-rest"].waitForExistence(timeout: 15), "the sheet did not open")
        XCTAssertTrue(app.buttons["ill-button"].exists && app.buttons["stop-sign"].exists)
        app.buttons["ill-button"].tap()
        XCTAssertTrue(any(app, "ill-since").waitForExistence(timeout: 5), "no Since when on the illness page")
        app.buttons["ill-close"].tap()
        XCTAssertTrue(app.buttons["ill-not-well"].waitForExistence(timeout: 5), "no Not well button beside the title")
    }
}
