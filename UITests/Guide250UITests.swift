import XCTest

/*
 * 2.50 (his pick T13): How this works in two layers — "The basics" (six parts, open) and "Everything else",
 * folded behind one row; Signs in this app shows the signs on Today first and the rest behind one row.
 * Opened straight with the picture switch AMSWS_GUIDE=1 (the guide page without a part opened big).
 */
final class Guide250UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch(_ guide: String = "1") -> XCUIApplication {
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_GUIDE"] = guide
        app.launch()
        return app
    }

    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<40 where !(element.exists && element.isHittable) { app.swipeUp() }
    }

    func testSixBasicsShowAndEverythingElseOpensInPlace() {
        let app = launch()
        let basics = app.descendants(matching: .any)["guide-basics"]
        XCTAssertTrue(basics.waitForExistence(timeout: 15), "no group The basics")
        for id in ["today", "session", "logform", "suggest", "stop", "signs"] {
            XCTAssertTrue(app.descendants(matching: .any)["guide-part-\(id)"].exists, "basics part \(id) missing")
        }
        // A part of Everything else is not there until the row is tapped.
        let body = app.descendants(matching: .any)["guide-part-body"]
        XCTAssertFalse(body.exists, "Everything else is open before the tap")
        let row = app.buttons["guide-everything-else"]
        scrollTo(row, in: app)
        XCTAssertTrue(row.exists, "no Everything else row")
        XCTAssertTrue(row.label.contains("Everything else"), "the row does not say Everything else")
        row.tap()
        scrollTo(body, in: app)
        XCTAssertTrue(body.exists, "Everything else did not open in place")
    }

    func testSignsShowTodayFirstAndTheRestUnfolds() {
        let app = launch()
        let signs = app.descendants(matching: .any)["guide-part-signs"]
        XCTAssertTrue(signs.waitForExistence(timeout: 15), "no Signs in this app")
        let rest = app.buttons["guide-signs-rest"]
        scrollTo(rest, in: app)
        XCTAssertTrue(rest.exists, "no row for the signs on the other pages")
        let sync = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Grey: iCloud is off")).firstMatch
        XCTAssertFalse(sync.exists, "the other signs are open before the tap")
        rest.tap()
        scrollTo(sync, in: app)
        XCTAssertTrue(sync.exists, "the other signs did not unfold")
    }

    func testAPartAskedForOpensItsLayer() {
        let app = launch("connections")
        let viewer = app.descendants(matching: .any)["guideViewer"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 15), "the asked-for part did not open big")
        app.buttons["guideViewerDone"].tap()
        let part = app.descendants(matching: .any)["guide-part-connections"]
        scrollTo(part, in: app)
        XCTAssertTrue(part.exists, "Everything else stayed folded for a part asked for")
    }
}
