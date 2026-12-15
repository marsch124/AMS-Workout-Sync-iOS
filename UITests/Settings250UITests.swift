import XCTest

/*
 * 2.50 (T8, T9): Settings starts with Away, My week shape and Reminders; the five places the plan is kept
 * sit behind "Your plan is safe"; Garmin, Claude, Apple Health, Calendar and Dropbox are reached through
 * Connections only. Found by identifier. Same invented fixture as the other screen tests.
 */
final class Settings250UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_TAB"] = "settings"
        app.launch()
        return app
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testTheFirstThreeRowsThenOneSafeRowAndNoLinkRows() {
        let app = launch()
        let away = any(app, "settings-away-row")
        let shape = any(app, "ws-row")
        let reminders = any(app, "settings-reminders-row")
        XCTAssertTrue(away.waitForExistence(timeout: 15), "no Away row")
        XCTAssertTrue(shape.exists && reminders.exists, "no My week shape or Reminders row")
        XCTAssertLessThan(any(app, "settings-title").frame.minY, away.frame.minY)
        XCTAssertLessThan(away.frame.minY, shape.frame.minY, "Away is not first")
        XCTAssertLessThan(shape.frame.minY, reminders.frame.minY, "My week shape is not second")
        let connections = any(app, "settings-connections")
        XCTAssertTrue(connections.exists)
        XCTAssertLessThan(reminders.frame.minY, connections.frame.minY, "Connections is not after the first three")

        // The link rows of 2.49 are gone from Settings.
        for id in ["settings-garmin", "settings-claude", "settings-icloud", "plan-home", "plan-safety",
                   "plan-copy", "plan-dropbox-copy", "health-what", "calendar-kind"] {
            XCTAssertFalse(any(app, id).exists, "\(id) is still on Settings")
        }

        // One row holds the five places the plan is kept.
        let safe = any(app, "settings-plan-safe")
        XCTAssertTrue(safe.exists, "no Your plan is safe row")
        safe.tap()
        XCTAssertTrue(any(app, "plan-safe-page").waitForExistence(timeout: 10), "the page did not open")
        for id in ["settings-icloud", "plan-home", "plan-safety", "plan-copy", "plan-dropbox-copy"] {
            XCTAssertTrue(any(app, id).exists, "\(id) is missing on the page")
        }
    }

    func testAConnectionsRowOpensGarminsPage() {
        let app = launch()
        let connections = any(app, "settings-connections")
        XCTAssertTrue(connections.waitForExistence(timeout: 15))
        connections.tap()
        let garmin = any(app, "connection-garmin")
        XCTAssertTrue(garmin.waitForExistence(timeout: 10), "no Garmin row on Connections")
        garmin.tap()
        XCTAssertTrue(any(app, "garmin-title").waitForExistence(timeout: 10), "the Garmin page did not open")
    }
}
