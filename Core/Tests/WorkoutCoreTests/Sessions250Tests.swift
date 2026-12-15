import XCTest
@testable import WorkoutCore

/* 2.50 lane "sessions": the watch's pulse line (T14) and the one Why line (T15). Invented numbers only. */
final class Sessions250Tests: XCTestCase {
    private func z(_ minutes: Double...) -> [Double] {
        var out = minutes.map { $0 * 60 }
        while out.count < 5 { out.append(0) }
        return out
    }

    func testPulseLineSaysMinutesInThePlannedZoneAndNeverHard() {
        XCTAssertEqual(SessionPulse.line(zoneSeconds: z(3, 40, 2), plannedZone: 2, averageHr: 128),
                       "Pulse: 40 of 45 min in zone 2")
        XCTAssertEqual(SessionPulse.line(zoneSeconds: z(2, 32, 11), plannedZone: 2, averageHr: nil),
                       "Pulse: 32 of 45 min in zone 2 \u{00B7} 11 min above it")
        XCTAssertEqual(SessionPulse.line(zoneSeconds: z(30, 15), plannedZone: 2, averageHr: nil),
                       "Pulse: 15 of 45 min in zone 2 \u{00B7} most of it below zone 2")
        // No planned zone: the zone the watch spent most time in, said as such.
        XCTAssertEqual(SessionPulse.line(zoneSeconds: z(5, 12, 28), plannedZone: nil, averageHr: nil),
                       "Pulse: most in zone 3, 28 of 45 min")
        // No zones at all: what there is.
        XCTAssertEqual(SessionPulse.line(zoneSeconds: nil, plannedZone: 2, averageHr: 127.6), "Pulse: average 128")
        XCTAssertNil(SessionPulse.line(zoneSeconds: nil, plannedZone: 2, averageHr: nil))
        // Too little time in zones to say anything, and no average: nothing invented.
        XCTAssertNil(SessionPulse.line(zoneSeconds: z(1, 2), plannedZone: 2, averageHr: nil))
        for line in [SessionPulse.line(zoneSeconds: z(0, 20, 25), plannedZone: 2, averageHr: nil) ?? ""] {
            XCTAssertFalse(line.lowercased().contains("hard"), line)
        }
    }

    func testWhyLineJoinsPurposeAndReasonOnce() {
        XCTAssertEqual(SessionWhy.line(purpose: "Steady, no efforts", reason: "Why: easy aerobic \u{2014} builds your base."),
                       "Why: Steady, no efforts \u{00B7} easy aerobic \u{2014} builds your base.")
        XCTAssertEqual(SessionWhy.line(purpose: nil, reason: "Why: recovery."), "Why: recovery.")
        XCTAssertEqual(SessionWhy.line(purpose: "Long and easy", reason: nil), "Why: Long and easy")
        // The same words twice are said once; a purpose held inside the reason adds nothing.
        XCTAssertEqual(SessionWhy.line(purpose: "Recovery.", reason: "Why: recovery"), "Why: recovery")
        XCTAssertEqual(SessionWhy.line(purpose: "long and easy", reason: "Why: builds the aerobic base \u{2014} long and easy on purpose."),
                       "Why: builds the aerobic base \u{2014} long and easy on purpose.")
        XCTAssertEqual(SessionWhy.line(purpose: "Why: hills", reason: ""), "Why: hills")
        XCTAssertNil(SessionWhy.line(purpose: "  ", reason: nil))
        XCTAssertTrue(SessionWhy.isWhyHeading("Purpose"))
        XCTAssertTrue(SessionWhy.isWhyHeading(" why: "))
        XCTAssertFalse(SessionWhy.isWhyHeading("Warm-up"))
    }
}
