import XCTest

/* 2.32: a new pair puts "New shoes · 1 of 3" on today's run card; a tap shows the words. */
final class BreakIn232UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testTodaysRunShowsTheNewShoesPill() {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TAB"] = "today"
        app.launchEnvironment["AMSWS_BREAKIN"] = "1"
        app.launch()
        let pill = app.descendants(matching: .any).matching(identifier: "breakin-pill").firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 15), "no New shoes pill on today's run")
        XCTAssertTrue(pill.label.contains("1 of 3"), "the pill said \(pill.label)")
        pill.tap()
        let words = app.descendants(matching: .any).matching(identifier: "breakin-words").firstMatch
        XCTAssertTrue(words.waitForExistence(timeout: 5), "a tap did not show the words")
        XCTAssertTrue(words.label.contains("Red racers are new"), "the words were \(words.label)")
    }
}
