import XCTest

/*
 * Round 30, race-plan lane: the race-day forecast, the age-group card and the
 * course pacing page, with invented sample data (AMSWS_RACE_PAGE + AMSWS_RACEPLAN_FAKE).
 * Found by identifier only.
 */
final class Raceplan30UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /* The pacing page draws its sections in a lazy grid (bike first, then run): only the rows near the screen exist,
       so swipe up until the one wanted is there. */
    private func scrollTo(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let el = any(app, id)
        var n = 0
        while !el.exists && n < 10 { app.swipeUp(); n += 1 }
        return el
    }

    private func launch(open: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_RACE_PAGE"] = "1"
        app.launchEnvironment["AMSWS_RACEPLAN_FAKE"] = "1"
        if let open { app.launchEnvironment["AMSWS_RACEPLAN_OPEN"] = open }
        app.launch()
        return app
    }

    func testEveryPartHasALikelyRangeAndTheAgeGroupItsPage() {
        let app = launch()
        XCTAssertTrue(any(app, "race-leg-swim").waitForExistence(timeout: 15), "no table of times")
        for leg in ["leg-swim", "leg-t1", "leg-bike", "leg-t2", "leg-run", "finish"] {
            XCTAssertTrue(any(app, "race-" + leg).label.contains("\u{2013}"), "no range for \(leg): \(any(app, "race-" + leg).label)")
        }
        XCTAssertTrue(any(app, "race-forecast-note").label.contains("narrows as the race gets closer"))
        XCTAssertTrue(any(app, "race-pacing-open").exists)
        any(app, "race-gap-open").tap()
        XCTAssertTrue(any(app, "race-gap-bike").waitForExistence(timeout: 5), "no bike line")
        XCTAssertTrue(any(app, "race-gap-bike").label.contains("most to gain"), any(app, "race-gap-bike").label)
        XCTAssertTrue(any(app, "race-forecast-trend").exists)
        any(app, "race-agegroup-change").tap()
        XCTAssertTrue(any(app, "race-agegroup-save").waitForExistence(timeout: 5))
    }

    func testTheAgeGroupPageHasCancelAndSave() {
        let app = launch(open: "agegroup")
        XCTAssertTrue(any(app, "race-agegroup-picker").waitForExistence(timeout: 15))
        XCTAssertTrue(any(app, "race-agegroup-cancel").exists)
        XCTAssertTrue(any(app, "race-agegroup-save").exists)
    }

    func testCoursePacingCutsTheBikeAndTheRunIntoSections() {
        let app = launch()
        XCTAssertTrue(any(app, "race-pacing-open").waitForExistence(timeout: 15))
        any(app, "race-pacing-open").tap()
        XCTAssertTrue(any(app, "race-pacing-page").waitForExistence(timeout: 10))
        XCTAssertTrue(any(app, "race-pacing-bike-0").exists, "no first bike section")
        XCTAssertTrue(any(app, "race-pacing-bike-1").label.contains("bpm"), "no pulse on a bike section")
        XCTAssertTrue(scrollTo(app, "race-pacing-run-0").exists, "no first run lap")
    }
}
