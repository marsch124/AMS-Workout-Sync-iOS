import XCTest

/*
 * 2.53 (A7): the Coach's change card has its two buttons as on Today's suggestion card; a card the
 * app refuses says why, says that nothing changes, and has no button that takes it; "I've been ill"
 * gets an answer. Fake key, no network, invented chat.
 */
final class CoachCard253UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func app(_ extra: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        // The invented card is made from the sessions the app may change (SuggestionKeeper.input), and that needs the
        // app to be the plan's home. Without this line no card was made at all (first run of these tests, 24 Dec 2026).
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_FAKE_CLAUDE"] = "1"
        app.launchEnvironment["AMSWS_TAB"] = "coach"
        for (k, v) in extra { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    private func find(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testTheCardHasItsTwoButtons() {
        let app = app(["AMSWS_COACH": "card"])
        XCTAssertTrue(find(app, "coach-card-apply").waitForExistence(timeout: 30), "no button that takes the change")
        XCTAssertTrue(find(app, "coach-card-cancel").exists, "no button that keeps the plan")
        XCTAssertFalse(find(app, "coach-card-refused").exists, "an allowed card says it is refused")
    }

    func testARefusedCardSaysWhyAndHasNoTakingButton() {
        let app = app(["AMSWS_COACH": "refused"])
        XCTAssertTrue(find(app, "coach-card-broken").waitForExistence(timeout: 30), "no reason on the refused card")
        XCTAssertTrue(find(app, "coach-card-refused").exists, "the card does not say that nothing changes")
        XCTAssertFalse(find(app, "coach-card-apply").exists, "a refused card offers to take it")
        find(app, "coach-card-cancel").tap()
        XCTAssertTrue(find(app, "coach-card-cancelled").waitForExistence(timeout: 5), "Close did not put the card away")
    }

    func testIllGetsAnAnswer() {
        let app = app(["AMSWS_COACH": "ill"])
        XCTAssertTrue(find(app, "coach-answer").waitForExistence(timeout: 20), "no answer in the chat")
        XCTAssertTrue(find(app, "coach-you").exists, "the question is not in the chat")
    }
}
