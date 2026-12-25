import XCTest

/* 2.27: the iCloud page, opened by day, turns to night with the device (it stayed light before). Found by identifier. */
final class ICloudNight227UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { XCUIDevice.shared.appearance = .light }

    func testICloudPageFollowsTheNightLook() throws {
        XCUIDevice.shared.appearance = .light
        let app = XCUIApplication()
        let plan = Bundle(for: Self.self).url(forResource: "plan", withExtension: "xlsx")!
        app.launchEnvironment["AMSWS_FILE"] = plan.path
        app.launchEnvironment["AMSWS_HOME"] = "app"
        app.launchEnvironment["AMSWS_TODAY"] = "2026-09-16"
        app.launchEnvironment["AMSWS_RESET"] = "1"
        app.launchEnvironment["AMSWS_TAB"] = "settings"
        app.launch()
        // 2.50: the iCloud row sits behind the "Your plan is safe" row.
        let safe = app.descendants(matching: .any)["settings-plan-safe"]
        XCTAssertTrue(safe.waitForExistence(timeout: 15))
        safe.tap()
        let row = app.descendants(matching: .any)["settings-icloud"]
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["icloud-title"].waitForExistence(timeout: 10))
        XCTAssertGreaterThan(brightness(app), 0.8, "by day the page is light")
        XCUIDevice.shared.appearance = .dark
        // Repair of 24 Dec 2026: the simulator itself needs longer than two seconds to change its look on a busy Mac
        // (in the failed run the status bar and the tab bar were still light too). Wait for it, up to 20 seconds.
        settle(app) { $0 < 0.3 }
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "icloud-night"; shot.lifetime = .keepAlways; add(shot)
        // 25 Dec 2026: a freshly made simulator can refuse the night look altogether (it says "dark", and every
        // app, Apple's own too, stays light until it is restarted). Seen here and on GitHub's runner with the very
        // same figure. Then this test can say nothing about the app: Apple's Settings is asked, and if that is
        // light too the test is skipped with these words instead of blaming the page.
        if brightness(app) >= 0.3 {
            let apple = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
            apple.launch()
            Thread.sleep(forTimeInterval: 3)
            let appleIsLight = brightness(apple) > 0.5
            apple.terminate()
            XCUIDevice.shared.appearance = .light
            if appleIsLight { throw XCTSkip("this simulator did not turn to night at all (Apple's Settings stayed light too)") }
            app.activate()
            XCUIDevice.shared.appearance = .dark
            settle(app) { $0 < 0.3 }
        }
        XCTAssertLessThan(brightness(app), 0.3, "at night the page is dark")
        XCUIDevice.shared.appearance = .light
        settle(app) { $0 > 0.8 }
        XCTAssertGreaterThan(brightness(app), 0.8, "and light again by day")
    }

    /* Gives the look up to 20 seconds to arrive; the assertion after it still decides. */
    private func settle(_ app: XCUIApplication, _ arrived: (CGFloat) -> Bool) {
        Thread.sleep(forTimeInterval: 2)
        var waited = 2.0
        while !arrived(brightness(app)) && waited < 20 { Thread.sleep(forTimeInterval: 1); waited += 1 }
    }

    /* The page's background, sampled low on the screen, left edge (no words there). */
    private func brightness(_ app: XCUIApplication) -> CGFloat {
        let image = app.screenshot().image
        guard let cg = image.cgImage else { return -1 }
        let x = 4, y = Int(Double(cg.height) * 0.7)
        guard let data = cg.dataProvider?.data, let p = CFDataGetBytePtr(data) else { return -1 }
        let i = y * cg.bytesPerRow + x * (cg.bitsPerPixel / 8)
        return (CGFloat(p[i]) + CGFloat(p[i + 1]) + CGFloat(p[i + 2])) / (3 * 255)
    }
}
