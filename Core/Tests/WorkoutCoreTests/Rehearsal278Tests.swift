import XCTest
@testable import WorkoutCore

/* 2.78: the dress rehearsal's rules. Everything invented. */
final class Rehearsal278Tests: XCTestCase {
    private let race = "2030-07-14"

    private func book(_ add: [(String, String, String, Double)]) throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        var b = try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16").book
        b.weeks = []
        for (day, sport, title, m) in add {
            try b.add(SessionDraft(dayKey: day, sport: sport, title: title, minutes: m, intensity: "RPE 6", purpose: "Invented", isKey: false))
        }
        return b
    }
    private func list(_ b: PlanBook, today: String = "2030-01-01") -> [RehearsalRules.Candidate] {
        RehearsalRules.candidates(b.sessions, weeks: b.weeks, raceDay: race, today: today, mapping: b.mapping)
    }

    func testRaceSimulationsAreOfferedAndTheOneNearestFourWeeksSuitsBest() throws {
        var b = try book([("2030-03-10", "bike", "Race sim 1", 180), ("2030-05-12", "bike", "RACE SIMULATION 2", 240), ("2030-05-12", "run", "Run off the bike", 40),
                          ("2030-07-07", "bike", "Race sim 3", 90), ("2030-06-16", "bike", "Long ride", 240)])
        var c = list(b)
        XCTAssertEqual(c.map(\.day), ["2030-03-10", "2030-05-12"], "one week before the race is too late, a long ride is no simulation")
        XCTAssertEqual(RehearsalRules.suggested(c)?.day, "2030-05-12")
        XCTAssertEqual(c.last?.words, "RACE SIMULATION 2 \u{00B7} Run off the bike")
        c = list(b, today: "2030-04-01")
        XCTAssertEqual(c.map(\.day), ["2030-05-12"])
        // A week the plan calls a simulation, with no such name on a session: its longest day.
        b = try book([("2030-05-08", "swim", "Swim", 60), ("2030-05-11", "bike", "Big day", 200)])
        b.weeks = [PlanWeek(number: 35, monday: "2030-05-06", phase: "Build", tag: "RACE SIMULATION 2")]
        XCTAssertEqual(list(b).map(\.day), ["2030-05-11"])
        XCTAssertTrue(try XCTUnwrap(list(b).first).isSimulation)
    }

    func testInASimulationWeekWhoseLongDayIsDoneNoShortDayTakesItsPlace() throws {
        var b = try book([("2030-05-11", "bike", "Big day", 200), ("2030-05-12", "run", "Easy run", 40), ("2030-06-08", "bike", "Long one", 180)])
        b.weeks = [PlanWeek(number: 35, monday: "2030-05-06", phase: "Build", tag: "RACE SIMULATION 2")]
        let i = try XCTUnwrap(b.sessions.firstIndex { $0.title == "Big day" })
        b.sessions[i].results["done"] = ResultValue(text: "\u{2713}", number: nil, date: nil)
        XCTAssertEqual(list(b).map(\.day), ["2030-06-08"])
    }

    func testAChangeNotMadeYetIsNeverLostInTheNextRehearsal() {
        let old = RehearsalAnswer(rehearsal: "1", verdict: .change, note: "Start slower")
        let skipped = RehearsalRules.answer(.notTried, in: "2", over: old)
        XCTAssertEqual(RehearsalRules.changes([.run: skipped]).first?.answer.change, "Start slower")
        XCTAssertEqual(RehearsalRules.answer(.notTried, in: "3", over: skipped).change, "Start slower")
        XCTAssertEqual(RehearsalRules.answer(.change, in: "2", over: old).note, "Start slower")
        XCTAssertNil(RehearsalRules.answer(.works, in: "2", over: old).change)
        XCTAssertEqual(RehearsalRules.answer(.change, in: "2", over: skipped).change, "Start slower", "Not tried first, then Change")
        var made = old; made.done = true
        XCTAssertNil(RehearsalRules.answer(.notTried, in: "2", over: made).change)
        let same = RehearsalRules.answer(.works, in: "1", over: old)
        XCTAssertNil(same.change); XCTAssertEqual(RehearsalRules.answer(.change, in: "1", over: same).change, "Start slower")
        XCTAssertEqual(Rehearsal(day: "2030-05-12", key: "Plan!7").id, Rehearsal(day: "2030-05-12", key: "Plan!7").id)
    }

    func testWithoutASimulationTheLongDaysAreOffered() throws {
        let b = try book([("2030-02-10", "bike", "Long ride", 240), ("2030-06-08", "brick", "Brick", 90), ("2030-06-16", "bike", "Long ride", 180), ("2030-06-18", "run", "Easy run", 40)])
        XCTAssertEqual(list(b).map(\.day), ["2030-06-08", "2030-06-16"])
        XCTAssertTrue(list(try book([])).isEmpty)
        XCTAssertNil(RehearsalRules.suggested([]))
    }

    func testTheRehearsalMovesWithItsSessionAndStaysWhenThatIsGone() throws {
        let b = try book([("2030-05-12", "bike", "Race sim", 240)])
        let s = try XCTUnwrap(b.sessions.first { $0.title == "Race sim" })
        XCTAssertEqual(RehearsalRules.day(Rehearsal(day: "2030-05-05", key: s.key, title: "Race sim"), sessions: b.sessions), "2030-05-12")
        XCTAssertEqual(RehearsalRules.day(Rehearsal(day: "2030-05-05", key: s.key, title: "Another"), sessions: b.sessions), "2030-05-05")
        XCTAssertEqual(RehearsalRules.day(Rehearsal(day: "2030-05-05"), sessions: b.sessions), "2030-05-05")
    }

    func testTheMorningAndWhenItShowsOnToday() {
        XCTAssertEqual(RehearsalRules.morning(start: "07:30").map(\.clock), ["04:30", "04:45", "06:45", "07:30"])
        XCTAssertEqual(RehearsalRules.morning(start: "").last?.clock, "08:00")
        func on(_ day: String, _ n: Int = 0, missed: Bool = false) -> Bool {
            RehearsalRules.isOnToday(RehearsalRules.phase(day: day, today: "2030-05-12"), answered: n, missed: missed)
        }
        XCTAssertFalse(on("2030-05-14")); XCTAssertTrue(on("2030-05-13")); XCTAssertTrue(on("2030-05-12"))
        XCTAssertTrue(on("2030-05-05", 6)); XCTAssertFalse(on("2030-05-05", 7)); XCTAssertFalse(on("2030-05-04")); XCTAssertFalse(on("2030-05-11", missed: true))
    }

    func testEachPartSaysHisOwnRacePlanAndNothingInvented() {
        let p = RacePacing(t1: 270, bike: 11_700, bikeNote: "power 150")
        let f = RaceFuel(rows: [RaceFuelRow(leg: .before, when: "3 h before", what: "porridge", carbs: 90), RaceFuelRow(leg: .run, when: "", what: "", carbs: 30)])
        func says(_ x: RehearsalPart) -> [String] { RehearsalRules.plan(x, pacing: p, fuel: f, kit: RaceChecklist(items: [])) }
        XCTAssertEqual(says(.breakfast), ["porridge, 3 h before"])
        XCTAssertEqual(says(.bike), ["power 150", "On race day 3h\u{00A0}15m"])
        XCTAssertEqual(says(.fuel), ["Run: 30 g"])
        XCTAssertEqual(says(.changeovers), ["T1 4m\u{00A0}30s"])
        XCTAssertEqual(says(.kit), []); XCTAssertEqual(says(.swim), [])
    }

    func testChangesStayAcrossRehearsalsAndOldValuesDecode() throws {
        let a: [RehearsalPart: RehearsalAnswer] = [.run: .init(rehearsal: "1", verdict: .change, note: "Start slower"), .kit: .init(rehearsal: "2", verdict: .works), .bike: .init(rehearsal: "2", verdict: .change, done: true)]
        XCTAssertEqual(RehearsalRules.changes(a).map(\.part), [.bike, .run])
        XCTAssertEqual(RehearsalRules.answered(a, of: Rehearsal(id: "2", day: "2030-05-12")), 2)
        XCTAssertEqual(try JSONDecoder().decode(RehearsalAnswer.self, from: Data(#"{"verdict":"later"}"#.utf8)).verdict, .notTried)
        XCTAssertEqual(try JSONDecoder().decode(Rehearsal.self, from: Data("{}".utf8)).day, "")
    }
}
