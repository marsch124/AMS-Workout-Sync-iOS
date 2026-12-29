import XCTest
@testable import WorkoutCore

final class RaceWords281Tests: XCTestCase {
    /* A whole cell of a plan (invented): the page shows a name, never the cell. */
    static let long = "RACE \u{2014} IRONMAN 70.3 Lakeville, Sunday 11 July 2027: 1.9 km swim (Lake Blue) / 90 km bike (rolling hills, ~900 m climbing) / 21.1 km run (lakeside, flatter, some short climbs). Execute the plan: steady swim, controlled climbing effort on the bike, run off strong legs."

    func testALongRaceTextBecomesANameAndTwoShortLines() {
        let w = RaceWords281(Self.long)
        XCTAssertEqual(w.name, "IRONMAN 70.3 Lakeville")
        XCTAssertEqual(w.course, "Lake Blue \u{00B7} rolling hills \u{00B7} lakeside")
        XCTAssertEqual(w.plan, "Steady swim, controlled climbing effort on the bike, run off strong legs.")
    }

    func testTheNameIsAlwaysShort() {
        for (full, name) in [("RACE DAY - half distance", "Half distance"), ("Race day", "Race day"), ("RACE", "Race day"), ("", "Race day"),
                             ("RACE \u{2014} ", "Race day"), ("Race day \u{2014} Challenge Roth", "Challenge Roth"), ("Race to the lake", "Race to the lake"),
                             ("Half-distance triathlon", "Half-distance triathlon"), ("(moved) Vansbro", "(moved) Vansbro"),
                             ("Race day: 70.3 Westport", "70.3 Westport"),
                             ("IRONMAN 70.3 St. P\u{00F6}lten, 30 May 2027", "IRONMAN 70.3 St. P\u{00F6}lten"), ("RACE \u{2014} St. Moritz Triathlon", "St. Moritz Triathlon"),
                             ("RACE \u{2014} IRONMAN 70.3 Lakeville\nSunday 11 July 2027\nSwim 1.9 km", "IRONMAN 70.3 Lakeville"), ("Raceday: Kalmar", "Kalmar"),
                             ("A race: IRONMAN Kalmar", "IRONMAN Kalmar"), ("11 July 2027: IRONMAN 70.3 Lakeville", "IRONMAN 70.3 Lakeville"),
                             ("RACE \u{2014} 2027-07-11: Lake Tri", "Lake Tri"), ("Race-day rehearsal", "Race-day rehearsal"), ("70.3 Lakeville: swim", "70.3 Lakeville"),
                             ("Lakeville Triathlon. Go easy.", "Lakeville Triathlon"),
                             ("Race day. Have fun.", "Have fun"), ("RACE. Lakeville Triathlon", "Lakeville Triathlon"), ("Vansbro Triathlon 2027. Swim steady", "Vansbro Triathlon 2027"),
                             ("Challenge 2027 Roth, 4 July", "Challenge 2027 Roth"), ("113 Triathlon - Cotswold", "113 Triathlon"), ("10 miles: Lakeside", "10 miles")] {
            XCTAssertEqual(RaceWords281(full).name, name, full)
        }
        for t in [String(repeating: "word ", count: 80), String(repeating: "x", count: 500), Self.long.replacingOccurrences(of: ",", with: "")] {
            XCTAssertLessThanOrEqual(RaceWords281(t).name.count, 41)
        }
        let dated = RaceWords281("RACE \u{2014} Seeburg, 11. Juli 2027: 1,9 km (See, kalt) / 90 km (approx. 900 m up). Ruhig bleiben.")
        XCTAssertEqual(dated.course, "See \u{00B7} approx. 900 m up")
        XCTAssertEqual(dated.plan, "Ruhig bleiben.")
        XCTAssertEqual(ShortName273.short("RACE \u{2014} IRONMAN 70.3 Lakeville, 11 July 2027", sport: "Race"), "IRONMAN 70.3 Lakeville")
        // The race day's own card and page say the same name.
        XCTAssertEqual(ShortName273.short(Self.long, sport: "Race"), "IRONMAN 70.3 Lakeville")
        let endless = RaceWords281("RACE: Lakeville, 21.1 km run. Go: " + String(repeating: "keep going ", count: 60))
        XCTAssertEqual(endless.plan?.hasPrefix("Keep going"), true)
        XCTAssertLessThanOrEqual(endless.plan?.count ?? 0, 111)
    }
}
