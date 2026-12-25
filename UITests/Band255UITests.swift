import XCTest

/*
 * 2.55: the week card's bar key opens behind an (i). (2.56: the pink band is gone with the way back.)
 * Invented data; found by identifier only.
 */
final class Band255UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testWeekKey() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment = ["AMSWS_FILE": plan.path, "AMSWS_HOME": "app", "AMSWS_TODAY": "2026-09-16",
                                 "AMSWS_RESET": "1"]
        app.launch()
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["ill-status-band"].exists, "the way-back band is back")
        let key = app.buttons["week-key"]
        for _ in 0..<6 where !(key.exists && key.isHittable) { app.swipeUp() }
        XCTAssertEqual(key.label, "Bar key")
        XCTAssertGreaterThanOrEqual(key.frame.height, 31, "the (i) is too small to tap")
        key.tap()
        XCTAssertTrue(app.staticTexts["Rest / not a plan sport"].waitForExistence(timeout: 5), "the bar key did not open")
        XCTAssertEqual(app.buttons["week-key"].label, "Hide bar key")
        keep(app, "week-key")
    }

    private func keep(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }
}
