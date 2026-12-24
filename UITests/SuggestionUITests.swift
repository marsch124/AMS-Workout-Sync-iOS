import XCTest

/*
 * The suggestion card on Today, the stop-sign page and the Settings log,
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

    /* Take it: one line under the card's place says "Changed your plan: … · Undo"; Undo takes it back. */
    func testTakeItShowsChangedUndo() {
        let app = launch()
        XCTAssertTrue(app.buttons["suggestion-take"].waitForExistence(timeout: 15), "no card on Today")
        app.buttons["suggestion-take"].tap()
        // 2.49: the taken card is one line of today's actions, "Changed your plan: … · Undo".
        XCTAssertTrue(app.staticTexts["today-action-0"].waitForExistence(timeout: 5), "no Changed line")
        let undo = app.buttons["today-action-undo-0"]
        XCTAssertTrue(undo.exists)
        undo.tap()
        XCTAssertFalse(app.staticTexts["today-action-0"].waitForExistence(timeout: 2), "Undo left the Changed line")
    }

    /* 2.53 (his pick "One button, one sheet"): the ONE Not well button beside Today's title opens the one sheet;
       the red face only records. "When to see a doctor" opens the Stop sign page with its fixed heading;
       2.49: only its button pauses, "I tapped this by mistake" takes it back. */
    func testStopSignPageOpens() {
        let app = launch(suggest: nil)
        let face = app.buttons["feel-0"]
        XCTAssertTrue(face.waitForExistence(timeout: 15), "no Not well face in How do you feel?")
        XCTAssertTrue(app.buttons["feel-5"].exists, "six faces: Great is the last")
        XCTAssertFalse(app.buttons["not-well"].exists, "Today has one place for it: no Not well? pill")
        face.tap()
        XCTAssertFalse(app.buttons["stop-sign"].waitForExistence(timeout: 2), "the red face only records: no sheet")
        let pill = app.buttons["ill-not-well"]
        XCTAssertTrue(pill.waitForExistence(timeout: 5), "no Not well button beside the title")
        pill.tap()
        XCTAssertTrue(app.buttons["not-well-rest"].waitForExistence(timeout: 5), "no Rest today on the sheet")
        let stop = app.buttons["stop-sign"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5), "no Stop sign on the plate")
        stop.tap()
        XCTAssertTrue(app.staticTexts["stop-title"].waitForExistence(timeout: 5), "the stop-sign page did not open")
        XCTAssertFalse(app.staticTexts["stop-paused"].exists, "2.49: opening the stop sign changes nothing")
        XCTAssertTrue(app.buttons["stop-pause"].exists, "no Pause suggestions button")
        app.buttons["stop-pause"].tap()
        XCTAssertTrue(app.staticTexts["stop-paused"].waitForExistence(timeout: 3), "the button did not pause")
        XCTAssertTrue(app.buttons["stop-mistake"].exists)
        app.buttons["stop-mistake"].tap()
        XCTAssertFalse(app.staticTexts["stop-title"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["stop-sign"].exists)
        app.buttons["ill-not-well"].tap()
        XCTAssertTrue(app.buttons["ill-button"].waitForExistence(timeout: 5), "\u{201C}I\u{2019}m ill\u{201D} has its own row on the plate")
    }
}
