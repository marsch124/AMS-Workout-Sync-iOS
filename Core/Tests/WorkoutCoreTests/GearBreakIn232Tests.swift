import XCTest
@testable import WorkoutCore

final class GearBreakIn232Tests: XCTestCase {
    func testNewPairCountsItsFirstThreeRuns() {
        let pair = GearItem(id: "n", name: "Invented", kind: .shoes, since: "2026-11-01")
        let one = [GearSession(day: "2026-11-02", sport: "run", km: 5)]
        XCTAssertEqual(GearBreakIn.nextRun(pair, []), 1)
        XCTAssertEqual(GearBreakIn.nextRun(pair, one), 2)
        XCTAssertNil(GearBreakIn.nextRun(pair, one + one + one))
        let used = GearItem(id: "u", name: "Old", kind: .shoes, since: "2026-11-01", startKm: 300)
        XCTAssertNil(GearBreakIn.nextRun(used, []))
        XCTAssertEqual(GearBreakIn.line(2), "Keep today's run short and easy while they settle in: this is run 2 of 3.")
    }

    func testParagonTask() {
        let shoe = GearItem(id: "s", name: "Invented", kind: .shoes, limitKm: 700)
        XCTAssertEqual(GearLimitNote.paragonTask(shoe, limit: "700"), "Buy new running shoes (Invented passed 700 km)")
    }
}
