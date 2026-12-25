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

    /// Scrolls the guide down until the element can be tapped.
    /// 25 Dec 2026: `app.swipeUp()` starts in the middle of the screen, on a picture (a tap opens it bigger), and flings.
    /// On GitHub's runner the two fold rows were gone after the swipe that reached the foot of the page, twice
    /// (5e04794, 538f001), while the same code passed here; more swipes (90, e65bbe8) cannot help, the page was at its
    /// foot after 22. So: a slow drag in the page's right margin, where nothing
    /// can be tapped, with a hold at its end so the page does not fly on. If the element still is not there, the
    /// screen's contents go into the log, so the next red run says what was on the screen.
    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.85))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.985, dy: 0.15))
        var drags = 0
        while !(element.exists && element.isHittable), drags < 80 {
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
            drags += 1
        }
        if !element.exists {
            print("GUIDE250-SCREEN-START after \(drags) drags\n\(app.debugDescription)\nGUIDE250-SCREEN-END")
        }
    }

    func testSixBasicsShowAndEverythingElseOpensInPlace() {
        let app = launch()
        let basics = app.descendants(matching: .any)["guide-basics"]
        XCTAssertTrue(basics.waitForExistence(timeout: 15), "no group The basics")
        for id in ["today", "session", "logform", "suggest", "stop", "signs"] {
            XCTAssertTrue(app.descendants(matching: .any)["guide-part-\(id)"].exists, "basics part \(id) missing")
        }
        // A part of Everything else is not there until the row is tapped.
        // The first part of Everything else, right under its row (the guide is lazy: far parts are built only when scrolled to).
        let body = app.descendants(matching: .any)["guide-part-intro"]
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
        // A part near the top of Everything else: the guide is lazy, so a part far down is only built when scrolled to.
        let app = launch("todaydown")
        let viewer = app.descendants(matching: .any)["guideViewer"]
        XCTAssertTrue(viewer.waitForExistence(timeout: 15), "the asked-for part did not open big")
        app.buttons["guideViewerDone"].tap()
        // Wait until the bigger view has gone, or the swipes below move it instead of the guide.
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: viewer)
        waitForExpectations(timeout: 10)
        // Any part of Everything else built on the way down proves the layer is open (the guide is lazy and long:
        // a part is only built near the screen, and big swipes may pass a small row between two looks).
        let basics = ["today", "session", "logform", "suggest", "stop", "signs"].map { "guide-part-\($0)" }
        let restPart = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'guide-part-' AND NOT (identifier IN %@)", basics)).firstMatch
        for _ in 0..<40 where !restPart.exists { app.swipeUp() }
        XCTAssertTrue(restPart.exists, "Everything else stayed folded for a part asked for")
    }
}
