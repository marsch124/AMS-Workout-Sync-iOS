import XCTest
@testable import WorkoutCore

final class CoachChange239Tests: XCTestCase {
    func testBlockIsSplitParsedAndJudged() throws {
        let f = Fixture.standard()
        let today = Fixture.day(1, 0)
        let input = f.input(today)
        let ride = f.id(1, "Long ride, even pace")
        let answer = "Shorten Sunday.\n<plan-change>{\"headline\":\"Sun ride 100 → 70 min\",\"moves\":[{\"move\":\"shorten\",\"session\":\"\(ride)\",\"minutes\":70}]}</plan-change>"
        let (text, block) = CoachChange.split(answer)
        XCTAssertEqual(text, "Shorten Sunday.")
        let parsed = try XCTUnwrap(CoachChange.parse(try XCTUnwrap(block)))
        let card = CoachChange.card(headline: parsed.headline, moves: parsed.moves, input: input)
        XCTAssertNil(card.broken)
        XCTAssertTrue(card.canApply)
        XCTAssertEqual(card.rows.count, 1)
        XCTAssertTrue(card.rows[0].before.contains("92 min") && card.rows[0].after.contains("70 min"))
        XCTAssertTrue(CoachChange.stillFits(card, input: input))
        // Longer is never allowed; Friday is never a new day; unknown moves are not read.
        XCTAssertNotNil(CoachChange.problem([.shorten(session: ride, minutes: 120)], input: input))
        XCTAssertNotNil(CoachChange.problem([.moveToDay(session: ride, day: Fixture.day(1, 4))], input: input))
        XCTAssertNil(CoachChange.parse("{\"moves\":[{\"move\":\"longer\",\"session\":\"x\"}]}"))
        XCTAssertEqual(CoachChange.card(headline: "x", moves: [.drop(session: "nope")], input: input).canApply, false)
        // A half block (cut off) gives words and no card.
        XCTAssertNil(CoachChange.split("Hi <plan-change>{\"head").block)
    }
}
