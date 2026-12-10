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

final class CoachChange240Tests: XCTestCase {
    func testLongerHarderAddAndWhyWithinTheRules() throws {
        let f = Fixture.standard()
        let today = Fixture.day(1, 0)
        let input = f.input(today)
        let easyRun = f.id(1, "Steady easy run with pickups")
        let json = "{\"headline\":\"More run\",\"why\":\"HRV 58, slept 8 h\",\"moves\":[{\"move\":\"longer\",\"session\":\"\(easyRun)\",\"minutes\":45}]}"
        let p = try XCTUnwrap(CoachChange.parse(json))
        XCTAssertEqual(p.why, "HRV 58, slept 8 h")
        XCTAssertEqual(CoachChange.card(headline: p.headline, moves: p.moves, input: input, why: p.why).why, "HRV 58, slept 8 h")
        // Over the week's planned minutes is refused; the same minutes taken from another session that week passes.
        XCTAssertNotNil(CoachChange.problem(p.moves, input: input))
        let ride = f.id(1, "Long ride, even pace")
        XCTAssertNil(CoachChange.problem(p.moves + [.shorten(session: ride, minutes: 85)], input: input))
        XCTAssertNotNil(CoachChange.problem([.lengthen(session: easyRun, minutes: 30)], input: input))
        // A new session on Friday breaks the rest day.
        XCTAssertNotNil(CoachChange.problem([.addSession(sport: .run, day: Fixture.day(1, 4), minutes: 30, intensity: "Z2")], input: input))
        XCTAssertNil(CoachChange.parse("{\"moves\":[{\"move\":\"harder\",\"session\":\"x\",\"zone\":\"fast\"}]}"))
        // A new session that passes becomes a fresh edit, not a copy.
        let add: [Move] = [.addSession(sport: .swim, day: Fixture.day(1, 3), minutes: 30, intensity: "Z2")]
        if CoachChange.problem(add, input: input) == nil {
            let edits = try SuggestionApply.edits(for: add, input: input)
            guard case .fresh = edits.last else { return XCTFail("not fresh") }
        }
    }
}
