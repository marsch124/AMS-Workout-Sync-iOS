import UIKit
import XCTest

/*
 * 2.50 (T2, T3): the iPhone has six tabs (no Glance), the link amsworkoutsync://glance lands on Progress, and
 * Progress starts with the season's hours chart. Found by identifier only. Written and compiled; not run here.
 */
final class Nav250UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan-done", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launch()
        return app
    }

    func testSixTabsAndTheGlanceLinkOpensProgress() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "The tab bar is the iPhone's")
        let app = launch()
        for tab in ["today", "plan", "body", "coach", "progress", "settings"] {
            XCTAssertTrue(app.buttons["tab-\(tab)"].waitForExistence(timeout: 15), "tab-\(tab) is missing")
        }
        XCTAssertFalse(app.buttons["tab-glance"].exists, "there is no Glance tab any more")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tab-'")).count, 6)

        // The old link still works: it opens Progress.
        XCUIDevice.shared.system.open(URL(string: "amsworkoutsync://glance")!)
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["progress-title"].waitForExistence(timeout: 15), "amsworkoutsync://glance did not open Progress")

        // Progress starts with the hours, week by week: the chart stands above the tiles and the race card.
        let chart = any["glance-chart"], tiles = any["progress-tiles"]
        XCTAssertTrue(chart.waitForExistence(timeout: 10), "no hours chart on Progress")
        XCTAssertTrue(tiles.exists)
        XCTAssertLessThan(chart.frame.minY, tiles.frame.minY, "the hours chart is not first")
        XCTAssertGreaterThan(chart.frame.minY, any["progress-title"].frame.minY)
    }
}
