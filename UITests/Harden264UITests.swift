import XCTest

/* 2.64: Today says when something could not be written, and the line goes once it is. Invented data. */
final class Harden264UITests: XCTestCase {
    func testNotSavedYetShowsAndGoesOnceWritten() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["AMSWS_FILE"] = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!.path
        for (k, v) in ["AMSWS_HOME": "app", "AMSWS_TODAY": "2026-09-16", "AMSWS_RESET": "1", "AMSWS_FAKE_WEATHER": "1", "AMSWS_SAVE_TROUBLE": "1"] { app.launchEnvironment[k] = v }
        app.launch()
        let card = app.descendants(matching: .any)["save-trouble"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 15), "Today does not say it")
        XCTAssertTrue(card.label.contains("your log"))
        XCTAssertTrue(card.waitForNonExistence(timeout: 40), "written now, and the line stays")
    }
}
