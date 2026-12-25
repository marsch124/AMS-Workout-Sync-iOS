import XCTest

/* 2.42: Ask the Coach from a session, the Sunday check-in with its dot, the switch, Open in Coach. Fake key, no network. */
final class Coach242UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func app(_ extra: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_CLAUDE"] = "1"
        for (k, v) in extra { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    private func find(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testASessionPageOffersAskTheCoach() {
        let app = app(["AMSWS_PLANNED": "run"])
        // 2.50: Ask the Coach is an entry of the page's More.
        let more = find(app, "session-more")
        XCTAssertTrue(more.waitForExistence(timeout: 20), "no More on the session page")
        more.tap()
        // By its words, wherever they are read from: an entry with an icon is named differently by older systems
        // (GitHub's runner, 25 Dec 2026: the plain entries were found, the two with an icon were not).
        let ask = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@ OR identifier CONTAINS[c] %@", "Ask the Coach", "Ask the Coach")).firstMatch
        XCTAssertTrue(ask.waitForExistence(timeout: 5), "no Ask the Coach in More")
    }

    func testSessionChipsAskAboutThatSession() {
        let app = app(["AMSWS_TAB": "coach", "AMSWS_COACH_FOCUS": "open"])
        XCTAssertTrue(find(app, "coach-focus").waitForExistence(timeout: 20), "no session strip")
        XCTAssertTrue(find(app, "coach-chip-3").exists, "an open session has three ready questions")
        find(app, "coach-chip-1").tap()
        XCTAssertTrue(find(app, "coach-you-about").waitForExistence(timeout: 10), "the question does not say which session")
        XCTAssertTrue(find(app, "coach-answer").waitForExistence(timeout: 15), "no answer came")
        XCTAssertFalse(find(app, "coach-focus").exists, "the strip stays after asking")
    }

    func testTheCheckinDotGoesOnceTheCoachIsOpen() {
        let app = app(["AMSWS_COACH": "checkin"])
        let tab = find(app, "tab-coach")
        XCTAssertTrue(tab.waitForExistence(timeout: 20))
        XCTAssertEqual(tab.value as? String, "New Sunday check-in", "no dot on the Coach tab")
        tab.tap()
        XCTAssertTrue(find(app, "coach-checkin-head").waitForExistence(timeout: 10), "no Sunday check-in in the chat")
        let gone = NSPredicate(format: "value == ''")
        expectation(for: gone, evaluatedWith: tab)
        waitForExpectations(timeout: 5)
    }

    func testSettingsHasTheCheckinSwitch() {
        let app = app(["AMSWS_CLAUDE_PAGE": "1"])
        XCTAssertTrue(find(app, "claude-checkin").waitForExistence(timeout: 20), "no Sunday check-in switch")
    }

    func testTodaysWeekCardOpensTheCoach() {
        let app = app(["AMSWS_CLAUDE_REVIEW": "1"])
        let open = find(app, "claude-review-open-coach")
        XCTAssertTrue(open.waitForExistence(timeout: 20), "no Open in Coach on the week card")
        open.tap()
        XCTAssertTrue(find(app, "coach-field").waitForExistence(timeout: 10), "the Coach did not open")
    }
}
