import XCTest

/*
 * Today's weather and daylight line, the week so far, and the way back after
 * illness, with invented data (AMSWS_FAKE_WEATHER: no network,
 * no permission). Found by identifier only.
 */
final class TodayRound28UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testTodayShowsWeatherDaylightAndWeekSoFar() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_WEATHER"] = "1"
        app.launch()

        // 2.50: the week so far is the unfolded part of the one week card.
        let sports = app.buttons["week-sports-toggle"]
        for _ in 0..<6 where !(sports.exists && sports.isHittable) { app.swipeUp() }
        XCTAssertTrue(sports.waitForExistence(timeout: 15), "the week card has no Show sports")
        // The fold is remembered on the device: tap only while it is folded.
        if sports.label.contains("Show") { sports.tap() }
        XCTAssertTrue(any(app, "week-so-far").waitForExistence(timeout: 5), "no week so far lines")
        XCTAssertTrue(any(app, "today-weather").waitForExistence(timeout: 5), "no weather card")
        XCTAssertTrue(any(app, "today-daylight").exists, "no daylight column")
        XCTAssertEqual(any(app, "today-rain").label, "Rain likely, hour 15 to 16")
        XCTAssertLessThan(any(app, "today-weather").frame.maxX, any(app, "today-wind").frame.minX, "Air and Wind are not side by side")
        XCTAssertLessThan(any(app, "today-weather-card").frame.height, 60, "2.62: the weather is one line")
        XCTAssertFalse(any(app, "return-ladder").exists, "2.56: the way back's staircase is gone")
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
