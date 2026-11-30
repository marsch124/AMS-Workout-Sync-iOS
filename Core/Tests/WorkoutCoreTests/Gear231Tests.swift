import XCTest
@testable import WorkoutCore

final class Gear231Tests: XCTestCase {
    func testTwoPairsSplitTheRuns() {
        var easy = GearItem(id: "e", name: "Easy pair", kind: .shoes, since: "2026-11-01"); easy.role = .easy
        var fast = GearItem(id: "f", name: "Fast pair", kind: .shoes); fast.role = .fast
        let both = GearSet.using("f", from: "2026-11-01", in: [easy, fast])
        XCTAssertTrue(both.allSatisfy(\.inUse), "a fast pair must not put the easy pair aside")
        let runs = GearAssign.fill([GearSession(day: "2026-11-03", sport: "run", km: 10),
                                    GearSession(day: "2026-11-04", sport: "run", km: 8, hard: true),
                                    GearSession(day: "2026-11-05", sport: "run", km: 5, gearId: "f")], items: both)
        XCTAssertEqual(runs.map(\.gearId), ["e", "f", "f"])
        XCTAssertEqual(both[0].count(runs).km, 10)
        XCTAssertEqual(both[1].count(runs).km, 13)
    }

    func testLifeLineAndNiggleLink() {
        var shoe = GearItem(id: "s", name: "Invented", kind: .shoes, since: "2026-01-01", startKm: 0)
        shoe.price = 1000
        let runs = [GearSession(day: "2026-02-01", sport: "run", km: 500)]
        let stats = GearStats.make(shoe, runs, today: "2026-12-31")
        XCTAssertEqual(stats.lifeLine(.shoes), "500 km \u{00B7} 1 run \u{00B7} 12 months \u{00B7} 2.00 kr per km")
        let links = GearNiggle.links([(place: "Left calf", since: "2026-01-10")], items: [shoe])
        XCTAssertEqual(links.map(\.days), [9])
        XCTAssertEqual(GearNiggle.words(links[0]), "Started 9 days after you began Invented.")
        XCTAssertTrue(GearNiggle.links([(place: "Knee", since: "2026-03-01")], items: [shoe]).isEmpty)
    }
}
