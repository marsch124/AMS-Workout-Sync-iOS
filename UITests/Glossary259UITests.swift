import XCTest

/*
 * 2.59: Settings › Glossary. The row opens the page; a search narrows the terms; a category chip
 * filters; a search with no hit says so. Found by identifier. Same invented fixture as the other tests.
 */
final class Glossary259UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testTheRowOpensTheGlossaryAndSearchFindsATerm() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_TAB"] = "settings"
        app.launch()

        let row = any(app, "settings-glossary")
        XCTAssertTrue(any(app, "settings-title").waitForExistence(timeout: 15), "Settings did not open")
        var swipes = 0
        while !(row.exists && row.isHittable) && swipes < 30 { app.swipeUp(); swipes += 1 }
        XCTAssertTrue(row.exists && row.isHittable, "no Glossary row in Settings")
        row.tap()

        let count = any(app, "glossary-count")
        XCTAssertTrue(count.waitForExistence(timeout: 10), "the glossary did not open")
        XCTAssertEqual(count.label, "450 terms")

        let field = any(app, "glossary-search")
        field.tap()
        field.typeText("did not finish")
        XCTAssertTrue(any(app, "glossary-term-DNF").waitForExistence(timeout: 5), "DNF was not found")
        XCTAssertNotEqual(count.label, "450 terms")

        any(app, "glossary-clear").tap()
        any(app, "glossary-chip-Swim").tap()
        XCTAssertEqual(count.label, "48 of 450 terms")

        field.tap()
        field.typeText("zzzz")
        XCTAssertEqual(count.label, "No term fits")
        any(app, "glossary-all-again").tap()
        XCTAssertEqual(count.label, "No term fits", "zzzz fits nowhere, in any category")
        any(app, "glossary-clear").tap()
        XCTAssertEqual(count.label, "450 terms")
    }
}
