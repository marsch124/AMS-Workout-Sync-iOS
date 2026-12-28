import XCTest

/*
 * Round 28, Claude: "Your week with Claude" and "Ask about your plan". No network,
 * no key: AMSWS_FAKE_CLAUDE with the picture switches. Found by identifier only.
 * Written and compiled; not run by the helper that wrote it.
 */
final class ClaudeReviewUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String: String]) -> XCUIApplication {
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

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /* 2.76: before it, what is sent is one tap away; Ask Claude brings the insight; a tap on an answer brings the reply; Coach goes on from there. */
    func testAskAnswerAndGoOnInCoach() {
        let app = launch(["AMSWS_CLAUDE_REVIEW": "write"])
        let ask = any(app, "claude-review-write")
        XCTAssertTrue(ask.waitForExistence(timeout: 15), "the button did not show")
        any(app, "claude-review-what").tap()
        XCTAssertTrue(any(app, "claude-review-sent").waitForExistence(timeout: 5))
        XCTAssertTrue(any(app, "claude-review-sent").label.contains("no names, no notes"))
        ask.tap()
        XCTAssertTrue(any(app, "claude-review-chip-2").waitForExistence(timeout: 15), "no answer after the tap")
        for id in ["claude-review-chart", "claude-review-matters", "claude-review-next", "claude-review-question"] { XCTAssertTrue(any(app, id).exists, id) }
        XCTAssertFalse(ask.exists)
        any(app, "claude-review-chip-2").tap()
        XCTAssertTrue(any(app, "claude-review-reply").waitForExistence(timeout: 10), "no reply on the card")
        any(app, "claude-review-open-coach").tap()
        XCTAssertTrue(any(app, "coach-focus-label").waitForExistence(timeout: 10), "the Coach does not know what it is about")
    }

    /* 2.76: his own words; pain is answered by the app and nothing is sent. */
    func testHisOwnWordsAboutPainStayHere() {
        let app = launch(["AMSWS_CLAUDE_REVIEW": "1"])
        let own = any(app, "claude-review-own")
        XCTAssertTrue(own.waitForExistence(timeout: 15))
        own.tap()
        let field = any(app, "claude-review-field")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap(); field.typeText("My knee hurts")
        any(app, "claude-review-send").tap()
        XCTAssertTrue(any(app, "claude-review-reply").waitForExistence(timeout: 10))
        XCTAssertTrue(any(app, "claude-review-reply").label.contains("doctor"))
    }

    /* 2.76: too little to compare: one line, no button, nothing to pay. */
    func testTooLittleHasNoButton() {
        let app = launch(["AMSWS_CLAUDE_REVIEW": "little"])
        XCTAssertTrue(any(app, "claude-review-little").waitForExistence(timeout: 15))
        XCTAssertFalse(any(app, "claude-review-write").exists)
    }

    /* 2.77: Claude's advice stands on the page of the session it is about. */
    func testTheAdviceIsOnTheSessionsPage() {
        let app = launch(["AMSWS_CLAUDE_ADVICE": "1", "AMSWS_HOME": "app"])
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'today-session-' OR identifier BEGINSWITH 'workout-card'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "no session on Today")
        card.tap()
        XCTAssertTrue(any(app, "session-claude-advice").waitForExistence(timeout: 10), "no advice on the page")
    }

    /* The page with one invented question and answer, and Clear takes them away. */
    func testTheAskPageShowsAnAnswerAndClears() {
        let app = launch(["AMSWS_CLAUDE_ASK": "1"])
        XCTAssertTrue(any(app, "claude-ask-field").waitForExistence(timeout: 15), "the page did not open")
        XCTAssertTrue(any(app, "claude-ask-answer").exists)
        XCTAssertTrue(any(app, "claude-ask-send").exists)
        any(app, "claude-ask-clear").tap()
        XCTAssertFalse(any(app, "claude-ask-answer").waitForExistence(timeout: 3), "the answer stayed after Clear")
    }

    /* A typed question gets an answer; one about pain is answered by the app itself. */
    func testAskingAndTheDoctorLine() {
        let app = launch(["AMSWS_CLAUDE_ASK": "empty"])
        let field = any(app, "claude-ask-field")
        XCTAssertTrue(field.waitForExistence(timeout: 15))
        field.tap()
        field.typeText("Why is Thursday's ride short?")
        any(app, "claude-ask-send").tap()
        XCTAssertTrue(any(app, "claude-ask-answer").waitForExistence(timeout: 10))
        field.tap()
        field.typeText("My knee hurts today")
        any(app, "claude-ask-send").tap()
        XCTAssertTrue(any(app, "claude-ask-answer").label.contains("doctor"), "the pain question was not met with the doctor line")
    }
}
