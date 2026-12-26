import XCTest

/*
 * Notes from the neighbour apps, with invented notes (AMSWS_FAKE_NOTES=1: a feel of
 * today from Magic Morning, a strength note for the day, four stretch mornings;
 * both apps pretend to be installed). The invented fortnight's strength session is
 * Sunday 13 September 2026.
 */
final class NeighbourUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-13"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_NOTES"] = "1"
        app.launch()
        return app
    }

    /* 2.62: the card's own pill names the app the mark came from; no line under the card. */
    private func waitForMark(_ app: XCUIApplication) {
        let card = app.buttons["today-session-2026-09-13-strength"]
        XCTAssertTrue(card.waitForExistence(timeout: 15), "no strength card today")
        wait(for: [expectation(for: NSPredicate(format: "label CONTAINS 'Workout Companion'"), evaluatedWith: card)], timeout: 20)
    }

    /* 2.54: Today says nothing about the morning answer, also when another app gave it (it still reaches the Coach and Your week). */
    func testTodaySaysNothingAboutTheMorningAnswer() {
        let app = launch()
        waitForMark(app)
        XCTAssertFalse(app.descendants(matching: .any)["feel-from-neighbour"].exists, "Today still shows another app's answer")
        XCTAssertFalse(app.staticTexts["feel-question"].exists, "Today asks how he feels")
    }

    /* 2.16: a finished Workout Companion workout ticks today's strength session by itself — no Log it. */
    func testStrengthDoneInWorkoutCompanionTicksItself() {
        let app = launch()
        waitForMark(app)
        XCTAssertFalse(app.staticTexts["neighbour-done"].exists, "2.62: Today says it twice")
        XCTAssertFalse(app.buttons["neighbour-log"].exists, "Log it is offered although the session ticked itself")

        let strength = app.buttons["today-session-2026-09-13-strength"]
        XCTAssertTrue(strength.waitForExistence(timeout: 5))
        strength.tap()
        XCTAssertTrue(app.staticTexts["session-title"].waitForExistence(timeout: 5))
        let after = app.staticTexts["neighbour-done"].firstMatch
        XCTAssertTrue(after.waitForExistence(timeout: 5))
        XCTAssertEqual(after.label, "Marked from Workout Companion")
        // 2.50: an entry of the page's More.
        app.buttons["session-more"].tap()
        XCTAssertTrue(app.buttons["Open Workout Companion"].waitForExistence(timeout: 5), "no Open Workout Companion although the app is there")
        XCTAssertEqual(app.buttons["Open Workout Companion"].label, "Open Workout Companion")
    }
}
