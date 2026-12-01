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
        let button = any["sessions-table"]
        XCTAssertTrue(button.waitForExistence(timeout: 15))
        button.tap()
        XCTAssertTrue(any["done-table-row-0"].waitForExistence(timeout: 10))
        app.buttons["done-table-close"].tap()
        XCTAssertTrue(button.waitForExistence(timeout: 5))
    }
}
