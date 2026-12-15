import XCTest

/* 2.26: on the iPad, holding ⌘ shows each side-list row's key (⌘1 … ⌘6 since 2.50: six rows); let go and it is gone. Found by identifier only. */
final class SideKeys226UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testHoldingCommandShowsTheRowKeys() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("The side list is on iPad and Mac only.") }
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launch()
        let today = app.buttons["side-today"], settings = app.buttons["side-settings"]
        XCTAssertTrue(today.waitForExistence(timeout: 15))
        XCTAssertEqual(today.value as? String ?? "", "")
        var held: (String, String) = ("", "")
        XCUIElement.perform(withKeyModifiers: .command) {
            // ⌘1 while held: opens Today (where it already is) and makes sure the app has seen ⌘ go down.
            app.typeKey("1", modifierFlags: [])
            Thread.sleep(forTimeInterval: 1)
            held = (today.value as? String ?? "", settings.value as? String ?? "")
            let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "command-held"; shot.lifetime = .keepAlways; add(shot)
        }
        XCTAssertEqual(held.0, "\u{2318}1")
        XCTAssertEqual(held.1, "\u{2318}6")
        // Let go: gone. A key without ⌘ also clears it, in case the release itself never arrived.
        app.typeKey(XCUIKeyboardKey.rightArrow, modifierFlags: [])
        Thread.sleep(forTimeInterval: 1)
        XCTAssertEqual(today.value as? String ?? "", "")
    }
}
