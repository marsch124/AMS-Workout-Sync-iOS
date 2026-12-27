import XCTest
@testable import WorkoutCore

final class Extra266Tests: XCTestCase {
    /* 2.70: every figure from 1 to 10 once, with the word Log details gives it. */
    func testTheEffortListHasTenFiguresWithTheirWords() {
        XCTAssertEqual(Extras.effortChoices.map(\.figure), (1...10).map(String.init))
        XCTAssertEqual(Extras.effortChoices.first?.words, "1 \u{00B7} Easy")
        XCTAssertEqual(Extras.effortChoices[6].words, "7 \u{00B7} Hard")
        XCTAssertEqual(Extras.effortChoices.last?.words, "10 \u{00B7} All out")
    }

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
