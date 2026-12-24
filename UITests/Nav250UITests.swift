import UIKit
import XCTest

/*
 * 2.50 (T2, T3): the iPhone has no Glance tab, the link amsworkoutsync://glance lands on Progress, and the season's
 * hours chart stands above the tiles. 2.53 (C1, D2): five tabs in his order — Today, Sessions, Progress, Body, Coach —
 * with Settings behind the gear on Today, and "What you built" is the first card of Progress, above the chart.
 * Found by identifier only.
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

    func testFiveTabsAndTheGlanceLinkOpensProgress() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "The tab bar is the iPhone's")
        let app = launch()
        // 2.53: five tabs, in this order; Settings is no tab any more but the gear at the top right of Today.
        let tabs = ["today", "plan", "progress", "body", "coach"].map { app.buttons["tab-\($0)"] }
        for tab in tabs { XCTAssertTrue(tab.waitForExistence(timeout: 15), "\(tab.identifier) is missing") }
        for (left, right) in zip(tabs, tabs.dropFirst()) {
            XCTAssertLessThan(left.frame.minX, right.frame.minX, "the tabs are not in the order Today, Sessions, Progress, Body, Coach")
        }
        XCTAssertFalse(app.buttons["tab-glance"].exists, "there is no Glance tab any more")
        XCTAssertFalse(app.buttons["tab-settings"].exists, "Settings is still a tab")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'tab-'")).count, 5)
        XCTAssertTrue(app.buttons["today-settings"].waitForExistence(timeout: 10), "no gear for Settings on Today")

        // The old link still works: it opens Progress.
        XCUIDevice.shared.system.open(URL(string: "amsworkoutsync://glance")!)
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["progress-title"].waitForExistence(timeout: 15), "amsworkoutsync://glance did not open Progress")

        // Progress starts with the hours, week by week: the chart stands above the tiles and the race card.
        let chart = any["glance-chart"], tiles = any["progress-tiles"]
        XCTAssertTrue(chart.waitForExistence(timeout: 10), "no hours chart on Progress")
        XCTAssertTrue(tiles.exists)
        XCTAssertLessThan(chart.frame.minY, tiles.frame.minY, "the hours chart is not above the tiles")
        XCTAssertGreaterThan(chart.frame.minY, any["progress-title"].frame.minY)
        // 2.53 (D2): "What you built" is the first card, above the chart.
        let built = any["built-card"]
        XCTAssertTrue(built.exists, "no What you built card on Progress")
        XCTAssertLessThan(built.frame.minY, chart.frame.minY, "What you built is not the first card")
        XCTAssertGreaterThan(built.frame.minY, any["progress-title"].frame.minY)
    }
}
