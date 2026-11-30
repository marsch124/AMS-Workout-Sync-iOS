import XCTest

/* 2.25: At a glance — the Glance tab opens the page with its tiles, the hours chart and the cards. Found by identifier only. */
final class Glance225UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testGlanceTabShowsTilesChartAndCards() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan-done", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launch()
        let tab = app.buttons["tab-glance"]
        XCTAssertTrue(tab.waitForExistence(timeout: 15))
        tab.tap()
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["glance-title"].waitForExistence(timeout: 10))
        for id in ["race", "done", "key", "phase", "season", "extras"] {
            XCTAssertTrue(any["glance-tile-" + id].exists, "tile \(id)")
        }
        XCTAssertTrue(any["glance-chart"].exists)
        XCTAssertTrue(any["glance-phases"].exists)
        let page = any["glance-page"]
        for id in ["glance-race", "glance-zones", "glance-rules", "glance-sports", "glance-built"] {
            var tries = 0
            while !any[id].isHittable && tries < 8 { page.swipeUp(); tries += 1 }
            XCTAssertTrue(any[id].exists, id)
        }
    }
}
