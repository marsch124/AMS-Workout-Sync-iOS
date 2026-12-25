import XCTest

/*
 * 2.54 "Offer it on Today": a watch workout that is not in the plan is offered as an extra workout, with
 * Count it, Not this one and Undo. Invented plan and an invented ride only (AMSWS_WATCH_EXTRA).
 */
final class WatchExtra254UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ sample: String) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_WATCH_EXTRA"] = sample
        app.launch()
        return app
    }

    func testTheRideIsOfferedCountedAndTakenBackForGood() {
        let app = launch("1")
        let offer = app.staticTexts["watch-extra-offer"]
        XCTAssertTrue(offer.waitForExistence(timeout: 20), "Today does not offer the watch's ride")
        XCTAssertEqual(offer.label, "Your watch recorded a bike session, 45m. It is not in your plan.")
        XCTAssertTrue(app.buttons["watch-extra-not"].exists, "no Not this one beside Count it")
        XCTAssertTrue(app.buttons["watch-extra-count"].isEnabled, "the main button must never be grey")

        app.buttons["watch-extra-count"].tap()
        let counted = app.staticTexts["watch-extra-counted"]
        XCTAssertTrue(counted.waitForExistence(timeout: 5), "Count it left no line")
        XCTAssertTrue(counted.label.hasPrefix("Counted as an extra workout: "), counted.label)
        XCTAssertTrue(counted.label.contains("45m"), counted.label)
        XCTAssertFalse(offer.exists, "the offer stayed after Count it")

        app.buttons["watch-extra-undo"].tap()
        let gone = NSPredicate(format: "exists == false")
        wait(for: [expectation(for: gone, evaluatedWith: counted)], timeout: 5)
        XCTAssertFalse(offer.exists, "the offer came back after Undo")
    }

    func testNotThisOnePutsTheOfferAway() {
        let app = launch("1")
        let offer = app.staticTexts["watch-extra-offer"]
        XCTAssertTrue(offer.waitForExistence(timeout: 20))
        app.buttons["watch-extra-not"].tap()
        wait(for: [expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: offer)], timeout: 5)
        XCTAssertFalse(app.staticTexts["watch-extra-counted"].exists)
    }

    func testSeveralAreOneLineWithAListBehindIt() {
        let app = launch("2")
        let line = app.staticTexts["watch-extra-offers"]
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        XCTAssertEqual(line.label, "Your watch recorded 2 workouts that are not in your plan.")
        app.buttons["watch-extra-look"].tap()
        XCTAssertTrue(app.buttons["watch-extra-list-done"].waitForExistence(timeout: 5), "the list did not open")
        XCTAssertTrue(app.staticTexts["watch-extra-list-says"].exists)
        XCTAssertTrue(app.buttons["watch-extra-count-0"].exists)
        XCTAssertTrue(app.buttons["watch-extra-not-1"].exists)
        app.buttons["watch-extra-list-done"].tap()
    }

    func testTheLineAfterCountItHasItsUndo() {
        let app = launch("counted")
        let counted = app.staticTexts["watch-extra-counted"]
        XCTAssertTrue(counted.waitForExistence(timeout: 20))
        XCTAssertTrue(counted.label.hasPrefix("Counted as an extra workout: "), counted.label)
        XCTAssertTrue(app.buttons["watch-extra-undo"].exists, "the counted line has no Undo")
    }
}
