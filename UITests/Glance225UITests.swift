import XCTest

/*
 * 2.25: At a glance — its tiles, the hours chart and the cards. 2.50 (T3): they are part of the one Progress page;
 * there is no Glance tab. The tiles race, done and season went (the race card of Progress says them). Found by identifier only.
 */
final class Glance225UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testProgressShowsTheSeasonsTilesChartAndCards() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan-done", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launch()
        let tab = app.buttons["tab-progress"]
        XCTAssertTrue(tab.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["tab-glance"].exists, "the Glance tab is gone")
        tab.tap()
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["progress-title"].waitForExistence(timeout: 10))
        XCTAssertTrue(any["glance-chart"].waitForExistence(timeout: 10))
        let page = app.scrollViews.firstMatch
        // The race card (glance-race) shows only when the plan's race has legs or simulations; the fixture names no race.
        for id in ["glance-tile-key", "glance-tile-phase", "glance-tile-extras", "glance-phases", "glance-zones", "glance-rules", "glance-sports", "glance-built"] {
            var tries = 0
            while !any[id].exists && tries < 14 { page.swipeUp(); tries += 1 }
            XCTAssertTrue(any[id].exists, id)
        }
        for id in ["glance-tile-race", "glance-tile-done", "glance-tile-season", "glance-title", "glance-page"] {
            XCTAssertFalse(any[id].exists, id + " moved into Progress's own cards")
        }
    }
}
