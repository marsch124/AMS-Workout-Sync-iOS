import XCTest

/*
 * 2.56: Not well asks only which days. The page, a plain Save (sick from today, no last day yet),
 * the coral card on Today, I am back, and the card is gone. Invented plan; found by identifier only.
 */
final class Sick256UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testNotWellSaveCardIAmBack() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment = ["AMSWS_FILE": plan.path, "AMSWS_HOME": "app", "AMSWS_TODAY": "2026-09-16", "AMSWS_RESET": "1"]
        app.launch()

        let notWell = app.buttons["not-well"]
        XCTAssertTrue(notWell.waitForExistence(timeout: 15), "no Not well button beside the title")
        XCTAssertFalse(any(app, "sick-card").exists, "a sick card with nothing saved")
        notWell.tap()

        // The page: six day buttons, nothing about what is wrong.
        let save = app.buttons["sick-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "the Not well page did not open")
        for id in ["sick-first-today", "sick-first-yesterday", "sick-first-pick", "sick-last-today", "sick-last-open", "sick-last-pick"] {
            XCTAssertTrue(app.buttons[id].exists, id)
        }
        XCTAssertTrue(app.buttons["sick-first-today"].isSelected, "Today is not chosen first under First sick day")
        XCTAssertTrue(app.buttons["sick-last-open"].isSelected, "I don't know yet is not chosen first under Last sick day")
        XCTAssertEqual(save.label, "Save: sick from today")
        XCTAssertFalse(app.buttons["sick-save-bar"].exists, "two Save buttons on one page")
        XCTAssertTrue(app.buttons["sick-cancel"].exists, "no Cancel in the bar")
        for gone in ["stop-sign", "ill-button", "not-well-rest"] { XCTAssertFalse(app.buttons[gone].exists, gone + " is back") }
        app.buttons["sick-last-today"].tap()
        XCTAssertEqual(save.label, "Save: sick today")
        app.buttons["sick-last-open"].tap()
        keep(app, "page")
        save.tap()

        // Today: the coral card, and no second Not well door beside it.
        let card = any(app, "sick-card")
        XCTAssertTrue(card.waitForExistence(timeout: 5), "no sick card after Save")
        XCTAssertEqual(any(app, "sick-card-title").label, "Sick since Wed 16 Sep")
        XCTAssertTrue(any(app, "sick-card-line").label.hasPrefix("Day 1."))
        XCTAssertFalse(app.buttons["not-well"].exists, "two doors: Not well beside Change days")
        XCTAssertTrue(app.buttons["sick-change"].exists, "no Change days")
        XCTAssertFalse(app.buttons["today-done-2026-09-16-run"].exists, "a sick day still offers Done")
        keep(app, "card")

        // Change days opens the same page, filled in.
        app.buttons["sick-change"].tap()
        XCTAssertTrue(app.buttons["sick-cancel"].waitForExistence(timeout: 5), "Change days did not open the page")
        XCTAssertTrue(app.buttons["sick-last-open"].isSelected)
        app.buttons["sick-cancel"].tap()

        let back = app.buttons["sick-back"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertFalse(card.waitForExistence(timeout: 2), "the sick card stayed after I am back")
        XCTAssertTrue(any(app, "sick-welcome-back").waitForExistence(timeout: 5), "no Welcome back line")
        XCTAssertTrue(app.buttons["not-well"].exists, "Not well did not come back")
        XCTAssertTrue(app.buttons["today-done-2026-09-16-run"].waitForExistence(timeout: 5), "today is not a training day again")
    }

    private func keep(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name; a.lifetime = .keepAlways
        add(a)
    }
}
