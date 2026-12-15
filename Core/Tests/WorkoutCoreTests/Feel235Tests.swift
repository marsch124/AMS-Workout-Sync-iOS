import XCTest
@testable import WorkoutCore

/* 2.35: Unwell, the sixth answer to "How do you feel?". */
final class Feel235Tests: XCTestCase {
    func testUnwellIsASixthAnswerAndTheNeighboursStillGetOneOfFive() {
        XCTAssertEqual(Feel.allCases.map(\.word), ["Not well", "Bad", "Tired", "OK", "Good", "Great"])   // 2.50 (T10): was "Unwell"
        XCTAssertEqual(Feel.moods.count, 5)
        XCTAssertEqual(Feel.unwell.rawValue, 0)
        XCTAssertEqual(Feel.good.rawValue, 4, "the five keep their numbers: older answers read as before")

        var log = FeelLog()
        log.set(.unwell, on: "2026-12-07")
        XCTAssertEqual(log.answer(on: "2026-12-07"), .unwell)
        XCTAssertFalse(log.asks(on: "2026-12-07"), "Unwell is an answer: the question is not put again")

        // The other apps know five answers: Unwell is handed on as Bad (1), never as 0.
        let out = NeighbourRules.writingFeel(notes: nil, own: .unwell, today: "2026-12-07")
        XCTAssertEqual(out?.feel?.value, 1)
        // And a 0 in the notes is not one of their answers: nothing is taken over.
        let odd = NeighbourNotes(feel: NeighbourFeel(day: "2026-12-07", value: 0, at: nil, from: "morning"))
        XCTAssertNil(NeighbourRules.takeOverFeel(notes: odd, ownAnswerToday: nil, today: "2026-12-07"))
    }
}
