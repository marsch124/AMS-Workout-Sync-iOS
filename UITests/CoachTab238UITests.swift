import XCTest

/* 2.38: the Coach tab with the fake key — a starter question brings an answer; no network. */
final class CoachTab238UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testAStarterQuestionBringsAnAnswer() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_CLAUDE"] = "1"
        app.launchEnvironment["AMSWS_TAB"] = "coach"
        app.launch()
        let starter = app.descendants(matching: .any).matching(identifier: "coach-starter-1").firstMatch
        XCTAssertTrue(starter.waitForExistence(timeout: 20), "the Coach tab did not open empty")
        starter.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "coach-answer").firstMatch.waitForExistence(timeout: 15),
                      "no answer came")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "coach-new").firstMatch.exists)
    }
}
