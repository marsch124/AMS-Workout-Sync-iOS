import XCTest
@testable import WorkoutCore

final class GearStats229Tests: XCTestCase {
    func testNumbersOnItsPage() {
        var shoe = GearItem(id: "s", name: "Invented", kind: .shoes, since: "2026-11-02", startKm: 100)
        shoe.price = 1000
        let runs = [GearSession(day: "2026-11-03", sport: "run", km: 10),
                    GearSession(day: "2026-11-10", sport: "run", km: 20),
                    GearSession(day: "2026-11-12", sport: "run", km: nil),
                    GearSession(day: "2026-11-12", sport: "bike", km: 50),
                    GearSession(day: "2026-10-30", sport: "run", km: 8)]
        let s = GearStats.make(shoe, runs, today: "2026-11-15")
        XCTAssertEqual(s.totalKm, 130)
        XCTAssertEqual(s.sessions, 3)
        XCTAssertEqual(s.perSession, 15)
        XCTAssertEqual(s.longest, 20)
        XCTAssertEqual(s.perWeek, 15)          // 30 km over 14 days
        XCTAssertEqual(s.lastDay, "2026-11-12")
        XCTAssertEqual(s.months.map(\.0), ["2026-06", "2026-07", "2026-08", "2026-09", "2026-10", "2026-11"])
        XCTAssertEqual(s.months.last?.1, 30)
        XCTAssertEqual(s.costPerKm!, 1000.0 / 130, accuracy: 0.001)
        XCTAssertEqual(GearStats.ago("2026-11-12", today: "2026-11-15"), "3 days ago")
    }

    func testOldItemsStillRead() throws {
        let old = #"{"id":"a","name":"Old","kind":"bike","periods":[],"startKm":5,"retired":false}"#
        let item = try JSONDecoder().decode(GearItem.self, from: Data(old.utf8))
        XCTAssertEqual(item.model, ""); XCTAssertNil(item.price); XCTAssertNil(item.boughtOn)
    }
}
