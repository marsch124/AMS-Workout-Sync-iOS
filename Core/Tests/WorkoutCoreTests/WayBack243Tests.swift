import XCTest
@testable import WorkoutCore

/* 2.43: the way back says each step in plain words, where he is, and what it means for today. */
final class WayBack243Tests: XCTestCase {
    func testPlainWordsIntroAndTodayLine() {
        // Invented: ill on 1 Nov, symptom-free since 4 Nov, today 7 Nov = step 2, the two easy days.
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let s = ReturnLadder.stairs(health: h, settings: RuleBookSettings(), today: "2026-11-07")
        XCTAssertFalse(s.isEmpty)
        XCTAssertEqual(s.first?.words, ReturnLadder.plain(.rest))
        XCTAssertFalse(s.contains { $0.words.contains("Your guide") })
        let now = s.first { $0.state == .current }!
        XCTAssertEqual(ReturnLadder.intro(s), "After an illness you come back in \(s.count) steps, so you don't fall ill again. You are on step \(now.number) of \(s.count).")
        XCTAssertTrue(ReturnLadder.todayLine(.rest).contains("no training"))
        // 2.53: the app makes the days lighter itself; the line no longer sends him to a card.
        XCTAssertTrue(ReturnLadder.todayLine(now.step).contains("by itself"))
    }
}

/* 2.44: the status at the top of Today. */
final class IllStatus244Tests: XCTestCase {
    func testRestingThenStepTwo() {
        let still = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck)
        let a = ReturnLadder.stairs(health: still, settings: RuleBookSettings(), today: "2026-11-07")
        let ra = ReturnLadder.status(a, illSince: still.illSince, today: "2026-11-07")!
        XCTAssertTrue(ra.resting)
        XCTAssertEqual(ra.line, "Day 7 \u{00B7} step 1 of \(a.count)")
        let well = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let b = ReturnLadder.stairs(health: well, settings: RuleBookSettings(), today: "2026-11-07")
        let rb = ReturnLadder.status(b, illSince: well.illSince, today: "2026-11-07")!
        XCTAssertFalse(rb.resting)
        XCTAssertTrue(rb.title.hasPrefix("Back from illness \u{00B7} step 2 of"))
        XCTAssertTrue(rb.easyOnly && rb.lighter)
        XCTAssertNil(ReturnLadder.status([], illSince: nil, today: "2026-11-07"))
    }
}

/* 2.44.1: "I feel well again" shows at once on the resting card. */
final class WellAgain2441Tests: XCTestCase {
    func testWellTodayShowsDayBack() {
        let ill = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck)
        let a = ReturnLadder.stairs(health: ill, settings: RuleBookSettings(), today: "2026-11-07")
        let ra = ReturnLadder.status(a, illSince: ill.illSince, today: "2026-11-07")!
        XCTAssertNil(ReturnLadder.wellWords(ra, today: "2026-11-07"))
        let well = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-07")
        let b = ReturnLadder.stairs(health: well, settings: RuleBookSettings(), today: "2026-11-07")
        let rb = ReturnLadder.status(b, illSince: well.illSince, today: "2026-11-07", wellSince: well.symptomFreeSince)!
        XCTAssertTrue(rb.resting)
        let words = ReturnLadder.wellWords(rb, today: "2026-11-07")!
        XCTAssertTrue(words.hasPrefix("You feel well since today."), words)
        XCTAssertEqual(words, "You feel well since today. Easy training starts again Tue 10 Nov.")
    }
}

/* 2.45: the step's picture rides on the status; the day after the last step is "Back on your plan" for that one day. */
final class BackOnPlan245Tests: XCTestCase {
    func testStepAndFinishedDay() {
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let set = RuleBookSettings()
        let s = ReturnLadder.stairs(health: h, settings: set, today: "2026-11-07")
        XCTAssertEqual(ReturnLadder.status(s, illSince: h.illSince, today: "2026-11-07")?.step, .easyDays)
        // Find the last day of the climb by walking forward; the day after it is the one note day.
        var day = "2026-11-07"
        while ReturnLadder.ladder(h, set, day) != .none { day = PlanView.addDays(day, 1) }
        XCTAssertTrue(ReturnLadder.finished(health: h, settings: set, today: day))
        XCTAssertFalse(ReturnLadder.finished(health: h, settings: set, today: PlanView.addDays(day, -1)))
        XCTAssertFalse(ReturnLadder.finished(health: h, settings: set, today: PlanView.addDays(day, 1)))
        XCTAssertFalse(ReturnLadder.finished(health: RBHealthTaps(), settings: set, today: day))
    }
}

/* 2.46: the summary behind the note — days away, easy sessions, all sessions. */
final class WayBackSummary246Tests: XCTestCase {
    func testSummaryCounts() {
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let set = RuleBookSettings()
        var day = "2026-11-05"
        while ReturnLadder.ladder(h, set, day) != .none { day = PlanView.addDays(day, 1) }
        func s(_ d: String, _ st: RBStatus = .done) -> RBSession {
            RBSession(id: d, day: d, sport: .run, title: "Run", plannedMin: 30, intensity: "easy", originalWeek: 1, status: st)
        }
        let firstEasy = (0..<20).map { PlanView.addDays("2026-11-01", $0) }.first { ReturnLadder.ladder(h, set, $0) == .easyDays }!
        let sessions = [s("2026-10-30"), s(firstEasy), s(PlanView.addDays(firstEasy, 1), .missed), s(PlanView.addDays(day, -1)), s(day)]
        let r = ReturnLadder.summary(health: h, settings: set, sessions: sessions, today: day)!
        XCTAssertEqual(r.daysAway, RuleBook.daysBetween("2026-11-01", firstEasy))
        XCTAssertEqual(r.easySessions, 1)
        XCTAssertEqual(r.allSessions, 2)
        XCTAssertEqual(r.wayBackDays, RuleBook.daysBetween("2026-11-01", day))
        XCTAssertNil(ReturnLadder.summary(health: h, settings: set, sessions: sessions, today: PlanView.addDays(day, 1)))
    }
}

/* 2.47: the summary stays reachable after its day (Progress) and notes an easy session that went hard. */
final class WayBackLater247Tests: XCTestCase {
    func testLastSummaryAndHardNote() {
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let set = RuleBookSettings()
        var back = "2026-11-05"
        while ReturnLadder.ladder(h, set, back) != .none { back = PlanView.addDays(back, 1) }
        let firstEasy = (0..<20).map { PlanView.addDays("2026-11-01", $0) }.first { ReturnLadder.ladder(h, set, $0) == .easyDays }!
        var hard = RBSession(id: "a", day: firstEasy, sport: .run, title: "Run", plannedMin: 30, intensity: "easy", originalWeek: 1, status: .done)
        hard.rpe = 8
        var calm = hard; calm.id = "b"; calm.day = PlanView.addDays(firstEasy, 1); calm.rpe = 4
        let later = PlanView.addDays(back, 10)
        let r = ReturnLadder.lastSummary(health: h, settings: set, sessions: [hard, calm], today: later)!
        XCTAssertEqual(r.backOn, back)
        XCTAssertEqual(r.hardDays, [firstEasy])
        XCTAssertTrue(r.hardNote!.contains("effort 7 or more"))
        XCTAssertNil(ReturnLadder.lastSummary(health: h, settings: set, sessions: [calm], today: "2026-11-07"))
        XCTAssertNil(ReturnLadder.lastSummary(health: h, settings: set, sessions: [calm], today: later)?.hardNote)
    }
}

/* 2.48: a hard session is named while he is still on the easy steps; an earlier illness stays in the list of ways back. */
final class WayBack248Tests: XCTestCase {
    let set = RuleBookSettings()
    func run(_ d: String, rpe: Int?) -> RBSession {
        var s = RBSession(id: d, day: d, sport: .run, title: "Run", plannedMin: 30, intensity: "easy", originalWeek: 1, status: .done)
        s.rpe = rpe
        return s
    }

    func testHardNowOnlyOnEasySteps() {
        let h = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        let firstEasy = (0..<20).map { PlanView.addDays("2026-11-01", $0) }.first { ReturnLadder.ladder(h, set, $0) == .easyDays }!
        let next = PlanView.addDays(firstEasy, 1)
        XCTAssertNil(ReturnLadder.hardNow(health: h, settings: set, sessions: [run(firstEasy, rpe: 6)], today: next))
        let hard = ReturnLadder.hardNow(health: h, settings: set, sessions: [run("2026-10-20", rpe: 9), run(firstEasy, rpe: 8)], today: next)
        XCTAssertEqual(hard, ReturnLadder.HardNow(day: firstEasy, effort: 8))
        XCTAssertTrue(hard!.words(today: next).hasPrefix("Yesterday an easy session went hard (effort 8)."))
        // Back on the plan: no note on Today any more (the summary keeps it).
        var back = next
        while ReturnLadder.ladder(h, set, back) != .none { back = PlanView.addDays(back, 1) }
        XCTAssertNil(ReturnLadder.hardNow(health: h, settings: set, sessions: [run(firstEasy, rpe: 8)], today: back))
    }

    func testSecondIllnessKeepsTheFirstWayBack() throws {
        var keep = SuggestionKeep()
        keep.health = RBHealthTaps(illSince: "2026-03-01", illness: .aboveNeck, symptomFreeSince: "2026-03-03")
        var second = keep.health; second.illSince = "2026-11-01"
        XCTAssertTrue(keep.rememberIllness(keep.health, replacedBy: second))
        XCTAssertFalse(keep.rememberIllness(keep.health, replacedBy: second), "never twice")
        keep.health = RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")
        // Survives the file.
        let read = try SuggestionKeep.decoded(keep.encoded())
        XCTAssertEqual(read.pastIllness.map(\.illSince), ["2026-03-01"])
        let all = ReturnLadder.history(past: read.pastIllness, health: read.health, settings: set, sessions: [], today: "2026-12-31")
        XCTAssertEqual(all.map(\.illSince), ["2026-11-01", "2026-03-01"], "newest first")
        // While the second one still runs, only the first is finished.
        let mid = ReturnLadder.history(past: read.pastIllness, health: read.health, settings: set, sessions: [], today: "2026-11-06")
        XCTAssertEqual(mid.map(\.illSince), ["2026-03-01"])
        // Ill again on 10 Nov, in the middle of the way back from 1 Nov: that first one never finished, so it is not listed.
        let cut = ReturnLadder.history(past: [RBHealthTaps(illSince: "2026-11-01", illness: .belowNeck, symptomFreeSince: "2026-11-04")],
                                       health: RBHealthTaps(illSince: "2026-11-10", illness: .belowNeck, symptomFreeSince: "2026-11-12"),
                                       settings: set, sessions: [], today: "2027-02-01")
        XCTAssertEqual(cut.map(\.illSince), ["2026-11-10"])
        // A file without the new part still reads.
        XCTAssertEqual(try SuggestionKeep.decoded(SuggestionKeep().encoded()).pastIllness, [])
    }
}
