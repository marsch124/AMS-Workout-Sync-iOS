import XCTest

/*
 * Today's weather and daylight line, the week so far, and the way back after
 * illness, with invented data (AMSWS_FAKE_WEATHER, AMSWS_LADDER: no network,
 * no permission). Found by identifier only.
 */
final class TodayRound28UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testTodayShowsWeatherDaylightWeekSoFarAndTheWayBack() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_WEATHER"] = "1"
        app.launchEnvironment["AMSWS_LADDER"] = "1"
        // The staircase stands under the illness status once Show steps is open.
        app.launchEnvironment["AMSWS_LADDER_OPEN"] = "1"
        app.launch()

        // 2.50: the week so far is the unfolded part of the one week card.
        let sports = app.buttons["week-sports-toggle"]
        for _ in 0..<6 where !(sports.exists && sports.isHittable) { app.swipeUp() }
        XCTAssertTrue(sports.waitForExistence(timeout: 15), "the week card has no Show sports")
        // The fold is remembered on the device: tap only while it is folded.
        if sports.label.contains("Show") { sports.tap() }
        XCTAssertTrue(any(app, "week-so-far").waitForExistence(timeout: 5), "no week so far lines")
        XCTAssertTrue(any(app, "today-weather").waitForExistence(timeout: 5), "no weather line")
        XCTAssertTrue(any(app, "today-daylight").exists, "no daylight line")
        XCTAssertTrue(any(app, "return-ladder").exists, "no staircase")
        XCTAssertTrue(any(app, "return-step-2").exists, "no second stair")
    }

    func testTheWeatherSwitchIsInSettings() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_TAB"] = "settings"
        app.launch()
        let toggle = any(app, "settings-weather-switch")
        for _ in 0..<8 where !toggle.exists { app.swipeUp() }
        XCTAssertTrue(toggle.exists, "no weather switch in Settings")
    }
}
