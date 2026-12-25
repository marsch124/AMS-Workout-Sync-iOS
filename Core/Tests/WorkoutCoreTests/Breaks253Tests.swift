import XCTest
@testable import WorkoutCore

/* 2.53 "A named break, not counted": the list of breaks and the days inside them. Invented dates. */
final class Breaks253Tests: XCTestCase {

    func testAnIllnessIsOneBreakFromTheFirstIllDayToTheLastRestDay() {
        // Fever: ill 2 Dec, well since 21 Dec, two full rest days after → the break is 2–23 Dec.
        let h = RBHealthTaps(illSince: "2026-12-02", illness: .belowNeck, symptomFreeSince: "2026-12-21")
        let list = Breaks253.list(health: h, today: "2026-12-30")
        XCTAssertEqual(list.count, 1)
        XCTAssertEqual(list[0].id, "ill|2026-12-02")
        XCTAssertEqual(list[0].label(today: "2026-12-30"), "Sick \u{00B7} 2\u{2013}23 Dec")
        let days = Breaks253.breakDays(list, today: "2026-12-30")
        XCTAssertEqual(days.count, 22)
        XCTAssertTrue(days.contains("2026-12-02") && days.contains("2026-12-23"))
        XCTAssertFalse(days.contains("2026-12-01") || days.contains("2026-12-24"))
    }

    func testStillRunningCountsToTodayAndSaysSince() {
        let h = RBHealthTaps(illSince: "2026-12-02", illness: .belowNeck)
        let list = Breaks253.list(health: h, today: "2026-12-10")
        XCTAssertEqual(list[0].label(today: "2026-12-10"), "Sick \u{00B7} since 2 Dec")
        XCTAssertTrue(list[0].isRunning(today: "2026-12-10"))
        XCTAssertEqual(Breaks253.breakDays(list, today: "2026-12-10").count, 9)
        // A cold ends the day before the well day.
        let cold = RBHealthTaps(illSince: "2026-11-03", illness: .aboveNeck, symptomFreeSince: "2026-11-06")
        XCTAssertEqual(Breaks253.illness(cold)?.to, "2026-11-05")
        // An illness that starts after today is not a break yet; no illness, no break.
        XCTAssertTrue(Breaks253.list(health: h, today: "2026-12-01").isEmpty)
        XCTAssertTrue(Breaks253.list(health: RBHealthTaps(), today: "2026-12-10").isEmpty)
    }

    func testEnteredBreaksPastIllnessesAndOverlaps() {
        let now = RBHealthTaps(illSince: "2026-12-05", illness: .belowNeck, symptomFreeSince: "2026-12-11")
        let before = RBHealthTaps(illSince: "2026-10-01", illness: .aboveNeck, symptomFreeSince: "2026-10-04")
        let trip = TrainingBreak(id: "t1", kind: .travel, from: "2026-11-10", to: "2026-11-16")
        // He enters the whole illness for the past: 2–23 Dec covers the taps' 5–13 Dec → one break, not two.
        let whole = TrainingBreak(id: "e1", kind: .ill, from: "2026-12-02", to: "2026-12-23")
        let gone = TrainingBreak(id: "t2", kind: .other, from: "2026-09-01", to: "2026-09-05", removed: true)
        let list = Breaks253.list(health: now, past: [before], entered: [trip, whole, gone], today: "2026-12-30")
        XCTAssertEqual(list.map { $0.label(today: "2026-12-30") },
                       ["Sick \u{00B7} 1\u{2013}3 Oct", "Travel \u{00B7} 10\u{2013}16 Nov", "Sick \u{00B7} 2\u{2013}23 Dec"])
        XCTAssertEqual(Breaks253.breakOn("2026-11-12", in: list, today: "2026-12-30")?.kind, .travel)
        XCTAssertNil(Breaks253.breakOn("2026-11-20", in: list, today: "2026-12-30"))
        XCTAssertEqual(Breaks253.breakDays(list, today: "2026-12-30").count, 3 + 7 + 22)
        XCTAssertEqual(Breaks253.span(from: "2026-12-28", to: "2027-01-03"), "28 Dec\u{2013}3 Jan")
        XCTAssertEqual(Breaks253.span(from: "2026-12-05", to: "2026-12-05"), "5 Dec")
    }

    func testTwoDevicesTheLaterChangeStandsAndARemovalIsKept() throws {
        let t0 = Date(timeIntervalSince1970: 1_000), t1 = Date(timeIntervalSince1970: 2_000)
        let a = TrainingBreak(id: "x", kind: .travel, from: "2026-11-10", to: "2026-11-16", at: t0)
        var b = a; b.kind = .other; b.at = t1
        XCTAssertEqual(Breaks253.join([a], [b]), [b])
        XCTAssertEqual(Breaks253.join([b], [a]), [b])
        var removed = b; removed.removed = true; removed.at = Date(timeIntervalSince1970: 3_000)
        XCTAssertEqual(Breaks253.join([a, b], [removed]).first?.removed, true)
        XCTAssertTrue(Breaks253.list(health: RBHealthTaps(), entered: Breaks253.join([a], [removed]), today: "2026-12-30").isEmpty)
        // The same moment on both: the same one wins whichever side asks.
        var c = a; c.to = "2026-11-18"
        XCTAssertEqual(Breaks253.join([a], [c]), Breaks253.join([c], [a]))
        // Entered: never past today, first day never after the last, stamped later than what it replaces.
        let kept = Breaks253.entered(TrainingBreak(id: "y", kind: .ill, from: "2026-12-28", to: "2026-12-20"),
                                     replacing: removed, today: "2026-12-24", now: t0)
        XCTAssertEqual(kept.from, "2026-12-24"); XCTAssertEqual(kept.to, "2026-12-24")
        XCTAssertGreaterThan(kept.at, removed.at)
        // It reads back from the shared note; a kind a later version adds reads as Other.
        let e = JSONEncoder(); e.dateEncodingStrategy = .millisecondsSince1970
        let d = JSONDecoder(); d.dateDecodingStrategy = .millisecondsSince1970
        XCTAssertEqual(try d.decode([TrainingBreak].self, from: e.encode([a])), [a])
        let later = Data(#"[{"id":"z","kind":"holiday","from":"2026-08-01"}]"#.utf8)
        XCTAssertEqual(try d.decode([TrainingBreak].self, from: later).first?.kind, .other)
    }

    func testTheGapHeIsAskedAbout() {
        // Last session Wed 16 Dec, opened Thu 24 Dec: 17–23 Dec, 7 days.
        let g = Breaks253.gap(lastDone: "2026-12-16", today: "2026-12-24")
        XCTAssertEqual(g?.from, "2026-12-17"); XCTAssertEqual(g?.to, "2026-12-23"); XCTAssertEqual(g?.days, 7)
        XCTAssertNil(Breaks253.gap(lastDone: "2026-12-21", today: "2026-12-24"))   // 2 days: no question
        XCTAssertNotNil(Breaks253.gap(lastDone: "2026-12-19", today: "2026-12-24")) // 4 days
        XCTAssertNil(Breaks253.gap(lastDone: nil, today: "2026-12-24"))
        XCTAssertEqual(Breaks253.question(from: "2026-12-02", to: "2026-12-23"), "You did not train from 2 to 23 Dec. What was it?")
    }
}
