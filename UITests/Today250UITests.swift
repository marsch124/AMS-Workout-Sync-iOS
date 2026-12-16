import XCTest

/*
 * 2.50 Today, simpler: today's session first with its own Done, one week card
 * with one line and the sports behind "Show sports", and one note open with
 * the others behind "n more notes". Invented data (the fixture plan, 16
 * September 2026, AMSWS_SUGGEST and AMSWS_NOTES). Found by identifier only.
 */
final class Today250UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ env: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        for (k, v) in env { app.launchEnvironment[k] = v }
        app.launch()
        return app
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func reveal(_ e: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !(e.exists && e.isHittable) { app.swipeUp() }
    }

    /* The session card stands above the week card; Done marks it done and leaves the "Marked done · Undo" line. */
    func testTodaysSessionComesFirstWithItsOwnDone() {
        let app = launch()
        let session = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(session.waitForExistence(timeout: 15), "no session card for today")
        let week = any(app, "week-line")
        XCTAssertTrue(week.waitForExistence(timeout: 5), "the week card has no line")
        XCTAssertLessThan(session.frame.minY, week.frame.minY, "today's session is not above the week card")

        let done = app.buttons["today-done-2026-09-16-run"]
        XCTAssertTrue(done.exists, "today's session has no Done button")
        XCTAssertLessThan(done.frame.minY, week.frame.minY, "Done is not with the session")
        done.tap()
        XCTAssertTrue(any(app, "today-action-0").waitForExistence(timeout: 5), "no Marked done line")
        XCTAssertTrue(app.buttons["today-action-undo-0"].exists, "no Undo on the line")
        XCTAssertFalse(done.exists, "Done stayed on a session that is done")
    }

    /* 2.50.1: no row for one button — Done inside the session card, Not well on the title row, Extra workout in the week card's title row. */
    func testButtonsSitInTheirCards() {
        let app = launch(["AMSWS_FAKE_DONE": "1", "AMSWS_FEEL": "4", "AMSWS_LADDER": "2"])
        let session = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(session.waitForExistence(timeout: 15), "no session card for today")
        let done = app.buttons["today-done-2026-09-16-run"]
        XCTAssertTrue(done.exists, "today's session has no Done button")
        XCTAssertLessThan(done.frame.maxY, session.frame.maxY + 1, "Done is not inside the session card")
        let band = any(app, "ill-status-band")
        let notWell = app.buttons["ill-not-well"]
        XCTAssertTrue(band.exists && notWell.exists, "no way-back band or no Not well button")
        XCTAssertLessThan(notWell.frame.maxY, band.frame.minY + 1, "Not well is not above the band, on the title row")
        let week = any(app, "week-line")
        reveal(week, in: app)
        let extra = app.buttons["today-add-extra"]
        XCTAssertTrue(extra.exists, "no Extra workout button")
        XCTAssertLessThan(extra.frame.minY, week.frame.minY, "Extra workout is not in the week card's title row")
        XCTAssertGreaterThan(extra.frame.maxY, week.frame.minY - 40, "Extra workout is not in the week card's title row")
    }

    /* 2.51: Tomorrow is one line at the foot; a tap unfolds its session card, a second tap folds it. */
    func testTomorrowIsOneLineThatUnfolds() {
        let app = launch(["AMSWS_TODAY": "2026-09-15", "AMSWS_NOTES": "1"])
        let line = app.buttons["tomorrow-line"]
        reveal(line, in: app)
        XCTAssertTrue(line.waitForExistence(timeout: 15), "no Tomorrow line")
        XCTAssertTrue(line.label.contains("Run"), "the Tomorrow line does not name the sport: \(line.label)")
        let card = app.buttons["today-session-2026-09-16-run"]
        if card.exists { line.tap() }              // the fold is remembered: start folded
        XCTAssertFalse(card.exists, "tomorrow's card shows while folded")
        line.tap()
        reveal(card, in: app)
        XCTAssertTrue(card.waitForExistence(timeout: 5), "tomorrow's card did not unfold")
        line.tap()
        XCTAssertFalse(card.waitForExistence(timeout: 2), "tomorrow's card did not fold again")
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

    /* The suggestion is the open note; the others wait behind "n more notes", open in place, and fold again. */
    func testOneNoteIsOpenAndTheOthersWaitBehindALine() {
        let app = launch(["AMSWS_SUGGEST": "card", "AMSWS_NOTES": "3"])
        let more = app.buttons["today-more-notes"]
        reveal(more, in: app)
        XCTAssertTrue(more.waitForExistence(timeout: 15), "no more-notes line")
        XCTAssertTrue(more.label.contains("more note"), "the line does not count the notes: \(more.label)")
        XCTAssertTrue(any(app, "suggestion-headline").exists, "the suggestion is not the open note")
        // A folded note is still built at no height (the page measures which notes have something); it is disabled.
        let since = any(app, "since-yesterday")
        XCTAssertFalse(since.exists && since.isEnabled, "a waiting note is open")
        XCTAssertFalse(any(app, "today-notes-open").exists)

        more.tap()
        XCTAssertTrue(any(app, "today-notes-open").waitForExistence(timeout: 5), "the notes did not open")
        XCTAssertTrue(any(app, "since-yesterday").waitForExistence(timeout: 5), "Since yesterday did not open")
        let fewer = app.buttons["today-notes-fewer"]
        reveal(fewer, in: app)
        XCTAssertTrue(fewer.exists, "no Show fewer")
        fewer.tap()
        XCTAssertTrue(app.buttons["today-more-notes"].waitForExistence(timeout: 5), "Show fewer did not fold the notes")
    }
}
