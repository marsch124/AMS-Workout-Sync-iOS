import XCTest
@testable import WorkoutCore

/* 2.50, T3 + T15: At a glance is part of Progress; on iPad and Mac Sessions is the List view of the one Plan page. */
final class Links250Tests: XCTestCase {
    func testGlanceOpensProgressEverywhere() {
        XCTAssertEqual(SystemLink.page(host: "glance"), "glance")
        XCTAssertEqual(SystemLink.page(host: "Glance"), "glance")
        XCTAssertEqual(SystemLink.landing(page: "glance", wide: false), SystemLink.Landing(page: "progress"))
        XCTAssertEqual(SystemLink.landing(page: "glance", wide: true, rememberedPlanView: "month"), SystemLink.Landing(page: "progress"))
    }

    func testEveryOtherPageLinkIsUnchanged() {
        for name in ["body", "progress", "settings"] {
            XCTAssertEqual(SystemLink.page(host: name), name)
            XCTAssertEqual(SystemLink.landing(page: name, wide: false), SystemLink.Landing(page: name))
            XCTAssertEqual(SystemLink.landing(page: name, wide: true, rememberedPlanView: "list"), SystemLink.Landing(page: name))
        }
        XCTAssertNil(SystemLink.page(host: "today"))     // Today and a session keep their own links
        XCTAssertNil(SystemLink.page(host: "session"))
        XCTAssertNil(SystemLink.page(host: "nowhere"))
    }

    func testSessionsAndPlanOnTheIPhoneOpenTheSessionsTab() {
        // The iPhone's Sessions tab is named "plan" there, as before; it has no views to choose.
        XCTAssertEqual(SystemLink.landing(page: "sessions", wide: false), SystemLink.Landing(page: "plan"))
        XCTAssertEqual(SystemLink.landing(page: "plan", wide: false, rememberedPlanView: "year"), SystemLink.Landing(page: "plan"))
    }

    func testSessionsAndPlanOnTheWideLook() {
        XCTAssertEqual(SystemLink.landing(page: "sessions", wide: true, rememberedPlanView: "month"),
                       SystemLink.Landing(page: "plan", planView: "list"))
        XCTAssertEqual(SystemLink.landing(page: "plan", wide: true, rememberedPlanView: "month"),
                       SystemLink.Landing(page: "plan", planView: "month"))
        XCTAssertEqual(SystemLink.landing(page: "plan", wide: true, rememberedPlanView: "year"),
                       SystemLink.Landing(page: "plan", planView: "year"))
        XCTAssertEqual(SystemLink.landing(page: "plan", wide: true, rememberedPlanView: "week"),
                       SystemLink.Landing(page: "plan", planView: "week"))
        // List was remembered, or nothing sensible: the plan link shows the Week.
        XCTAssertEqual(SystemLink.landing(page: "plan", wide: true, rememberedPlanView: "list"),
                       SystemLink.Landing(page: "plan", planView: "week"))
        XCTAssertEqual(SystemLink.landing(page: "plan", wide: true, rememberedPlanView: ""),
                       SystemLink.Landing(page: "plan", planView: "week"))
    }

    func testTheKeysListNamesTheSixRows() {
        XCTAssertEqual(KeyGuide.rows.first?.keys, "\u{2318}1 \u{2026} \u{2318}6")
        XCTAssertTrue(KeyGuide.rows.first?.action.hasPrefix("Open Today, Sessions, Body, Coach, Progress, Settings") ?? false)
        XCTAssertEqual(SideKeyHint.label(row: 5), "\u{2318}6")
    }
}
