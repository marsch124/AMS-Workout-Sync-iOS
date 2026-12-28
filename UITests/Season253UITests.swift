import UIKit
import XCTest

/*
 * 2.53, lane season: Today's phase line and the Phases page (E1), the Sunday recap and "Your weeks" (E3),
 * tomorrow's When (E4) and the Race result page (E5). Found by identifier only, with the invented plan and the
 * DEBUG picture switches. Written and compiled; not run here.
 */
final class Season253UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ extra: [String: String] = [:], plan name: String = "plan") -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: name, withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_WEATHER"] = "1"   // never ask the simulator where it is: its location service can hang and hold the app
        for (k, v) in extra { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    /* E1: the row under Today's title opens the Phases page; Done closes it. */
    func testPhaseLineOpensThePhasesPage() {
        let app = launch(["AMSWS_PHASES": "1"])
        let any = app.descendants(matching: .any)
        let line = app.buttons["today-phase-line"]
        XCTAssertTrue(line.waitForExistence(timeout: 20), "no phase line under Today's title")
        XCTAssertTrue(line.label.contains("Base 2"), "the line does not name the phase: \(line.label)")
        XCTAssertTrue(line.label.contains("easy week"), "the line does not say the kind of week: \(line.label)")
        XCTAssertTrue(line.label.contains("Phases"), "the row does not say where the tap leads")
        line.tap()
        XCTAssertTrue(any["phases-page"].waitForExistence(timeout: 10), "the Phases page did not open")
        XCTAssertTrue(any["phases-here"].exists, "no You are here line")
        XCTAssertTrue(any["phases-this"].exists, "no What this phase builds card")
        XCTAssertTrue(any["phases-next"].exists, "no What comes next card")
        XCTAssertTrue(app.buttons["phases-row-0"].exists && app.buttons["phases-row-1"].exists, "the phases are not listed")
        XCTAssertTrue(any["phases-race"].exists, "no race row")
        app.buttons["phases-done"].tap()
        XCTAssertTrue(line.waitForExistence(timeout: 10))
    }

    /* E1: while he rests, the line does not say "easy week". */
    func testPhaseLineDoesNotContradictARest() {
        let app = launch(["AMSWS_PHASES": "ill"])
        let line = app.buttons["today-phase-line"]
        XCTAssertTrue(line.waitForExistence(timeout: 20))
        XCTAssertFalse(line.label.contains("easy week"), "the line says easy week over a rest: \(line.label)")
        XCTAssertTrue(line.label.contains("sick, training paused"), line.label)
    }

    /* E3: the recap card on Today, and every week under "Your weeks". */
    func testTheWeekRecapCardAndYourWeeks() {
        let app = launch(["AMSWS_RECAP": "1", "AMSWS_TODAY": "2026-09-21"], plan: "plan-done")
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["recap-card"].waitForExistence(timeout: 20), "no recap card on Today")
        XCTAssertTrue(any["recap-title"].exists && any["recap-line-0"].exists, "the recap has no words")
        app.buttons["recap-earlier"].tap()
        XCTAssertTrue(any["recaps-page"].waitForExistence(timeout: 10), "Your weeks did not open")
        app.buttons["recaps-done"].tap()
        app.buttons["recap-put-away"].tap()
        XCTAssertFalse(any["recap-card"].waitForExistence(timeout: 3), "Put away did not hide the card")
    }

    /* E4: the Tomorrow line asks When; the answer shows, and a second tap takes it back. */
    func testTomorrowAsksWhen() {
        let app = launch(["AMSWS_TODAY": "2026-09-15"])
        let any = app.descendants(matching: .any)
        let morning = app.buttons["tomorrow-when-morning"]
        XCTAssertTrue(morning.waitForExistence(timeout: 20), "the Tomorrow line does not ask When")
        // Clear of the bottom bar, or the tap lands on a tab.
        let bar = app.buttons["tab-today"]
        for _ in 0..<12 where !(morning.isHittable && morning.frame.maxY <= bar.frame.minY) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(app.buttons["tomorrow-when-midday"].exists && app.buttons["tomorrow-when-evening"].exists)
        morning.tap()
        XCTAssertTrue(morning.isSelected, "the answer is not shown on its button")
        XCTAssertTrue(any["tomorrow-line"].label.contains("Tomorrow morning"), "the heading does not say it")
        XCTAssertLessThan(morning.frame.height, 45, "2.63: the buttons are small")
        XCTAssertLessThan(abs(morning.frame.midY - any["tomorrow-line"].frame.midY), 12, "not beside the heading")
        XCTAssertFalse(any["tomorrow-when-line"].exists, "words under the buttons are back")
        morning.tap()
        XCTAssertFalse(morning.isSelected, "a second tap did not take the answer back")
    }

    /* 2.73: today's card says when he trains, and no heading above it says the card's words again. */
    func testTodaySaysWhen() {
        let app = launch(["AMSWS_WHEN": "evening"])
        let card = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'today-session-'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 20), "no card on Today")
        XCTAssertTrue(card.label.contains("EVENING"), "the card does not say when: \(card.label)")
        XCTAssertFalse(app.staticTexts["today-when-line"].exists, "the heading is back")
    }

    /* 2.73: a test's long instruction is short on the card and whole on its page. */
    func testALongNameIsShortOnTheCardAndWholeOnItsPage() {
        let app = launch(plan: "plan-long")
        let card = app.buttons["today-session-2026-09-16-swim"]
        XCTAssertTrue(card.waitForExistence(timeout: 20), "no swim today")
        XCTAssertTrue(card.label.contains("Test: 400 m + 200 m"), card.label)
        card.tap()
        let whole = app.staticTexts["session-full-name"]
        XCTAssertTrue(whole.waitForExistence(timeout: 10), "What to do is missing")
        XCTAssertTrue(whole.label.contains("full recovery between"), whole.label)
    }

    /* E5: the Race result page with a result, and the page for entering one with Cancel and Save. */
    func testTheRaceResultPage() {
        let app = launch(["AMSWS_RACE_RESULT": "1"])
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["race-result-page"].waitForExistence(timeout: 20), "the Race result page did not open")
        XCTAssertTrue(any["race-result-total"].waitForExistence(timeout: 10), "no total time")
        XCTAssertTrue(any["race-result-total-note"].exists, "the splits differ from the total and nothing says so")
        for leg in ["swim", "t1", "bike", "t2", "run"] { XCTAssertTrue(any["race-result-leg-\(leg)"].exists, "no row for \(leg)") }
        XCTAssertTrue(any["race-result-place-overall"].exists && any["race-result-place-group"].exists, "no place")
        app.buttons["race-result-edit"].tap()
        XCTAssertTrue(any["race-result-edit-page"].waitForExistence(timeout: 10), "the page for entering the result did not open")
        XCTAssertTrue(app.buttons["race-result-cancel"].exists && app.buttons["race-result-save"].exists, "no Cancel and Save")
        app.buttons["race-result-time-bike"].tap()
        XCTAssertTrue(any["race-result-wheels-bike"].waitForExistence(timeout: 5), "no wheels for the bike time")
        app.buttons["race-result-cancel"].tap()
        XCTAssertTrue(any["race-result-total"].waitForExistence(timeout: 10))
    }

    func testAnEmptyRaceResultSaysWhatToDo() {
        let app = launch(["AMSWS_RACE_RESULT": "empty"])
        let any = app.descendants(matching: .any)
        XCTAssertTrue(any["race-result-empty"].waitForExistence(timeout: 20), "an empty result says nothing")
        XCTAssertTrue(app.buttons["race-result-edit"].exists, "no button to enter the result")
        XCTAssertFalse(any["race-result-total"].exists)
    }
}
