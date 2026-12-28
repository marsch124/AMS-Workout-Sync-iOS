import XCTest
@testable import WorkoutCore

final class ShortName273Tests: XCTestCase {
    func testLongNamesBecomeShort() {
        let cases = [
            ("TEST \u{2014} CSS: warm-up, then 400 m TT + 200 m TT with full recovery between; enter both times in 'Test Results & Zones' tab (Monday = swim day)", "Test: 400 m + 200 m"),
            ("TEST \u{2014} FTP: long warm-up, then 20-min max steady effort on trainer; FTP = 95% of avg power. Enter result in 'Test Results & Zones' tab", "Test: 20-min max steady effort"),
            ("TEST \u{2014} LTHR: warm-up, then 30 min solo hard (race-like effort); LTHR = avg HR of the FINAL 20 min. Enter result in 'Test Results & Zones' tab", "Test: 30 min solo hard"),
            ("Easy aerobic run, relaxed form \u{2014} your second easy run of the week (replaces the Thursday swim)", "Easy aerobic run, relaxed form"),
            ("CSS set: 10\u{2013}12\u{00D7}100 at threshold + drills, then 600 m steady (your only swim of the week)", "CSS set: 10\u{2013}12\u{00D7}100 at threshold + drills, then 600 m steady"),
            ("RACE SIM 2 \u{2014} ~90 km at 70.3 effort; race kit, position, full fueling plan (test exact race nutrition)", "RACE SIM 2 \u{2014} ~90 km at 70.3 effort"),
            ("Long ride \u{2014} 3 h steady with 4\u{00D7}8 min at Z3, low cadence, stay seated on climbs", "Long ride \u{2014} 3 h steady with 4\u{00D7}8 min at Z3, low cadence"),
            ("TEST \u{2014} FTP: 15 min easy, then 3\u{00D7}1 min fast, then 20 min max; write it down", "TEST \u{2014} FTP: 15 min easy, then 3\u{00D7}1 min fast, then 20 min max"),
            ("Trainer: 3\u{00D7}10 min at 70.3 race watts, last 2 min of each at Z4 (climb-surge rehearsal), 3 min easy between", "Trainer: 3\u{00D7}10 min at 70.3 race watts")
        ]
        for (full, short) in cases { XCTAssertEqual(ShortName273.short(full), short) }
    }

    func testABlockSaysWhatItIsFor() {
        let weeks = [BlockWeek(monday: "2026-12-28", phase: "Base 3 \u{2014} Aerobic Endurance", isEasy: false),
                     BlockWeek(monday: "2027-01-04", phase: "Taper", isEasy: false)]
        XCTAssertEqual(BlockIntro.block(on: "2026-12-28", weeks: weeks, raceDay: nil)?.title, "Base 3 \u{00B7} Aerobic endurance")
        XCTAssertEqual(BlockIntro.block(on: "2027-01-04", weeks: weeks, raceDay: nil)?.title, "Taper")
        XCTAssertEqual(BlockIntro.blocks(weeks: weeks, raceDay: nil).first?.title, "Base 3 \u{00B7} Aerobic endurance")
    }

    func testShortAndOddNamesStay() {
        for name in ["", "Test-ride the bike for an hour, then swap both of its tyres", "Hips, hamstrings, calves, upper back", "TEST \u{2014} bike threshold", "Vitruvian A: squat, hinge, press, row \u{2014} 3\u{00D7}8\u{2013}10, controlled",
                     String(repeating: "a", count: 90)] {
            XCTAssertEqual(ShortName273.short(name), name)
        }
    }
}
