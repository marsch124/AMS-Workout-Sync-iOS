import XCTest
@testable import WorkoutCore

/* 2.36: the faces stay on Today after the answer, as one slim row. */
final class Feel236Tests: XCTestCase {
    func testTheFacesStayAfterTheAnswerSmallAndNeverForANeighboursAnswer() {
        func look(_ answered: Bool, theirs: Bool = false, waiting: Bool = false, noting: Bool = false) -> MorningQuestion {
            MorningQuestion.look(answered: answered, answerFromNeighbour: theirs, neighbourWaiting: waiting, noting: noting)
        }
        // The morning, nothing answered: the whole card.
        XCTAssertEqual(look(false), .full)
        // A face was tapped and "Anything to add?" is open: still the whole card.
        XCTAssertEqual(look(true, noting: true), .full)
        // Saved or skipped: the faces stay, small. Before 2.36 they went away here.
        XCTAssertEqual(look(true), .slim)
        // Magic Morning or Workout Companion answered: their line stands, no faces.
        XCTAssertEqual(look(true, theirs: true), .hidden)
        XCTAssertEqual(look(false, waiting: true), .hidden)

        // His own answer is written into the shared notes too ("training"), and a note of today
        // reads as waiting. That must not hide the faces he just answered with.
        let own = NeighbourRules.writingFeel(notes: nil, own: .good, today: "2026-12-07")
        let waiting = NeighbourRules.takeOverFeel(notes: own, ownAnswerToday: nil, today: "2026-12-07") != nil
        XCTAssertTrue(waiting, "his own note of today reads as a note of today")
        XCTAssertEqual(look(true, waiting: waiting), .slim)
    }
}
