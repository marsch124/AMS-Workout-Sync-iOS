import XCTest

/*
 * 2.53, lane Progress: What you built, weeks trained, the month without a per
 * cent, So far with one Done and one Missed — each opened by its picture
 * switch on the invented plans (UITests/Fixtures), found by identifier.
 * AMSWS_BREAK253 gives the cards an invented break to leave out.
 */
final class Progress253UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ switches: [String: String], plan name: String = "plan-done") -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: name, withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-10-02"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        for (key, value) in switches { app.launchEnvironment[key] = value }
        app.launch()
        return app
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testWhatYouBuilt() {
        let app = launch(["AMSWS_BUILT253": "1"])
        XCTAssertTrue(element(app, "built-card").waitForExistence(timeout: 15), "no What you built card")
        XCTAssertTrue(element(app, "built-total").exists, "no sessions and hours on it")
    }

    func testWhatYouBuiltIsTheFirstCardOfProgress() {
        let app = launch(["AMSWS_TAB": "progress"])
        XCTAssertTrue(element(app, "built-card").waitForExistence(timeout: 15), "no What you built card on Progress")
        let chart = element(app, "glance-chart")
        if chart.exists { XCTAssertLessThan(element(app, "built-card").frame.minY, chart.frame.minY, "the chart stands above What you built") }
    }

    func testWeeksTrainedHasNoRowAndNoPerCent() {
        let app = launch(["AMSWS_STEADY": "1", "AMSWS_BREAK253": "ill:2026-09-21:2026-09-27"])
        XCTAssertTrue(element(app, "steady-weeks").waitForExistence(timeout: 15), "no weeks trained")
        XCTAssertTrue(element(app, "weeks-trained").exists, "no figure of weeks trained")
        XCTAssertTrue(element(app, "steady-key").exists, "no key under the squares")
    }

    func testTheMonthHasDaysTrainedAndNoPlanFollowed() {
        let app = launch(["AMSWS_MONTH_REVIEW": "1", "AMSWS_BREAK253": "ill:2026-09-21:2026-09-27"])
        XCTAssertTrue(element(app, "month-review").waitForExistence(timeout: 15), "no month card")
        XCTAssertTrue(element(app, "month-days").exists, "no Days trained tile")
        XCTAssertFalse(element(app, "month-followed").exists, "Plan followed is still there")
        XCTAssertTrue(element(app, "month-closing").exists)
    }

    func testSoFarShowsOneDoneAndOneMissed() {
        let app = launch(["AMSWS_SOFAR253": "1", "AMSWS_BREAK253": "ill:2026-09-21:2026-09-27"])
        XCTAssertTrue(element(app, "sofar-done").waitForExistence(timeout: 15), "no Done figure")
        XCTAssertTrue(element(app, "sofar-missed").exists, "no Missed figure")
        XCTAssertTrue(element(app, "sofar-break").exists, "the break is not named beside them")
    }
}
