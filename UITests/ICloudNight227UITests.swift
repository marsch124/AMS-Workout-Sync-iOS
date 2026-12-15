import XCTest

/* 2.27: the iCloud page, opened by day, turns to night with the device (it stayed light before). Found by identifier. */
final class ICloudNight227UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { XCUIDevice.shared.appearance = .light }

    func testICloudPageFollowsTheNightLook() {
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
        Thread.sleep(forTimeInterval: 2)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "icloud-night"; shot.lifetime = .keepAlways; add(shot)
        XCTAssertLessThan(brightness(app), 0.3, "at night the page is dark")
        XCUIDevice.shared.appearance = .light
        Thread.sleep(forTimeInterval: 2)
        XCTAssertGreaterThan(brightness(app), 0.8, "and light again by day")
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
