import XCTest

/* 2.30: shoes in use past their limit bring a note on Today; Remind me puts it away. */
final class GearLimit230UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testThePastTheLimitNoteShowsAndGoesAway() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TAB"] = "today"
        app.launchEnvironment["AMSWS_GEAR_LIMIT"] = "1"
        app.launch()
        let card = app.descendants(matching: .any).matching(identifier: "gear-limit-card-0").firstMatch
        var n = 0
        while !(card.exists && card.isHittable) && n < 8 { app.swipeUp(); n += 1 }
        XCTAssertTrue(card.waitForExistence(timeout: 10), "no note for the shoes past their limit")
        let later = app.buttons["gear-limit-later-0"]
        XCTAssertTrue(later.label.contains("800"), "the button said \(later.label)")
        later.tap()
        XCTAssertFalse(card.waitForExistence(timeout: 2), "the note stayed after Remind me")
    }
}
