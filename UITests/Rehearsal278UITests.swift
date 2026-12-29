import XCTest

/* 2.78: the dress rehearsal, with invented days. Found by identifier only. */
final class Rehearsal278UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["AMSWS_FILE"] = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_WEATHER"] = "1"
        for (k, v) in extra { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func reach(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let e = any(app, id)
        _ = e.waitForExistence(timeout: 15)
        for _ in 0..<12 where !(e.exists && e.isHittable) { app.swipeUp(velocity: .slow) }
        return e
    }

    func testHeChoosesTheDayAndSeesTheMorningAndEveryPart() {
        let app = launch(["AMSWS_RACE_PAGE": "1", "AMSWS_REHEARSAL": "pick"])
        reach(app, "rehearsal-choose").tap()
        XCTAssertTrue(any(app, "rehearsal-pick-save").waitForExistence(timeout: 5))
        XCTAssertTrue(any(app, "rehearsal-start").exists)
        any(app, "rehearsal-pick-save").tap()
        reach(app, "rehearsal-card").tap()
        XCTAssertTrue(any(app, "rehearsal-morning-05:00").waitForExistence(timeout: 5), "awake 3 hours before 08:00")
        XCTAssertTrue(reach(app, "rehearsal-part-breakfast").exists)
        XCTAssertFalse(any(app, "rehearsal-breakfast-works").exists, "nothing to answer before the day")
        // Removed and chosen again: the page never opens by itself.
        reach(app, "rehearsal-change-day").tap()
        reach(app, "rehearsal-remove").tap()
        app.buttons["Remove"].firstMatch.tap()
        reach(app, "rehearsal-choose").tap()
        XCTAssertTrue(any(app, "rehearsal-pick-save").waitForExistence(timeout: 5))
        any(app, "rehearsal-pick-save").tap()
        XCTAssertTrue(any(app, "rehearsal-card").waitForExistence(timeout: 5))
        XCTAssertFalse(any(app, "rehearsal-page").waitForExistence(timeout: 2))
    }

    func testWhatHeWantsToChangeStandsOnTheRacePage() {
        let app = launch(["AMSWS_RACE_PAGE": "1", "AMSWS_REHEARSAL": "after"])
        reach(app, "rehearsal-card").tap()
        reach(app, "rehearsal-run-change").tap()
        let note = reach(app, "rehearsal-note-run")
        note.tap()
        note.typeText("Start slower")
        app.navigationBars.buttons.firstMatch.tap()   // 2.80: a page further in, so Back
        let row = reach(app, "rehearsal-change-run")
        XCTAssertTrue(row.label.contains("Start slower"), row.label)
        XCTAssertEqual(row.value as? String, "not done")
        row.tap()
        XCTAssertEqual(row.value as? String, "done")
    }

    /* The last answer takes the card off Today, but never the page he is on. */
    func testTheLastAnswerDoesNotCloseThePage() {
        let app = launch(["AMSWS_REHEARSAL": "after"])
        reach(app, "rehearsal-card").tap()
        for p in ["swim", "changeovers", "bike"] { reach(app, "rehearsal-\(p)-works").tap() }
        reach(app, "rehearsal-run-change").tap()
        XCTAssertTrue(reach(app, "rehearsal-note-run").isHittable)
        XCTAssertTrue(any(app, "rehearsal-page").exists)
        any(app, "rehearsal-done").tap()
        XCTAssertTrue(any(app, "rehearsal-card").waitForNonExistence(timeout: 5))
    }

    func testTheCardIsOnTodayOnTheDay() {
        let app = launch(["AMSWS_REHEARSAL": "today"])
        XCTAssertTrue(any(app, "rehearsal-card").waitForExistence(timeout: 20))
    }
}
