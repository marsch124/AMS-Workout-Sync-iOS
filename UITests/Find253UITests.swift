import XCTest

/*
 * 2.53 lane "find": five tabs with the Settings gear on Today; Sessions as List · Week · Month · Year on the
 * iPhone with four filters in a row and a More menu; the one Change sheet (Move · Swap · Shorten · Rest day),
 * never for a session whose day has passed; the Key sheet; the old version line in Settings.
 * Everything is found by its identifier. Same invented fixture as the other screen tests; today is 16 Sept 2026.
 */
final class Find253UITests: XCTestCase {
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

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func changeButtons(_ app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'change-open-'"))
    }

    /* C1: five tabs in his order, no Settings tab; the gear on Today opens Settings and Done closes it. */
    func testFiveTabsAndTheGearOpensSettings() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 20))
        let tabs = ["tab-today", "tab-plan", "tab-progress", "tab-body", "tab-coach"].map { app.buttons[$0] }
        for tab in tabs { XCTAssertTrue(tab.exists, "a tab is missing") }
        for (left, right) in zip(tabs, tabs.dropFirst()) {
            XCTAssertLessThan(left.frame.minX, right.frame.minX, "the tabs are not in the order Today, Sessions, Progress, Body, Coach")
        }
        XCTAssertFalse(app.buttons["tab-settings"].exists, "Settings is still a tab")

        let gear = app.buttons["today-settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "no gear on Today")
        gear.tap()
        XCTAssertTrue(any(app, "settings-title").waitForExistence(timeout: 5), "the gear did not open Settings")
        XCTAssertTrue(app.buttons["tab-plan"].exists, "the bar left while Settings is open")
        app.buttons["settings-done"].tap()
        XCTAssertTrue(gear.waitForExistence(timeout: 5), "Done did not come back to Today")
    }

    /* C1: the old way in (the picture switch for the Settings tab, and so the link) still lands in Settings. */
    func testTheOldSettingsSwitchStillLandsInSettings() {
        let app = launch(["AMSWS_TAB": "settings"])
        XCTAssertTrue(any(app, "settings-title").waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["settings-done"].exists)
    }

    /* C2 + C3: the switch List · Week · Month · Year, each with its page; four filters and the More menu on List. */
    func testSessionsHasFourViewsFourFiltersAndMore() {
        let app = launch(["AMSWS_TAB": "plan"])
        XCTAssertTrue(any(app, "plan-view-switch").waitForExistence(timeout: 20), "no List, Week, Month, Year switch")
        for name in ["upcoming", "done", "missed", "all"] {
            XCTAssertTrue(app.buttons["sessions-filter-\(name)"].exists, "no \(name) filter")
        }
        XCTAssertTrue(app.buttons["sessions-menu"].exists, "no More menu")
        XCTAssertTrue(app.buttons["key-open-sessionsList"].exists, "no Key on the list")

        app.buttons["plan-view-week"].tap()
        XCTAssertTrue(any(app, "phone-week").waitForExistence(timeout: 5), "no Week page")
        XCTAssertTrue(any(app, "week-day-2026-09-16").exists, "the week does not start today")
        XCTAssertTrue(any(app, "week-day-2026-09-22").exists, "the week does not hold seven days")
        app.buttons["week-next"].tap()
        XCTAssertTrue(any(app, "week-day-2026-09-23").waitForExistence(timeout: 5))
        app.buttons["week-this"].tap()
        XCTAssertTrue(any(app, "week-day-2026-09-16").waitForExistence(timeout: 5))

        app.buttons["plan-view-month"].tap()
        XCTAssertTrue(any(app, "phone-month").waitForExistence(timeout: 5), "no Month page")
        app.buttons["month-day-2026-09-18"].tap()
        XCTAssertTrue(app.staticTexts["phone-month-picked"].label.contains("18"), "the picked day is not shown under the month")

        app.buttons["plan-view-year"].tap()
        XCTAssertTrue(any(app, "year-view").waitForExistence(timeout: 5), "no Year page")
        XCTAssertTrue(app.buttons["year-month-2026-09"].exists)
        app.buttons["year-month-2026-09"].tap()
        XCTAssertTrue(any(app, "phone-month").waitForExistence(timeout: 5), "a month of the year did not open")

        app.buttons["plan-view-list"].tap()
        XCTAssertTrue(app.buttons["sessions-filter-upcoming"].waitForExistence(timeout: 5))
    }

    /* The end of Settings lies above the bottom bar and can be tapped (it lay under the bar before). */
    func testTheEndOfSettingsCanBeTapped() {
        let app = launch(["AMSWS_TAB": "settings"])
        XCTAssertTrue(app.buttons["settings-done"].waitForExistence(timeout: 20))
        for _ in 0..<6 { app.swipeUp(velocity: .fast) }
        let new = app.buttons["settings-whats-new"]
        XCTAssertTrue(new.waitForExistence(timeout: 5) && new.isHittable, "What's new, the last row of Settings, cannot be tapped")
        XCTAssertLessThanOrEqual(new.frame.maxY, app.buttons["tab-today"].exists ? app.buttons["tab-today"].frame.minY : new.frame.maxY,
                                 "the last row of Settings runs under the bottom bar")
    }

    /* C4: one Change button on a session of today or later opens Move · Swap · Shorten · Rest day; Cancel closes it. */
    func testChangeOpensTheFourChoices() {
        let app = launch(["AMSWS_TAB": "plan"])
        XCTAssertTrue(app.buttons["sessions-filter-upcoming"].waitForExistence(timeout: 20))
        let change = changeButtons(app).firstMatch
        XCTAssertTrue(change.waitForExistence(timeout: 10), "an upcoming session has no Change")
        change.tap()
        for kind in ["move", "swap", "shorten", "rest"] {
            XCTAssertTrue(app.buttons["change-pick-\(kind)"].waitForExistence(timeout: 5), "Change has no \(kind)")
        }
        // The main button is never grey: pressed before a day is picked it changes nothing and says what is missing.
        let go = app.buttons["change-move-go"]
        XCTAssertTrue(go.exists && go.isEnabled, "the main button is missing or disabled")
        go.tap()
        XCTAssertTrue(app.staticTexts["change-missing"].waitForExistence(timeout: 5), "an early press says nothing")
        XCTAssertTrue(app.buttons["change-pick-rest"].exists, "an early press closed the sheet")
        app.buttons["change-pick-rest"].tap()
        XCTAssertTrue(app.buttons["change-rest-go"].waitForExistence(timeout: 5))
        app.buttons["change-cancel"].tap()
        XCTAssertFalse(app.buttons["change-pick-move"].waitForExistence(timeout: 2), "Cancel left the sheet open")
    }

    /* C4, the fault: a session whose day has passed is under Missed and has no Change at all. */
    func testAPastSessionHasNoChange() {
        let app = launch(["AMSWS_TAB": "plan"])
        let missed = app.buttons["sessions-filter-missed"]
        XCTAssertTrue(missed.waitForExistence(timeout: 20))
        missed.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sessions-session-'")).firstMatch
            .waitForExistence(timeout: 10), "the fixture holds no past session without a mark")
        XCTAssertEqual(changeButtons(app).count, 0, "a missed session can still be changed")
    }

    /* C5: the Key button on Today opens the marks of that page, and Done closes it. */
    func testTheKeyOnTodayOpensItsMarks() {
        let app = launch()
        let key = app.buttons["key-open-today"]
        XCTAssertTrue(key.waitForExistence(timeout: 20), "no Key on Today")
        key.tap()
        XCTAssertTrue(any(app, "key-row-done").waitForExistence(timeout: 5), "the Key does not say what Done looks like")
        XCTAssertTrue(any(app, "key-row-missed").exists)
        app.buttons["key-done"].tap()
        XCTAssertTrue(key.waitForExistence(timeout: 5))
    }

    /* C7: a device that runs an older version is named in Settings. */
    func testSettingsNamesADeviceOnAnOlderVersion() {
        let app = launch(["AMSWS_TAB": "settings", "AMSWS_OLD_DEVICE": "iPad:2.34"])
        let line = any(app, "settings-old-version")
        XCTAssertTrue(line.waitForExistence(timeout: 20), "no old version line")
        XCTAssertTrue(line.label.contains("Your iPad ran 2.34 when last seen, "), line.label)
    }
}
