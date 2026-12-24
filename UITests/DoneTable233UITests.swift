import XCTest

/* 2.33: Sessions › Table opens Done sessions with its rows; Done closes it. Found by identifier only. */
final class DoneTable233UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testTableButtonOpensDoneSessions() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan-done", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_TAB"] = "plan"
        app.launchEnvironment["AMSWS_FAKE_DONE"] = "1"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launch()
        let any = app.descendants(matching: .any)
        // 2.53: Table is in the More menu at the top right of Sessions.
        let menu = any["sessions-menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        menu.tap()
        let button = any["sessions-table"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
        XCTAssertTrue(any["done-table-row-0"].waitForExistence(timeout: 10))
        // 2.34: a heading sorts, the totals row and the Excel button are there.
        any["done-table-head-sport"].tap()
        XCTAssertTrue((any["done-table-summary"].label as String).contains("Sport, A to Z"))
        XCTAssertTrue(any["done-table-totals"].exists)
        XCTAssertTrue(any["done-table-excel"].exists)
        app.buttons["done-table-close"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
    }
}
