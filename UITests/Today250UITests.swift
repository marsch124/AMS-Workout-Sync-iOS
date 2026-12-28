import XCTest

/*
 * 2.50 Today, simpler: today's session first with its own Done, one week card
 * with one line and the sports behind "Show sports", and one note open with
 * the others behind a button each. Invented data (the fixture plan, 16
 * September 2026, AMSWS_SUGGEST and AMSWS_NOTES). Found by identifier only.
 */
final class Today250UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ env: [String: String] = [:], arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += arguments
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_WEATHER"] = "1"   // never ask the simulator where it is: its location service can hang and hold the app
        for (k, v) in env { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func reveal(_ e: XCUIElement, in app: XCUIApplication) {
        // Clear of the bottom bar too: half behind it an element still counts as hittable, and the tap lands on a tab
        // (GitHub's run of 2.60: "2 more notes" at 779–805, the bar from 790).
        let bar = app.buttons["tab-today"]
        func clear() -> Bool { e.exists && e.isHittable && (!bar.exists || e.frame.maxY <= bar.frame.minY) }
        for _ in 0..<12 where !clear() { app.swipeUp(velocity: .slow) }
    }

    /* The session card stands above the week card; its facts are on the top line, and Mark done is on its page only (2.60). */
    func testTodaysSessionComesFirstAndDoneIsOnItsPage() {
        let app = launch()
        let session = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(session.waitForExistence(timeout: 15), "no session card for today")
        let week = any(app, "week-line")
        XCTAssertTrue(week.waitForExistence(timeout: 5), "the week card has no line")
        XCTAssertLessThan(session.frame.minY, week.frame.minY, "today's session is not above the week card")

        XCTAssertFalse(app.buttons["today-done-2026-09-16-run"].exists, "Mark done is back on Today")
        session.tap()
        let done = app.buttons["session-done-as-planned"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "no Mark done on the session's page")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Done stayed on a session that is done")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(session.waitForExistence(timeout: 5))
        XCTAssertFalse(any(app, "today-action-0").exists, "a Marked done line is back on Today")
    }

    /* 2.50.1: no row for one button — Not well at the foot of the page (2.60), Extra workout in the week card's title row. */
    func testButtonsSitInTheirCards() {
        let app = launch(["AMSWS_FAKE_DONE": "1", "AMSWS_FEEL": "4"])
        let session = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(session.waitForExistence(timeout: 15), "no session card for today")
        let notWell = app.buttons["not-well"]
        XCTAssertTrue(notWell.exists, "no Not well button")
        let week = any(app, "week-line")
        reveal(week, in: app)
        let extra = app.buttons["today-add-extra"]
        XCTAssertTrue(extra.exists, "no Extra workout button")
        XCTAssertLessThan(extra.frame.minY, week.frame.minY, "Extra workout is not in the week card's title row")
        XCTAssertGreaterThan(extra.frame.maxY, week.frame.minY - 40, "Extra workout is not in the week card's title row")
        XCTAssertGreaterThan(notWell.frame.minY, week.frame.maxY, "Not well is not under the week card")
    }

    /* 2.62: Tomorrow shows its session at once, nothing to unfold; a tap on the row opens it. */
    func testTomorrowShowsItsSessionAndATapOpensIt() {
        let app = launch(["AMSWS_TODAY": "2026-09-15", "AMSWS_NOTES": "1"])
        let row = app.buttons["today-session-2026-09-16-run"]
        reveal(row, in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 15), "tomorrow's run is not on Today")
        XCTAssertTrue(any(app, "tomorrow-line").exists, "no Tomorrow heading")
        XCTAssertTrue(any(app, "tomorrow-line").label.contains("16 Sep"), "2.72: the heading does not say the date")
        XCTAssertTrue(row.label.contains("Run"), "2.72: the row does not say its sport to VoiceOver")
        XCTAssertLessThan(row.frame.maxY, any(app, "week-line").frame.minY, "2.66: Tomorrow is not above This week")
        row.tap()
        XCTAssertTrue(any(app, "session-title").waitForExistence(timeout: 5), "the row did not open the session")
    }

    /* 2.69: the app icon at the top is a hidden link to This week. */
    func testTheAppIconLeadsToThisWeek() {
        // Very large text, so This week starts far down.
        let app = launch(["AMSWS_NOTES": "1"], arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        let icon = app.buttons["today-title"], line = any(app, "week-line")
        XCTAssertTrue(icon.waitForExistence(timeout: 15), "no app icon at the top")
        XCTAssertTrue(line.waitForExistence(timeout: 5), "no week card")
        let before = line.frame.minY
        icon.tap()
        let moved = expectation(for: NSPredicate { _, _ in line.frame.minY < before - 100 }, evaluatedWith: nil)
        wait(for: [moved], timeout: 5)
        XCTAssertTrue(line.isHittable, "This week is not on the screen")
        // 2.70: Today in the bar leads back to the top.
        app.buttons["tab-today"].tap()
        let back = expectation(for: NSPredicate { _, _ in abs(line.frame.minY - before) < 5 }, evaluatedWith: nil)
        wait(for: [back], timeout: 5)
    }

    /* 2.70: effort on Extra workout is chosen from a list. */
    func testEffortIsChosenFromAList() {
        let app = launch(["AMSWS_EXTRAFORM": "1"])
        let effort = app.buttons["extra-field-effort"]
        XCTAssertTrue(effort.waitForExistence(timeout: 15), "no effort list")
        effort.tap()
        let seven = app.buttons["7 \u{00B7} Hard"]
        XCTAssertTrue(seven.waitForExistence(timeout: 5), "7 is not in the list")
        seven.tap()
        let shown = expectation(for: NSPredicate { _, _ in (effort.value as? String) == "7 \u{00B7} Hard" }, evaluatedWith: nil)
        wait(for: [shown], timeout: 5)
    }

    /* One week card: one line, no per cent; the sports unfold behind "Show sports" and fold again. */
    func testOneWeekCardWithOneLineAndTheSportsBehindATap() {
        let app = launch()
        let line = any(app, "week-line")
        XCTAssertTrue(line.waitForExistence(timeout: 15), "the week card has no line")
        XCTAssertTrue(line.label.contains(" of "), "the line does not say done of planned: \(line.label)")
        XCTAssertFalse(line.label.contains("%"), "the per cent is still there: \(line.label)")
        XCTAssertFalse(any(app, "week-pace-words").exists, "the old pace words are still there")
        XCTAssertFalse(any(app, "week-so-far").exists, "the sports are open before a tap")

        let sports = app.buttons["week-sports-toggle"]
        reveal(sports, in: app)
        XCTAssertTrue(sports.exists, "no Show sports")
        sports.tap()
        XCTAssertTrue(any(app, "week-so-far").waitForExistence(timeout: 5), "Show sports did not unfold the sports")
        XCTAssertTrue(any(app, "week-so-far-run").exists, "no line for the run")
        sports.tap()
        XCTAssertFalse(any(app, "week-so-far").waitForExistence(timeout: 2), "Hide sports did not fold them")
    }

    /* The suggestion is the open note; each other note has a button with its name, which opens and folds just that one. */
    func testOneNoteIsOpenAndTheOthersHaveAButtonEach() {
        let app = launch(["AMSWS_SUGGEST": "card", "AMSWS_NOTES": "3"])
        let since = app.buttons["today-note-sinceYesterday"], gear = app.buttons["today-note-gear"]
        reveal(gear, in: app)
        XCTAssertTrue(gear.waitForExistence(timeout: 15), "no button for the shoes")
        XCTAssertTrue(since.exists, "no button for Since yesterday")
        XCTAssertEqual(since.label, "Since last time")
        XCTAssertTrue(any(app, "suggestion-headline").exists, "the suggestion is not the open note")
        XCTAssertFalse(app.buttons["today-note-suggestion"].exists, "the open note has a button too")
        // A folded note is still built at no height (the page measures which notes have something); it is disabled.
        let note = any(app, "since-yesterday")
        XCTAssertFalse(note.exists && note.isEnabled, "a waiting note is open")
        XCTAssertFalse(any(app, "today-notes-open").exists)

        since.tap()
        XCTAssertTrue(any(app, "today-notes-open").waitForExistence(timeout: 5), "the note did not open")
        XCTAssertTrue(any(app, "since-yesterday").waitForExistence(timeout: 5), "Since yesterday did not open")
        XCTAssertEqual(since.value as? String, "open")
        XCTAssertEqual(gear.value as? String, "closed")
        since.tap()
        XCTAssertTrue(any(app, "today-notes").waitForExistence(timeout: 5), "a second tap did not fold the note")
    }
}
