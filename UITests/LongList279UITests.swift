import XCTest

/* 2.79: the Sessions list makes only the cards on screen. A whole (invented) year: far down a long list, a short one still shows its rows. */
final class LongList279UITests: XCTestCase {
    func testAShortListShowsItsRowsAfterALongOne() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["AMSWS_FILE": Bundle(for: Self.self).path(forResource: "plan-year", ofType: "xlsx") ?? #filePath.replacingOccurrences(of: "LongList279UITests.swift", with: "Fixtures/plan-year.xlsx"),
                                 "AMSWS_HOME": "app", "AMSWS_TODAY": "2026-12-29", "AMSWS_RESET": "1", "AMSWS_TAB": "plan"]
        app.launch()
        let all = app.buttons["sessions-filter-all"], missed = app.buttons["sessions-filter-missed"]
        XCTAssertTrue(all.waitForExistence(timeout: 15))
        all.tap()
        let list = app.scrollViews.firstMatch
        for _ in 0..<12 { list.swipeUp(velocity: .fast) }
        XCTAssertFalse(app.staticTexts["sessions-title"].isHittable, "the list did not scroll")
        missed.tap()
        // No blank page: a card can be tapped without touching the list first.
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'sessions-session-'"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "the short list is blank")
        XCTAssertTrue(rows.allElementsBoundByIndex.contains { $0.isHittable }, "no card of the short list is on the screen")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
        // And back up from far down: the list still stands under the four words.
        all.tap()
        for _ in 0..<4 { list.swipeUp(velocity: .fast) }
        for _ in 0..<4 { list.swipeDown(velocity: .fast) }
        XCTAssertTrue(rows.allElementsBoundByIndex.contains { $0.isHittable }, "blank after scrolling up again")
    }
}
