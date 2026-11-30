import XCTest
@testable import WorkoutCore

/* 2.27: no whole pulse or watt falls between two zones (invented thresholds). */
final class ZoneGap227Tests: XCTestCase {
    func testHeartZonesMeetWithoutAGap() {
        let rows = (1...5).map { ZoneMaths.heart("Z\($0)", 156)! }
        XCTAssertEqual(rows, ["< 126", "126\u{2013}139", "140\u{2013}148", "149\u{2013}159", "> 159"])
        // Every threshold from 120 to 200: each zone starts one above the end of the one before.
        for lthr in stride(from: 120.0, through: 200, by: 1) {
            let ends = (2...4).map { ZoneMaths.heart("Z\($0)", lthr)!.split(separator: "\u{2013}").compactMap { Double($0) } }
            XCTAssertEqual(ends[1][0], ends[0][1] + 1, "\(lthr)")
            XCTAssertEqual(ends[2][0], ends[1][1] + 1, "\(lthr)")
        }
    }

    func testBikeZonesMeetWithoutAGap() {
        XCTAssertEqual((1...4).map { ZoneMaths.bike("Z\($0)", 176)! },
                       ["< 98", "98\u{2013}132", "133\u{2013}158", "159\u{2013}185"])
    }

    func testASavedPlanIsShownWithoutTheGapAndKeepsWhatTestsCannotFill() {
        let saved = Zones(sheet: "Zones", current: [], latestTest: "", tables: [
            ZoneTable(title: "HEART-RATE ZONES (bpm, from LTHR)", rows: [ZoneRow(label: "Z4 \u{2014} Threshold", value: "150\u{2013}159")]),
            ZoneTable(title: "BIKE POWER ZONES (W, from FTP)", rows: [ZoneRow(label: "Z2 \u{2014} Endurance", value: "99\u{2013}132")]),
        ], note: "", abbreviations: [])
        let shown = saved.withoutGaps(from: [TestResult(name: "Test 1", lthr: 156)])
        XCTAssertEqual(shown.tables[0].rows[0].value, "149\u{2013}159")
        XCTAssertEqual(shown.tables[1].rows[0].value, "99\u{2013}132", "no FTP in the tests: the saved row stays")
    }
}
