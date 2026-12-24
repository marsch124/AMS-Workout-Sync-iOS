import UIKit
import XCTest

/*
 * 2.50 (T15), iPad and Mac: Plan and Sessions are one page. One side row (named "Sessions" since 2.53, its identifier is still side-plan); its switch List · Week · Month ·
 * Year; List shows the list of sessions with its filter. Found by identifier only. Written and compiled; not run here.
 */
final class PlanSwitch250UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ env: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        for (key, value) in env { app.launchEnvironment[key] = value }
        app.launch()
        return app
    }

    func testThePlanPageSwitchesBetweenListWeekMonthAndYear() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "The side list is on iPad and Mac only")
        let app = launch(["AMSWS_SIDE": "plan", "AMSWS_PLANVIEW": "list"])
        let any = app.descendants(matching: .any)
        XCTAssertTrue(app.buttons["side-plan"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["side-sessions"].exists, "Sessions is the List view of Plan now")
        XCTAssertTrue(any["plan-view-switch"].waitForExistence(timeout: 10))
        for view in ["list", "week", "month", "year"] {
            XCTAssertTrue(app.buttons["plan-view-\(view)"].exists, "plan-view-\(view) is missing")
        }
        // List: the list of sessions, with its title and its search box.
        XCTAssertTrue(any["plan-list"].exists)
        XCTAssertTrue(any["sessions-title"].waitForExistence(timeout: 10), "List does not show the sessions")
        XCTAssertTrue(any["session-search"].exists)
        XCTAssertTrue(any["season-view"].exists, "the season stays on top")

        app.buttons["plan-view-week"].tap()
        XCTAssertTrue(any["week-board"].waitForExistence(timeout: 10), "Week did not show the week")
        XCTAssertFalse(any["sessions-title"].exists)
        app.buttons["plan-view-month"].tap()
        XCTAssertTrue(any["month-grid"].waitForExistence(timeout: 10), "Month did not show the month")
        app.buttons["plan-view-year"].tap()
        XCTAssertTrue(any["year-view"].waitForExistence(timeout: 10), "Year did not show the year")
        app.buttons["plan-view-list"].tap()
        XCTAssertTrue(any["sessions-title"].waitForExistence(timeout: 10), "back on List the sessions are missing")
    }

    /* The old picture switch for the Sessions row opens Plan on List. */
    func testTheOldSessionsSwitchOpensThePlanOnList() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "The side list is on iPad and Mac only")
        let app = launch(["AMSWS_SIDE": "sessions"])
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["plan-view-switch"].waitForExistence(timeout: 15))
        XCTAssertTrue(any["sessions-title"].waitForExistence(timeout: 10))
    }
}
