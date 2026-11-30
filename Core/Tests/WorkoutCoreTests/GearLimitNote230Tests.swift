import XCTest
@testable import WorkoutCore

final class GearLimitNote230Tests: XCTestCase {
    func testNoteComesAndWaits() {
        let shoe = GearItem(id: "s", name: "Invented", kind: .shoes, since: "2026-11-01", startKm: 690, limitKm: 700)
        var aside = shoe; aside.id = "a"; aside.periods = []
        let runs = [GearSession(day: "2026-11-03", sport: "run", km: 22)]
        XCTAssertEqual(GearLimitNote.due([shoe, aside], runs, remindAt: { _ in nil }).map(\.0.id), ["s"])
        XCTAssertTrue(GearLimitNote.due([shoe], runs, remindAt: { _ in 800 }).isEmpty)
        XCTAssertEqual(GearLimitNote.due([shoe], runs, remindAt: { _ in 700 }).count, 1)
        XCTAssertEqual(GearLimitNote.remindAt(712), 800)
        XCTAssertEqual(GearLimitNote.line(shoe, km: 712), "Now at 712 km. Time to think about a new pair.")
    }
}
