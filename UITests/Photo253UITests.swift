import XCTest

/*
 * 2.53: a session's photos — the Photo order page and the Adjust photo page.
 * Invented pictures (four plain ones are made for the strip by the picture
 * switches); nothing is saved here. Found by identifier only.
 */
final class Photo253UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /* The first planned run of the invented plan, with the switches given. */
    private func launch(_ switches: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_PLANNED"] = "run"
        for name in switches { app.launchEnvironment[name] = "1" }
        app.launch()
        return app
    }

    func testThePhotoOrderPageHasItsRowsHandlesAndCancelAndSave() {
        // The log form (a strip that can add) opens the Photo order page straight away.
        let app = launch(["AMSWS_LOGFORM", "AMSWS_PHOTO_ORDER"])
        XCTAssertTrue(any(app, "photo-order-page").waitForExistence(timeout: 20), "no Photo order page")
        for id in ["photo-order-row-1", "photo-order-row-2", "photo-order-handle-1", "photo-order-handle-2",
                   "photo-order-save", "photo-order-cancel"] {
            XCTAssertTrue(any(app, id).waitForExistence(timeout: 5), "no \(id)")
        }
        // Cancel goes back to the strip, which offers Add photo and Change order beside it.
        any(app, "photo-order-cancel").tap()
        XCTAssertTrue(any(app, "photo-change-order").waitForExistence(timeout: 5), "no Change order on the strip")
        XCTAssertTrue(any(app, "photo-add").exists, "no Add photo on the strip")
        XCTAssertTrue(any(app, "photo-thumb-1").exists, "no first photo on the strip")
    }

    func testTheAdjustPageHasItsFrameTurnsAndCancelAndSave() {
        // The session page opens its first photo, and the viewer opens Adjust photo.
        let app = launch(["AMSWS_PHOTO_ADJUST"])
        XCTAssertTrue(any(app, "photo-adjust-page").waitForExistence(timeout: 20), "no Adjust photo page")
        for id in ["photo-crop-top-left", "photo-crop-top-right", "photo-crop-bottom-left", "photo-crop-bottom-right",
                   "photo-turn-left", "photo-turn-right", "photo-adjust-reset", "photo-adjust-save", "photo-adjust-cancel"] {
            XCTAssertTrue(any(app, id).waitForExistence(timeout: 5), "no \(id)")
        }
        // Nothing done yet, so nothing to reset; one turn and there is.
        XCTAssertFalse(any(app, "photo-adjust-reset").isEnabled, "Reset offered before anything was done")
        any(app, "photo-turn-right").tap()
        XCTAssertTrue(any(app, "photo-adjust-reset").isEnabled, "Reset not offered after a turn")
        // Cancel keeps the photo as it was and goes back to the viewer, with Adjust and Close.
        any(app, "photo-adjust-cancel").tap()
        XCTAssertTrue(any(app, "photo-viewer-close").waitForExistence(timeout: 5), "no Close in the viewer")
        XCTAssertTrue(any(app, "photo-adjust").exists, "no Adjust in the viewer")
    }
}
