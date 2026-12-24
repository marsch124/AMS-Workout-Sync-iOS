import XCTest

/*
 * The app driven the way he uses it, found by accessibility identifier and
 * never by its words — a label can be improved without a test noticing.
 *
 * Every test opens the same small workbook (UITests/Fixtures/plan.xlsx: the
 * web app's "plain" fortnight plus an invented zones sheet — never his real
 * plan) on a fixed day, Wednesday 16 September 2026, whose one session is a
 * 35-minute run at Z2.
 *
 * Grown one test at a time; each was seen to go red when the thing it names
 * was broken on purpose.
 */
final class WorkoutSyncUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /* Every test starts clean: nothing waiting to sync, nothing remembered. */
    private func launch(canLog: Bool = false, garmin: Bool = false, extraForm: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        if canLog { app.launchEnvironment["AMSWS_SHOW_BUTTONS"] = "1" }
        // Pretend Health: a ride, a walk, and his pool swim of 21 September —
        // 46.5 minutes in all, 1,275 m, of which 24.7 minutes swimming.
        if garmin { app.launchEnvironment["AMSWS_FAKE_HEALTH"] = "1" }
        // "1" opens the extra form on today; a day key opens it on that day.
        if let extraForm { app.launchEnvironment["AMSWS_EXTRAFORM"] = extraForm }
        app.launch()
        return app
    }

    /*
     * 2.53 (A3, his pick "One line with a button"): past sessions without a mark are no cards on Today any more;
     * they stand under Sessions › Missed, where one he did train can still be opened and logged. This opens such a
     * session (e.g. "2026-09-13-strength") through the Sessions tab and its Missed filter.
     * (Today's "Look at them" button has its own test, Back253UITests.testLookAtThemOpensTheMissedList.)
     */
    private func openPassedSession(_ app: XCUIApplication, _ dayAndSport: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.buttons["tab-plan"].waitForExistence(timeout: 15), file: file, line: line)
        XCTAssertFalse(app.buttons["today-session-" + dayAndSport].exists, "an earlier day's card is back on Today", file: file, line: line)
        app.buttons["tab-plan"].tap()
        let missed = app.buttons["sessions-filter-missed"]
        XCTAssertTrue(missed.waitForExistence(timeout: 10), "Sessions has no Missed filter in its row", file: file, line: line)
        missed.tap()
        let row = app.descendants(matching: .any).matching(identifier: "sessions-session-" + dayAndSport).firstMatch
        var down = 0
        while !(row.exists && row.isHittable) && down < 8 { app.swipeUp(); down += 1 }
        XCTAssertTrue(row.exists && row.isHittable, "the session behind today is not on the Missed list", file: file, line: line)
        row.tap()
    }

    /* 14. Deleting every photograph asks first. The pictures are the only
           copies, so a mis-tap must not be able to take them. */
    func testDeletingEveryPhotographAsksFirst() {
        let app = launch(canLog: true)
        XCTAssertTrue(app.buttons["today-settings"].waitForExistence(timeout: 15))
        app.buttons["today-settings"].tap()

        // A settings row is a composite: its identifier reaches its children
        // too, so take the first rather than insisting on one.
        let count = app.descendants(matching: .any).matching(identifier: "photos-count").firstMatch
        XCTAssertTrue(count.waitForExistence(timeout: 10), "Settings does not say how many photographs there are")
        let before = count.label

        let delete = app.buttons["photos-delete-all"]
        if delete.exists {
            delete.tap()
            // A dialog is waiting; nothing may have gone yet.
            XCTAssertEqual(count.label, before, "photographs went without being asked about")
        }
    }

    /* 13. Settings says what Health hands over for today and for yesterday,
           behind a toggle — so a silent refusal is visible. */
    func testSettingsSaysWhatHealthHandsOver() {
        let app = launch(garmin: true)
        XCTAssertTrue(app.buttons["today-settings"].waitForExistence(timeout: 15))
        app.buttons["today-settings"].tap()
        // 2.50: Apple Health is set up from Settings › Connections.
        let connections = app.descendants(matching: .any)["settings-connections"]
        XCTAssertTrue(connections.waitForExistence(timeout: 10))
        connections.tap()
        let healthRow = app.descendants(matching: .any)["connection-health"]
        XCTAssertTrue(healthRow.waitForExistence(timeout: 10))
        healthRow.tap()

        // A disclosure row since build 60 — a switch would say it turns
        // Health on, which it does not.
        let toggle = app.buttons["health-what"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "Settings has no way to see what Health hands over")
        let today = app.descendants(matching: .any).matching(identifier: "health-today-row")
        XCTAssertEqual(today.count, 0, "the lists are behind the toggle until it is tapped")
        toggle.tap()

        XCTAssertTrue(today.firstMatch.waitForExistence(timeout: 10), "today is not listed")
        XCTAssertEqual(today.count, 3, "all of today's workouts belong in the list")
        let yesterday = app.descendants(matching: .any).matching(identifier: "health-yesterday-row")
        XCTAssertEqual(yesterday.count, 3, "yesterday has a heading and a list of its own")
        XCTAssertTrue(app.staticTexts["health-probe"].exists,
                      "pressing Ask again must leave something on screen that says Health answered")
        // The night's three numbers are said here whether Health has them or not,
        // because Today hides them when it has nothing.
        for id in ["night-sleep", "night-resting", "night-hrv"] {
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: id).firstMatch
                .waitForExistence(timeout: 10), "\(id) is not said in Settings")
        }
    }

    /* 12. A session offers the day's workouts even when Health filed them
           under another sport — his run of 29 September was in Health and the
           form said there was none. */
    func testTheFormOffersWorkoutsOfAnotherSport() {
        let app = launch(canLog: true, garmin: true)
        // The strength session of 13 September: behind him, and none of the
        // day's Health workouts is a strength session.
        openPassedSession(app, "2026-09-13-strength")
        let details = app.buttons["session-log-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()
        XCTAssertTrue(app.buttons["health-use-bike"].waitForExistence(timeout: 5),
                      "the day's other workouts are not offered, so a mis-filed one cannot be used")
    }

    /* 11. With Apple Health off, the form says so and offers to put it back on. */
    func testTheFormSaysWhenAppleHealthIsOff() {
        let app = launch(canLog: true, extraForm: "1")
        let turnOn = app.buttons["health-turn-on"]
        XCTAssertTrue(turnOn.waitForExistence(timeout: 15),
                      "with Health off the form says nothing about it, and the missing suggestions look like a fault")
    }

    /* 10. Save is never a dead grey button: pressed early it says what is missing. */
    func testTheExtraFormNeverGoesDead() {
        let app = launch(canLog: true, extraForm: "1")
        let save = app.buttons["extra-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 15))
        XCTAssertTrue(save.isEnabled, "the main button must never be grey")
        save.tap()
        XCTAssertTrue(app.staticTexts["extra-problem"].waitForExistence(timeout: 3),
                      "pressed with nothing typed, Save must say what it wants")
        XCTAssertTrue(app.textFields["extra-field-duration"].exists, "the form closed without saving anything")
    }

    /* 9. An extra done yesterday, marked as counting, is in the words under the week's bar today. */
    func testAnExtraDoneYesterdayCountsInThisWeek() {
        let app = launch(canLog: true, extraForm: "2026-09-15")
        let minutes = app.textFields["extra-field-duration"]
        XCTAssertTrue(minutes.waitForExistence(timeout: 15))
        // Rowing, so this row cannot be confused with the fixture's walk of the same day.
        app.buttons["extra-activity"].tap()
        let rowing = app.buttons["extra-activity-rowing"]
        XCTAssertTrue(rowing.waitForExistence(timeout: 5), "Rowing is not among the activities")
        rowing.tap()
        minutes.tap()
        minutes.typeText("40")
        app.buttons["extra-counts-yes"].tap()
        app.buttons["extra-save"].tap()

        // 2.50: the extra time stands in the week card's unfolded part ("Show sports").
        let sports = app.buttons["week-sports-toggle"]
        XCTAssertTrue(sports.waitForExistence(timeout: 5), "the week card has no Show sports")
        // The fold is remembered on the device: tap only while it is folded.
        if sports.label.contains("Show") { sports.tap() }
        let words = app.staticTexts["week-extra-words"]
        XCTAssertTrue(words.waitForExistence(timeout: 5), "yesterday's extra is not in this week's card")
        XCTAssertTrue(words.label.contains("40m"), "the week does not count it: \(words.label)")

        app.buttons["tab-plan"].tap()
        app.buttons["sessions-filter-done"].tap()
        XCTAssertTrue(app.buttons["sessions-extra-2026-09-15-rowing"].waitForExistence(timeout: 5),
                      "the extra was not kept on the day it was done")
    }

    /* 8. The four lists stay under the thumb: the filter row does not scroll away. */
    func testTheSessionsFiltersStayWhileScrolling() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-plan"].waitForExistence(timeout: 15))
        app.buttons["tab-plan"].tap()

        // 2.53: All is one of four filters in a row.
        let all = app.buttons["sessions-filter-all"]
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        all.tap()

        let title = app.staticTexts["sessions-title"]
        let done = app.buttons["sessions-filter-done"]
        XCTAssertTrue(done.isHittable, "the filter row is not on screen to begin with")
        let list = app.scrollViews.firstMatch
        for _ in 0..<4 { list.swipeUp(velocity: .fast) }

        XCTAssertFalse(title.isHittable, "the list did not scroll at all")
        XCTAssertTrue(done.isHittable, "the filter buttons scrolled away with the list")
    }

    /* 7. An extra listed under Sessions → Done carries the done tick, as a done session does. */
    func testExtrasUnderDoneCarryTheTick() {
        let app = launch()
        XCTAssertTrue(app.buttons["tab-plan"].waitForExistence(timeout: 15))
        app.buttons["tab-plan"].tap()
        let done = app.buttons["sessions-filter-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        let walk = app.buttons["sessions-extra-2026-09-15-walk"]
        XCTAssertTrue(walk.waitForExistence(timeout: 5), "the extra walk of 15 September is not under Done")
        XCTAssertTrue(walk.label.contains("Done"), "the extra carries no done tick: \(walk.label)")
    }

    /* 6. An extra's form offers what Garmin sent to Apple Health, as a session's does. */
    func testExtraFormOffersGarminFromHealth() {
        let app = launch(canLog: true, garmin: true, extraForm: "1")
        let use = app.buttons["health-use-walk"]
        XCTAssertTrue(use.waitForExistence(timeout: 15), "the extra's form does not offer the walk from Health")
        let minutes = app.textFields["extra-field-duration"]
        XCTAssertTrue(minutes.waitForExistence(timeout: 5))
        use.tap()
        XCTAssertEqual(minutes.value as? String, "35", "Use should fill the walk's 35 minutes")
    }

    /* 5. The app never works out a pace: Use fills time, distance and heart rate, and the pace stays his. */
    func testUseFromGarminLeavesThePaceAlone() {
        let app = launch(canLog: true, garmin: true)
        // The swim of 14 September, behind him: reached through Sessions › Missed (2.53).
        openPassedSession(app, "2026-09-14-swim")
        let details = app.buttons["session-log-details"]
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()

        let pace = app.textFields["field-avgPace"]
        // 2.53: the time is picked, not typed: its row is a button that reads "Time, 47 min".
        let duration = app.buttons["pick-actualDuration"]
        XCTAssertTrue(pace.waitForExistence(timeout: 5), "the swim form has no pace box")
        let paceBefore = pace.value as? String
        let durationBefore = duration.label

        let use = app.buttons["health-use-swim"]
        XCTAssertTrue(use.waitForExistence(timeout: 5), "the form does not offer the pool swim from Health")
        use.tap()

        XCTAssertNotEqual(duration.label, durationBefore, "Use should fill the time")
        XCTAssertEqual(duration.label, "Time, 47 min")
        XCTAssertEqual(pace.value as? String, paceBefore, "the pace must be left for him — never 3:39, never any sum")
    }

    /* 4. Once a session is logged, Missed and Move are gone and only a small Adjust stays. */
    /* 18. With no Dropbox the app cannot write, and Today used to say so in a
           pill that read "Read only" — shaped like a button, with nothing to
           press. It is a button that goes to where Dropbox is connected. */
    func testWithoutDropboxTodayOffersToConnectIt() {
        let app = launch()   // no logging, as with no Dropbox
        let connect = app.buttons["today-connect-dropbox"]
        XCTAssertTrue(connect.waitForExistence(timeout: 15), "Today offers no way to connect Dropbox")
        connect.tap()
        XCTAssertTrue(app.buttons["settings-whats-new"].waitForExistence(timeout: 10),
                      "the button did not take him to Settings")
    }

    /* 17. The morning numbers stand at the top of Today, before the day's
           training rather than after it. */
    func testTodayShowsLastNightsNumbers() {
        let app = launch(garmin: true)
        // The line is found by its identifier, and then waited for until it has
        // said something: the element can exist a moment before its text does,
        // and reading it that instant found it empty (27 October 2026).
        func line(containing text: String) -> XCUIElement {
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'morning-line' AND label CONTAINS %@", text))
                .firstMatch
        }
        // The pretended Health: slept 7h 24m, resting 48 against a normal of 50,
        // HRV 64 against 58. One row, so one element, read by its label.
        XCTAssertTrue(line(containing: "7h 24m").waitForExistence(timeout: 20), "the sleep is not shown")
        XCTAssertTrue(line(containing: "48").exists, "the resting heart rate is not shown")
        XCTAssertTrue(line(containing: "64").exists, "the HRV is not shown")
        // Against his own fortnight, not against anybody else's.
        XCTAssertTrue(line(containing: "your normal").exists, "the numbers have nothing to be measured against")
        // The trend is said, not only shown: 48 against 50 is two below.
        XCTAssertTrue(line(containing: "Resting pulse 48, 2 below your normal").exists, "the resting trend is missing")
        XCTAssertLessThan(line(containing: "7h 24m").frame.height, 40, "the morning line is meant to be a single row")
    }

    /* 16. 2.53 (his pick): the list offers four filters in a row — Upcoming, Done, Missed, All — each with its
           count; the whole-plan bar stays gone from this page (2.50). */
    func testTheSessionsListHasFourFiltersInARow() {
        let app = launch()
        app.buttons["tab-plan"].tap()

        let done = app.buttons["sessions-filter-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "the Sessions list has no Done")
        for name in ["upcoming", "missed", "all"] {
            XCTAssertTrue(app.buttons["sessions-filter-\(name)"].exists, "no \(name) filter")
        }
        XCTAssertFalse(app.descendants(matching: .any)["sessions-bar"].exists, "the whole-plan bar is still on the list")
        XCTAssertFalse(app.buttons["sessions-more"].exists, "Missed and All are still behind More")
    }

    /* 15. "Tomorrow" in the Change sheet (2.53; it was +1 in the Move sheet) puts the session on tomorrow in one tap. The
           move he makes most often, so it must not need the date wheel. */
    func testPlusOneMovesTheSessionToTomorrow() {
        let app = launch(canLog: true)
        let today = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(today.waitForExistence(timeout: 15))
        // Nothing of that sport on tomorrow yet, or the check below proves nothing.
        XCTAssertFalse(app.buttons["today-session-2026-09-17-run"].exists,
                       "the fixture must not already hold a run on the 17th")
        today.tap()

        // 2.53: Move is in the one Change sheet; its quick button says "Tomorrow" and keeps its identifier.
        let change = app.buttons["change-open-2026-09-16-run"]
        XCTAssertTrue(change.waitForExistence(timeout: 10), "a session of today offers no Change")
        change.tap()
        let plusOne = app.buttons["move-tomorrow"]
        XCTAssertTrue(plusOne.waitForExistence(timeout: 10), "the Change sheet offers no Tomorrow")
        plusOne.tap()
        // The sheet says what it did, with Undo; Done closes it.
        XCTAssertTrue(app.buttons["change-done-main"].waitForExistence(timeout: 5))
        app.buttons["change-done-main"].tap()

        // The sheet closes onto the session's own screen, which carries none of
        // the day's rows; the Today tab, tapped while already on Today, goes
        // back to its first screen.
        app.buttons["tab-today"].tap()
        let gone = expectation(for: NSPredicate(format: "exists == false"),
                               evaluatedWith: app.buttons["today-session-2026-09-16-run"])
        wait(for: [gone], timeout: 10)              // it is no longer today's session
        // Since 2.51 Tomorrow is one folded line at the foot of Today: it names the sport, and a tap unfolds the card.
        let line = app.buttons["tomorrow-line"]
        var down = 0
        while !(line.exists && line.isHittable) && down < 8 { app.swipeUp(); down += 1 }
        XCTAssertTrue(line.exists && line.isHittable, "no Tomorrow line on Today after the move")
        XCTAssertTrue(line.label.contains("Run"), "the Tomorrow line does not name the moved run: \(line.label)")
        let moved = app.buttons["today-session-2026-09-17-run"]
        if !moved.exists { line.tap() }             // the fold is remembered on the device
        down = 0
        while !moved.exists && down < 4 { app.swipeUp(); down += 1 }
        XCTAssertTrue(moved.waitForExistence(timeout: 10), "the session did not land on tomorrow")
    }

    func testLoggingLeavesOnlyAdjust() {
        let app = launch(canLog: true)
        let run = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(run.waitForExistence(timeout: 15))
        run.tap()

        XCTAssertTrue(app.buttons["session-missed"].waitForExistence(timeout: 5), "a session to do offers Missed")
        XCTAssertTrue(app.buttons["session-more"].exists, "a session to do offers More")
        XCTAssertFalse(app.buttons["session-adjust"].exists, "Adjust is for a session already logged")

        app.buttons["session-done-as-planned"].tap()

        XCTAssertTrue(app.buttons["session-adjust"].waitForExistence(timeout: 5), "a logged session keeps a way to fix a typo")
        XCTAssertFalse(app.buttons["session-missed"].exists, "Missed makes no sense on a logged session")
        XCTAssertFalse(app.buttons["session-done-as-planned"].exists)
        app.buttons["session-more"].tap()
        XCTAssertTrue(app.buttons["Not done after all"].waitForExistence(timeout: 5), "More holds the way back")
        XCTAssertFalse(app.buttons["Move to another day"].exists, "Move makes no sense on a logged session")
    }

    /* 19. The two questions take one tap each, and the load on Progress
           counts a workout from Health that the plan never held.
           Today shows a word afterwards and nothing more. */
    func testTheTwoQuestionsTakeOneTapEachAndLoadCounts() {
        let app = launch(canLog: true, garmin: true)

        // The morning question: one tap answers it; since 2.36 the faces stay, small, with the answer chosen.
        let question = app.staticTexts["feel-question"]
        XCTAssertTrue(question.waitForExistence(timeout: 15), "Today does not ask how he feels")
        app.buttons["feel-4"].tap()
        // Since 2.10 the face is saved at once but the card stays for a few words; Skip closes it.
        let skip = app.buttons["feel-note-skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5), "no Skip on the card after the face")
        skip.tap()
        XCTAssertTrue(skip.waitForNonExistence(timeout: 5), "the few words stay open after Skip")
        // 2.49.5: answered, the card is one folded line; Change opens the small faces again.
        let folded = app.buttons["feel-folded"]
        XCTAssertTrue(folded.waitForExistence(timeout: 5), "the answered card does not fold")
        folded.tap()
        XCTAssertTrue(question.waitForExistence(timeout: 5), "the faces do not open from the folded line")
        XCTAssertTrue(app.buttons["feel-4"].isSelected, "the small Good face is not the chosen one")
        // Unwell is not offered here: this test's plan lives in Dropbox, not in the app (SuggestionUITests covers it).
        XCTAssertTrue(app.buttons["feel-5"].exists, "the other small faces are not there after the answer")

        // After Done: how hard, one tap, and the question does not come back.
        app.buttons["today-session-2026-09-16-run"].tap()
        let hard = app.staticTexts["how-hard-question"]
        XCTAssertTrue(app.buttons["session-done-as-planned"].waitForExistence(timeout: 5))
        XCTAssertFalse(hard.exists, "a session still to do is asked how hard it was")
        app.buttons["session-done-as-planned"].tap()
        XCTAssertTrue(hard.waitForExistence(timeout: 5), "Done is not followed by How hard was it?")
        app.buttons["effort-6"].tap()
        XCTAssertTrue(hard.waitForNonExistence(timeout: 5), "the question stays after a number was tapped")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Progress: the Load card, and a hike from Health that asks its own question.
        app.buttons["tab-progress"].tap()
        let week = app.descendants(matching: .any).matching(identifier: "load-this-week").firstMatch
        XCTAssertTrue(week.waitForExistence(timeout: 10), "Progress has no Load card")
        let before = week.label
        let ask = app.buttons.matching(identifier: "load-how-hard").firstMatch
        XCTAssertTrue(ask.waitForExistence(timeout: 5), "a workout outside the plan is not offered a How hard?")
        ask.tap()
        let nine = app.buttons["load-effort-9"]
        XCTAssertTrue(nine.waitForExistence(timeout: 5))
        nine.tap()
        XCTAssertTrue(nine.waitForNonExistence(timeout: 5))
        XCTAssertNotEqual(week.label, before, "the week's load did not move when the hike was given a number")
    }

    /* 1. It opens on Today with today's session, and Settings carries the version. */
    func testOpensOnTodayAndSettingsShowsTheVersion() {
        let app = launch()

        let run = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(run.waitForExistence(timeout: 15), "Today does not show the day's run")
        XCTAssertTrue(run.isHittable, "the day's run is not on screen")

        let title = app.staticTexts["settings-title"]
        XCTAssertFalse(title.exists && title.isHittable, "Settings is already on screen before its tab was tapped")
        app.buttons["today-settings"].tap()
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        let shown = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: title)
        wait(for: [shown], timeout: 5)

        let whatsNew = app.buttons["settings-whats-new"]
        XCTAssertTrue(whatsNew.waitForExistence(timeout: 5))
        XCTAssertNotNil(whatsNew.label.range(of: #"AMS Triathlon Training \d+(\.\d+)+ \(\d+\)"#, options: .regularExpression),
                        "the version is missing from What's new: \(whatsNew.label)")
    }

    /* 3. The race's words are behind the flag on Progress, not on the screen. */
    func testTheRaceIsBehindTheFlag() {
        let app = launch()
        XCTAssertTrue(app.buttons["today-session-2026-09-16-run"].waitForExistence(timeout: 15))
        app.buttons["tab-progress"].tap()

        let flag = app.buttons["race-what"]
        XCTAssertTrue(flag.waitForExistence(timeout: 5), "Progress has no race flag")
        XCTAssertFalse(app.staticTexts["race-title"].exists, "the race description is on the screen before the flag was tapped")
        flag.tap()
        let title = app.staticTexts["race-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 3), "the flag did not show what the race is")
        XCTAssertFalse(title.label.isEmpty)
        flag.tap()
        XCTAssertFalse(title.waitForExistence(timeout: 2), "the race description did not go away again")
    }

    /* 2. A session's Z2 opens what Z2 is for him: one heart-rate row, from the zones sheet. */
    func testASessionsZoneOpensWhatItMeans() {
        let app = launch()

        let run = app.buttons["today-session-2026-09-16-run"]
        XCTAssertTrue(run.waitForExistence(timeout: 15))
        run.tap()
        XCTAssertTrue(app.staticTexts["session-title"].waitForExistence(timeout: 5), "the session did not open")

        let pill = app.buttons["zone-pill"]
        XCTAssertTrue(pill.waitForExistence(timeout: 5), "the session has no zone pill")
        pill.tap()
        XCTAssertTrue(app.staticTexts["zone-sheet-title"].waitForExistence(timeout: 5), "the zone sheet did not open")

        let rows = app.descendants(matching: .any).matching(identifier: "zone-row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "the zone sheet shows no rows")
        XCTAssertEqual(rows.count, 1, "a run at Z2 should show exactly the Z2 heart-rate row")
        let label = rows.firstMatch.label
        XCTAssertTrue(label.contains("Z2") && label.contains("126–139"), "wrong row: \(label)")
    }
}
