import XCTest

/*
 * The four extra notes, with invented data (picture switches; nothing touches the shelf). Found by identifier only.
 */
final class LogExtrasUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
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

    func testTheLogFormRowsShowAndOfferTheSum() {
        let app = launch("AMSWS_LOG_EXTRAS")
        for id in ["brick-bike", "brick-change", "brick-run", "brick-use-sum", "stomach-row", "stomach-fine",
                   "stomach-line", "fuel-notes-open", "niggle-row", "openwater-switch", "openwater-wetsuit", "openwater-temp"] {
            XCTAssertTrue(any(app, id).waitForExistence(timeout: 10), "no \(id)")
        }
        any(app, "niggle-row").tap()
        XCTAssertTrue(any(app, "niggle-place-calf").waitForExistence(timeout: 5), "no place list")
        XCTAssertTrue(any(app, "niggle-meaning").exists, "the page does not say what a niggle is")
        any(app, "niggle-place-calf").tap()
        XCTAssertTrue(any(app, "niggle-side-left").waitForExistence(timeout: 5), "no side choice for a calf")
        XCTAssertTrue(any(app, "niggle-save").exists)
    }

    func testTheDoneBlockAndTheTwoPages() {
        let app = launch("AMSWS_DONE_EXTRAS")
        XCTAssertTrue(any(app, "session-notes-block").waitForExistence(timeout: 10), "no notes block")
        let fuel = launch("AMSWS_FUEL_NOTES")
        XCTAssertTrue(any(fuel, "fuel-notes").waitForExistence(timeout: 10), "no fuel notes page")
        let card = launch("AMSWS_NIGGLES_CARD")
        XCTAssertTrue(any(card, "niggles-card").waitForExistence(timeout: 10), "no niggles card")
    }

    /* 2.83: Note on a done session: write, save, and the words stand in the box; Cancel keeps them. */
    func testANoteIsWrittenOnADoneSession() {
        let app = XCUIApplication()
        app.launchEnvironment["AMSWS_FILE"] = Bundle(for: Self.self).url(forResource: "plan-note", withExtension: "xlsx")!.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_HURTS"] = "1"
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launch()
        let button = any(app, "session-note")
        XCTAssertTrue(button.waitForExistence(timeout: 15), "no Note button")
        for _ in 0..<4 where !button.isHittable { app.swipeUp() }
        button.tap()
        let box = any(app, "session-note-text")
        XCTAssertTrue(box.waitForExistence(timeout: 5), "no note page")
        box.tap()
        box.typeText("Calm sea\nand good company")
        any(app, "session-note-save").tap()
        let words = any(app, "session-note-words")
        XCTAssertTrue(words.waitForExistence(timeout: 10), "the note is not in the box")
        XCTAssertTrue(words.label.contains("Calm sea") && words.label.contains("good company"), words.label)
        button.tap()
        XCTAssertTrue(box.waitForExistence(timeout: 5))
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(words.waitForExistence(timeout: 5))
        // 2.84: one place for what hurts, the box itself.
        XCTAssertFalse(app.staticTexts["Something hurts?"].exists, "the old panel is back")
        any(app, "niggle-row").tap()
        any(app, "niggle-place-foot").tap()
        any(app, "niggle-side-left").tap()
        any(app, "niggle-save").tap()
        let ache = any(app, "session-ache-words")
        XCTAssertTrue(ache.waitForExistence(timeout: 5), "the ache is not in the box")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "ache"; shot.lifetime = .keepAlways; add(shot)
        XCTAssertEqual(ache.label, "Ache or pain: left foot")
    }
}
