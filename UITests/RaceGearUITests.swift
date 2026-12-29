import XCTest

/*
 * Round 28: the Race page and Shoes and bikes, with invented sample data
 * (AMSWS_RACE_PAGE / AMSWS_GEAR_PAGE). Found by identifier only.
 */
final class RaceGearUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /* The race page is longer since 2.18 (the forecast and age-group cards sit above the leg tiles), and the screen shows only
       part of it: scroll until the element is on screen (down the page first, then back up).
       Repair of 24 Dec 2026 (the test failed the same way on 2.52 and 2.53, "no tile for bike", with the tile on the page):
       - "on screen" is read from the element's frame, not from isHittable. This page is laid over Today by its picture
         switch, and for some places on it isHittable answers false for a tile that is plainly there (measured: Bike at
         y 343 of 874, not hittable; at y 698, hittable).
       - the steps are slow drags of a fifth of the screen with no flick. A flick moved the page by 350 points and more,
         and the tiles stand in a lazy grid: a row that has left the screen is not in the screen tree. */
    private func onScreen(_ app: XCUIApplication, _ el: XCUIElement) -> Bool {
        guard el.exists else { return false }
        let screen = app.windows.firstMatch.frame
        return el.frame.midY > screen.minY + 110 && el.frame.midY < screen.maxY - 50
    }

    private func reveal(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let el = any(app, id)
        func drag(from: CGFloat, to: CGFloat) {
            let a = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
            let b = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to))
            a.press(forDuration: 0.05, thenDragTo: b, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        var n = 0
        while !onScreen(app, el) && n < 30 {
            if el.exists && el.frame.midY < 110 { break }      // it is above: no need to go further down the page
            drag(from: 0.6, to: 0.4); n += 1
        }
        n = 0
        while !onScreen(app, el) && n < 30 { drag(from: 0.4, to: 0.6); n += 1 }
        return el
    }

    private func launch(_ switchName: String) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment[switchName] = "1"
        app.launch()
        return app
    }

    /* 2.80: one table of times, and a row with a page behind it for food and kit. */
    func testTheRacePageShowsTheCountdownTheTimesTheFoodAndTheKit() {
        let app = launch("AMSWS_RACE_PAGE")
        XCTAssertTrue(any(app, "race-page").waitForExistence(timeout: 15), "the race page did not open")
        XCTAssertTrue(any(app, "race-countdown").exists)
        for leg in ["swim", "t1", "bike", "t2", "run"] { XCTAssertTrue(any(app, "race-leg-" + leg).label.contains("yours"), "no row for \(leg)") }
        XCTAssertTrue(any(app, "race-leg-swim").label.contains("40m"), "his own time is not in the row: \(any(app, "race-leg-swim").label)")
        XCTAssertTrue(any(app, "race-finish").label.replacingOccurrences(of: "\u{00A0}", with: " ").contains("6h 07m"), "finish said \(any(app, "race-finish").label)")

        // Food and drink has its own page.
        reveal(app, "race-food-open").tap()
        XCTAssertTrue(any(app, "race-fuel-row-0").waitForExistence(timeout: 5))
        XCTAssertTrue(any(app, "race-fuel-sum-bike").label.contains("an hour"))
        any(app, "race-fuel-add").tap()
        XCTAssertTrue(any(app, "race-fuel-row-cancel").waitForExistence(timeout: 5), "no Cancel")
        any(app, "race-fuel-what").tap(); any(app, "race-fuel-what").typeText("Cola")
        any(app, "race-fuel-row-save").tap()
        XCTAssertTrue(app.staticTexts["Cola"].waitForExistence(timeout: 5) || app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Cola'")).firstMatch.exists, "the new row is not there")
        app.navigationBars.buttons.firstMatch.tap()

        // Ticking a kit item changes the count in the title.
        reveal(app, "race-kit-open").tap()
        XCTAssertTrue(app.navigationBars["Kit, 8 of 21 packed"].waitForExistence(timeout: 5))
        any(app, "race-check-2").tap()
        XCTAssertTrue(app.navigationBars["Kit, 9 of 21 packed"].waitForExistence(timeout: 5), "the tick did not change the count")

        // Untick all asks first; a tap beside the question keeps the ticks.
        reveal(app, "race-untick-all").tap()
        let question = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'packed items?'")).firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 5), "no question")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.3)).tap()
        XCTAssertTrue(question.waitForNonExistence(timeout: 5), "the question did not close")
        XCTAssertTrue(app.navigationBars["Kit, 9 of 21 packed"].exists, "keeping them should leave the ticks")
        app.navigationBars.buttons.firstMatch.tap()

        // The times page has Cancel and Save.
        reveal(app, "race-edit-pacing").tap()
        XCTAssertTrue(any(app, "race-pacing-swim").waitForExistence(timeout: 5))
        XCTAssertTrue(any(app, "race-pacing-save").exists)
        any(app, "race-pacing-cancel").tap()
        XCTAssertTrue(any(app, "race-countdown").waitForExistence(timeout: 5))
    }

    func testTheGearPageShowsTilesAndAddHasCancelAndSave() {
        let app = launch("AMSWS_GEAR_PAGE")
        XCTAssertTrue(any(app, "gear-page").waitForExistence(timeout: 15), "the gear page did not open")
        XCTAssertTrue(any(app, "gear-tile-0").waitForExistence(timeout: 5))
        any(app, "gear-add").tap()
        XCTAssertTrue(any(app, "gear-save").waitForExistence(timeout: 5))
        XCTAssertTrue(any(app, "gear-cancel").exists)
        any(app, "gear-cancel").tap()
        XCTAssertTrue(any(app, "gear-tile-0").waitForExistence(timeout: 5))
    }

    /* 2.29: a tap on a slim card opens the item's own page with its numbers and Change. */
    func testACardOpensItsOwnPage() {
        let app = launch("AMSWS_GEAR_PAGE")
        XCTAssertTrue(any(app, "gear-tile-0").waitForExistence(timeout: 15))
        any(app, "gear-tile-0").tap()
        XCTAssertTrue(any(app, "gear-detail").waitForExistence(timeout: 5), "the card did not open its page")
        XCTAssertTrue(any(app, "gear-stats").exists, "no statistics on its page")
        XCTAssertTrue(reveal(app, "gear-detail-edit").exists, "no Change on its page")
    }
}

/* 2.31: the run's log page offers the shoes; a pick is kept. */
final class GearPick231UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testTheLogPageOffersTheShoes() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_PLANNED"] = "run"
        app.launchEnvironment["AMSWS_LOGFORM"] = "1"
        app.launchEnvironment["AMSWS_GEAR_PAGE"] = "1"
        app.launch()
        let value = app.staticTexts["gear-row-value"]
        var n = 0
        // The bar with Save covers the foot of the page, and a row under it still counts as hittable: scroll until it is clear above Save.
        let save = app.buttons["log-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "the log page did not open")
        while !(value.exists && value.isHittable && value.frame.maxY < save.frame.minY - 40) && n < 8 { app.swipeUp(); n += 1 }
        XCTAssertTrue(value.waitForExistence(timeout: 10), "no Shoes row on the run's log page")
        XCTAssertLessThan(value.frame.maxY, save.frame.minY, "the Shoes row stays under the Save bar")
        XCTAssertTrue(value.label.contains("chosen for you"), "the row said \(value.label)")
        app.buttons["gear-row"].tap()
        app.buttons["Red racers"].tap()
        XCTAssertTrue(app.staticTexts["gear-row-value"].label.hasPrefix("Red racers"), "the pick did not show")
    }
}
