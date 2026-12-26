import XCTest

/*
 * 2.58: photos on all devices (two devices' worth through a plain folder that stands for iCloud), the Photos page,
 * the photos of the workout in Log details, a photo dropped on a card. Invented pictures; found by identifier.
 */
final class Photo258UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func start(_ env: [String: String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_FAKE_WEATHER"] = "1"   // no question about the location in the middle of a drag
        app.launchEnvironment.merge(env) { $1 }
        app.launch()
        return app
    }
    private var plan: String { Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!.path }

    func testAPhotoAddedOnTheIPhoneIsOnTheIPadAndOpensItsWorkout() throws {
        let cloud = FileManager.default.temporaryDirectory.appendingPathComponent("cloud258-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: cloud, withIntermediateDirectories: true)
        let phone = start(["AMSWS_FILE": plan, "AMSWS_HOME": "app", "AMSWS_DEVICE": "phone", "AMSWS_FAKE_CLOUD": cloud.path,
                           "AMSWS_PHOTO_DROP": "1", "AMSWS_PLANNED": "run"])
        XCTAssertTrue(any(phone, "photo-thumb-2").waitForExistence(timeout: 30), "the two photos were not added")
        let there = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let list = (try? String(contentsOf: cloud.appendingPathComponent("Sync/photos.json"), encoding: .utf8)) ?? ""
            let pictures = (try? FileManager.default.contentsOfDirectory(atPath: cloud.appendingPathComponent("Photos").path)) ?? []
            return pictures.count == 2 && list.contains("\"added\"")
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [there], timeout: 60), .completed, "the photos did not reach the shared folder")
        phone.terminate()

        // A new device with nothing on it.
        let pad = start(["AMSWS_DEVICE": "ipad", "AMSWS_FAKE_CLOUD": cloud.path, "AMSWS_PHOTO_NONE": "1", "AMSWS_TAB": "progress", "AMSWS_SIDE": "progress"])
        let row = any(pad, "progress-photos")
        XCTAssertTrue(row.waitForExistence(timeout: 40), "no Photos row on Progress")
        for _ in 0..<12 where !row.isHittable { pad.swipeUp() }
        row.tap()
        XCTAssertTrue(any(pad, "photos-tile").waitForExistence(timeout: 40), "the photos did not arrive")
        XCTAssertEqual(pad.buttons.matching(identifier: "photos-tile").count, 2, "not exactly the two photos")
        any(pad, "photos-tile").tap()
        XCTAssertTrue(any(pad, "photo-landing").waitForExistence(timeout: 10), "a tap did not open the workout")
    }

    func testLogDetailsOffersThePhotosOfTheWorkoutAndOneTapAdds() {
        let app = start(["AMSWS_FILE": plan, "AMSWS_PLANNED": "run", "AMSWS_LOGFORM": "1", "AMSWS_WORKOUT_SHOTS": "1", "AMSWS_PHOTO_NONE": "1"])
        let show = any(app, "shots-show")
        XCTAssertTrue(show.waitForExistence(timeout: 30), "nothing offers the photos of this workout")
        for _ in 0..<8 where !show.isHittable { app.swipeUp(velocity: .slow) }
        show.tap()
        XCTAssertTrue(any(app, "shot-3").waitForExistence(timeout: 10), "not the three invented photos")
        any(app, "shot-1").tap()
        XCTAssertTrue(any(app, "photo-thumb-1").waitForExistence(timeout: 15), "one tap did not add it")
        XCTAssertFalse(any(app, "shot-3").exists, "the added photo is still offered")
    }

    func testAPhotoDroppedOnTodaysCardIsAdded() {
        let app = start(["AMSWS_FILE": plan, "AMSWS_HOME": "app", "AMSWS_DRAG_PHOTO": "1", "AMSWS_PHOTO_NONE": "1"])
        let photo = any(app, "debug-drag-photo")
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'today-session'")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 30)); XCTAssertTrue(card.waitForExistence(timeout: 20))
        let before = card.frame.height
        photo.press(forDuration: 1.2, thenDragTo: card, withVelocity: .slow, thenHoldForDuration: 1)
        let said = any(app, "photo-card-words")
        XCTAssertTrue(said.waitForExistence(timeout: 10), "the card said nothing")
        // The photo itself shows on the card without leaving the page: the card grows by a row for it (2.60).
        let grown = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in card.frame.height >= before + 20 }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [grown], timeout: 10), .completed, "the photo does not show on the card")
    }

    /* The iPad's week board: a photo goes onto a workout, and a workout still moves when it is let go over another workout. */
    func testOnTheWeekBoardAPhotoLandsAndAWorkoutStillMoves() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .pad, "the board is on iPad and Mac")
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = start(["AMSWS_FILE": plan, "AMSWS_HOME": "app", "AMSWS_DRAG_PHOTO": "1", "AMSWS_PHOTO_NONE": "1", "AMSWS_SIDE": "plan", "AMSWS_PLANVIEW": "week"])
        let isCard = NSPredicate(format: "identifier BEGINSWITH 'week-card-'")
        func cards(_ day: XCUIElement) -> XCUIElementQuery { day.descendants(matching: .any).matching(isCard) }
        XCTAssertTrue(app.descendants(matching: .any).matching(isCard).firstMatch.waitForExistence(timeout: 30), "no week board")
        // Days of this week from today on that have a workout: only those lift.
        let full = (16...20).map { any(app, "week-day-2026-09-\($0)") }.filter { $0.exists && cards($0).count > 0 }
        XCTAssertGreaterThan(full.count, 1, "not two days with a workout")
        let from = full[full.count - 1], to = full[full.count - 2]
        any(app, "debug-drag-photo").press(forDuration: 1.2, thenDragTo: cards(to).firstMatch, withVelocity: .slow, thenHoldForDuration: 1)
        XCTAssertTrue(any(app, "photo-card-words").waitForExistence(timeout: 10), "the photo did not land")
        let before = cards(to).count
        cards(from).firstMatch.press(forDuration: 1.2, thenDragTo: cards(to).firstMatch, withVelocity: .slow, thenHoldForDuration: 1)
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in cards(to).count != before || app.sheets.count > 0 || app.alerts.count > 0 }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 15), .completed, "a workout let go over another workout did not move")
    }
}
