import XCTest

/*
 * The suggestion card on Today and the Settings log,
 * found by identifier. The same invented fortnight as the other screen
 * tests, the app as the plan's home, on Wednesday 16 September 2026.
 * AMSWS_SUGGEST=card puts a card on Today (made by the rule book from two
 * invented poor mornings, or a fixed sample when it stays silent).
 */
final class SuggestionUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(suggest: String? = "card") -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        if let suggest { app.launchEnvironment["AMSWS_SUGGEST"] = suggest }
        app.launch()
        return app
    }

    /* Keep my plan closes the card, and Settings › Suggestions lists it. */
    func testKeepMyPlanClosesTheCardAndItIsLogged() {
        let app = launch()
        let card = app.otherElements["suggestion-card"]
        XCTAssertTrue(app.staticTexts["suggestion-headline"].waitForExistence(timeout: 15), "no card on Today")
        XCTAssertTrue(app.staticTexts["suggestion-why"].exists)
        XCTAssertTrue(app.buttons["suggestion-take"].exists)
        app.buttons["suggestion-keep"].tap()
        XCTAssertFalse(app.staticTexts["suggestion-headline"].waitForExistence(timeout: 2), "the card stayed")
        XCTAssertFalse(card.exists)

        app.buttons["today-settings"].tap()
        let row = app.buttons["settings-suggestions"]
        for _ in 0..<6 where !row.isHittable { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "Settings has no Suggestions row")
        row.tap()
        XCTAssertTrue(app.switches["suggest-on"].waitForExistence(timeout: 5))
        let log = app.descendants(matching: .any)["suggest-log-row"]
        for _ in 0..<4 where !log.exists { app.swipeUp() }
        XCTAssertTrue(log.waitForExistence(timeout: 5), "the kept card is not in the log")
    }

    /* 2.60: Take it leaves no line on Today; "Changed your plan: … · Undo" stands on the changed session's page. */
    private func takeAndOpen() -> XCUIApplication {
        let app = launch(suggest: "real")
        let take = app.buttons["suggestion-take"]
        XCTAssertTrue(take.waitForExistence(timeout: 15), "no card on Today")
        for _ in 0..<4 where !take.isHittable { app.swipeUp() }
        take.tap()
        XCTAssertTrue(take.waitForNonExistence(timeout: 5), "the card stayed")
        XCTAssertFalse(app.staticTexts["today-action-0"].exists, "the Changed line is back on Today")
        let session = app.buttons["today-session-2026-09-16-run"]
        for _ in 0..<4 where !session.isHittable { app.swipeDown() }
        session.tap()
        reveal(app.buttons["today-action-undo-0"], app)
        XCTAssertTrue(app.staticTexts["today-action-0"].label.hasPrefix("Changed your plan"), "no Changed line on the session's page")
        return app
    }

    private func reveal(_ e: XCUIElement, _ app: XCUIApplication) {
        _ = e.waitForExistence(timeout: 5)
        for _ in 0..<4 where !(e.exists && e.isHittable) { app.swipeUp() }
    }

    func testTheChangedSessionsPageHasTheUndo() {
        let app = takeAndOpen()
        app.buttons["today-action-undo-0"].tap()
        XCTAssertTrue(app.staticTexts["today-action-0"].waitForNonExistence(timeout: 5), "Undo left the Changed line")
        XCTAssertFalse(app.staticTexts["session-undo-said"].exists, "Undo did nothing")
    }

    /* Marked done, the changed session still offers its Undo; it works or says why not. */
    func testMarkDoneDoesNotHideTheUndo() {
        let app = takeAndOpen()
        app.buttons["session-done-as-planned"].tap()
        XCTAssertTrue(app.buttons["session-done-as-planned"].waitForNonExistence(timeout: 5))
        let undo = app.buttons["today-action-undo-0"]
        reveal(undo, app)
        XCTAssertTrue(undo.exists, "Mark done hid the card's Undo")
        undo.tap()
        XCTAssertTrue(app.staticTexts["session-undo-said"].waitForExistence(timeout: 3) || !app.staticTexts["today-action-0"].exists, "Undo did nothing and said nothing")
    }
}
