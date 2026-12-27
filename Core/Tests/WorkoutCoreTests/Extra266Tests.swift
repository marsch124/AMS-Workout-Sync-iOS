import XCTest
@testable import WorkoutCore

final class Extra266Tests: XCTestCase {
    /* 2.66 (his ask): three kinds are no longer offered, but a saved one is still read and can be corrected. */
    func testBreathingWalkAndSkiAreNotOfferedButStillKnown() {
        XCTAssertEqual(Extras.offered().map(\.id),
                       ["swim", "bike", "run", "mobility", "strength", "rowing", "yoga", "meditation", "hike", "other"])
        XCTAssertTrue(Extras.offered().contains { $0.id == Extras.firstChoice })
        for id in ["breathing", "walk", "ski"] {
            XCTAssertEqual(Extras.activity(id).id, id)
            XCTAssertTrue(Extras.offered(keeping: [id]).contains { $0.id == id })
        }
    }
}
