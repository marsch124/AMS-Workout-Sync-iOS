import XCTest
@testable import WorkoutCore

/* 2.55: no second day count beside the way back's own "day 3 of 7". */
final class Welcome255Tests: XCTestCase {
    func testNoDayNumberOnAWayBack() {
        var r = Return253(lastBefore: "2026-12-16", firstBack: nil, gapDays: 8, gapTo: "2026-12-24")
        XCTAssertEqual(BackPlan253.welcome(r, today: "2026-12-25", onWayBack: true), "Welcome back. Last session: Wed 16 Dec.")
        XCTAssertEqual(BackPlan253.welcome(r, today: "2026-12-25"), "Welcome back. Last session: Wed 16 Dec. Today is day 1.")
        r.firstBack = "2026-12-25"
        XCTAssertEqual(BackPlan253.welcome(r, today: "2026-12-25", onWayBack: true), "Welcome back. First session in 9 days: done today.")
        XCTAssertEqual(BackPlan253.welcome(r, today: "2026-12-26", onWayBack: true), "Welcome back. Your first session in 9 days was on Fri 25 Dec.")
    }
}
