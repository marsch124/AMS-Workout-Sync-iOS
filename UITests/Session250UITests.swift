import XCTest

/*
 * 2.50 lane "sessions": a session's page shows Done, Log details, Missed and ONE More
 * (T7); the Sessions list offers Upcoming, Done and a small More, with no whole-plan bar
 * (T11). The invented fortnight on Wednesday 16 September 2026. Found by identifier only.
 */
final class Session250UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        for (k, v) in extra { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    func testAnOpenSessionHasThreeButtonsAndMore() {
        let app = launch(["AMSWS_PLANNED": "run"])
        XCTAssertTrue(app.buttons["session-done-as-planned"].waitForExistence(timeout: 20), "no Done")
        XCTAssertTrue(app.buttons["session-log-details"].exists, "no Log details")
        XCTAssertTrue(app.buttons["session-missed"].exists, "no Missed")
        // Folded away: none of these stands on the page by itself any more.
        XCTAssertFalse(app.buttons["Move to another day"].exists, "Move still stands on the page")
        // 2.53: "Change" (Move · Swap · Shorten · Rest day) stands on the page for a session of today or later only.
        let more = app.buttons["session-more"]
        XCTAssertTrue(more.exists, "no More")
        more.tap()
        for id in ["Edit the session\u{2026}", "Repeat\u{2026}", "Save as favourite", "Send it to somebody\u{2026}", "Not well"] {
            // By its words (an entry with an icon is named differently by older systems, see Coach242UITests).
            let words = id.replacingOccurrences(of: "\u{2026}", with: "")
            let entry = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@ OR identifier CONTAINS[c] %@", words, words)).firstMatch
            XCTAssertTrue(entry.waitForExistence(timeout: 5), "More holds no \(id)")
        }
        XCTAssertFalse(app.buttons["Move to another day"].exists, "Move is still in More; it belongs to Change now")
        XCTAssertFalse(app.buttons["session-not-done"].exists, "an open session offers Not done after all")
    }

    /* 2.53 (his pick): four filters in a row; Print, Table and + Session are in the More menu at the top right. */
    func testTheSessionsListHasFourFiltersAndAMoreMenu() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-plan"].waitForExistence(timeout: 15))
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(app.buttons["sessions-filter-upcoming"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["sessions-filter-done"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["sessions-bar"].exists, "the whole-plan bar is still on the list")
        let missed = app.buttons["sessions-filter-missed"]
        XCTAssertTrue(missed.exists)
        XCTAssertTrue(app.buttons["sessions-filter-all"].exists)
        missed.tap()
        XCTAssertTrue(missed.isSelected, "Missed does not say it is on")
        app.buttons["sessions-filter-upcoming"].tap()
        XCTAssertTrue(app.buttons["sessions-filter-upcoming"].isSelected)
        XCTAssertTrue(app.buttons["sessions-menu"].exists, "no More menu")
    }
}
