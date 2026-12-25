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
        // 2.57: the session's own page can add, and opens the Photo order page straight away.
        let app = launch(["AMSWS_PHOTO_ORDER"])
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
        XCTAssertFalse(any(app, "log-cancel").exists, "this is the log form, not the session's own page")
        // Remove: a tap on the photo, Remove, and once more; one photo fewer.
        XCTAssertTrue(any(app, "photo-thumb-4").exists, "not four photos to begin with")
        for _ in 0..<8 where !any(app, "photo-thumb-1").isHittable { app.swipeUp(velocity: .slow) }
        any(app, "photo-thumb-1").tap()
        XCTAssertTrue(any(app, "photo-remove").waitForExistence(timeout: 5), "no Remove in the viewer")
        any(app, "photo-remove").tap()
        let sure = app.buttons.matching(NSPredicate(format: "label == 'Remove' AND identifier != 'photo-remove'")).firstMatch
        XCTAssertTrue(sure.waitForExistence(timeout: 5), "Remove did not ask first")
        sure.tap()
        any(app, "photo-viewer-close").tap()
        XCTAssertTrue(any(app, "photo-thumb-3").waitForExistence(timeout: 5), "the other three are gone")
        XCTAssertFalse(any(app, "photo-thumb-4").exists, "the photo was not removed")
    }

    func testTheLandingSpotIsInTheLogFormAndTakesDroppedPhotos() {
        let app = launch(["AMSWS_PHOTO_DROP", "AMSWS_SHOW_BUTTONS"])
        XCTAssertTrue(any(app, "photo-landing").waitForExistence(timeout: 20), "no landing spot on the session's page")
        XCTAssertTrue(any(app, "photo-thumb-2").waitForExistence(timeout: 10), "the two dropped photos were not added")
        for _ in 0..<8 where !any(app, "session-log-details").isHittable { app.swipeDown() }
        any(app, "session-log-details").tap()
        XCTAssertTrue(any(app, "log-cancel").waitForExistence(timeout: 10), "no log form")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "photo-landing").count >= 1, "no landing spot in the log form")
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.lifetime = .keepAlways; add(shot)
    }

    /* 2.57: photos dropped into a NEW extra workout's form are on that extra once it is saved. */
    func testANewExtraKeepsThePhotosDroppedInItsForm() {
        let app = XCUIApplication()
        app.launchEnvironment["AMSWS_FILE"] = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_SHOW_BUTTONS"] = "1"
        app.launchEnvironment["AMSWS_EXTRAFORM"] = "2026-09-15"
        app.launchEnvironment["AMSWS_PHOTO_DROP"] = "1"
        app.launch()
        let minutes = app.textFields["extra-field-duration"]
        XCTAssertTrue(minutes.waitForExistence(timeout: 20), "no form for a new extra")
        minutes.tap(); minutes.typeText("47")
        for _ in 0..<8 where !any(app, "photo-thumb-2").exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(any(app, "photo-thumb-2").waitForExistence(timeout: 10), "the dropped photos are not in the form")
        app.buttons["extra-save"].tap()
        app.buttons["tab-plan"].tap()
        app.buttons["sessions-filter-done"].tap()
        let extra = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sessions-extra-2026-09-15-walk' AND label CONTAINS '47'")).firstMatch
        XCTAssertTrue(extra.waitForExistence(timeout: 5), "the extra was not saved")
        extra.tap()
        XCTAssertTrue(any(app, "photo-thumb-2").waitForExistence(timeout: 5), "the saved extra lost its photos")
        XCTAssertFalse(any(app, "photo-thumb-3").exists, "more photos than were dropped")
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
