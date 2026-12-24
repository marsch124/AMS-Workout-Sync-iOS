import XCTest
@testable import WorkoutCore

/*
 * 2.53, fix round (review 1, below the line c): an empty pick row in the log
 * form stays empty until he sets it, the line above Save says exactly what is
 * written, and an effort that is not 1 to 10 can be seen. Invented data only.
 */
final class LogPickStart253Tests: XCTestCase {
    private let pulse = FormField(id: "avgHr", label: "Average pulse", unit: "bpm", placeholder: "", keys: .digits, hint: "")
    private let time = FormField(id: "actualDuration", label: "Time", unit: "min", placeholder: "", keys: .text, hint: "")
    private let distance = FormField(id: "actualDistance", label: "Distance", unit: "km", placeholder: "", keys: .decimal, hint: "")

    func testTheWheelsStandAtAStartFigureThatIsOnlyWords() {
        XCTAssertEqual(LogPick.start("avgHr", sport: "run", unit: "km", plannedMinutes: 45), "130")
        XCTAssertEqual(LogPick.start("actualDistance", sport: "run", unit: "km", plannedMinutes: nil), "5")
        XCTAssertEqual(LogPick.start("actualDistance", sport: "bike", unit: "km", plannedMinutes: nil), "20")
        XCTAssertEqual(LogPick.start("actualDistance", sport: "swim", unit: "m", plannedMinutes: nil), "1000")
        XCTAssertEqual(LogPick.start("actualDuration", sport: "run", unit: "km", plannedMinutes: 65), "65")
        XCTAssertEqual(LogPick.start("actualDuration", sport: "run", unit: "km", plannedMinutes: nil), "30")
        XCTAssertNil(LogPick.start("rpe", sport: "run", unit: "km", plannedMinutes: nil), "effort has steps, no wheel")
        XCTAssertEqual(LogPick.rowWords("avgHr", "130", unit: "km"), "130")
        XCTAssertEqual(LogPick.rowWords("actualDistance", "5", unit: "km"), "5 km")
        XCTAssertEqual(LogPick.rowWords("actualDuration", "65", unit: "km"), "1 h 05 min")
        XCTAssertNil(LogPick.rowWords("avgHr", "", unit: "km"))
        XCTAssertEqual(LogPick.unsetWords(start: "130"), "Not set yet. Turn the wheel, or tap Use 130. Until then Save leaves this empty.")
    }

    func testAnOpenedRowHeDidNotSetIsNotWrittenAndTheLineAboveSaveSaysSo() {
        let fields = [time, distance, pulse]
        // He opened the form (the plan's 45 minutes in), tapped the empty pulse row and set nothing: the form's
        // boxes are as they were, so only the time is written — and the line names the pulse as staying empty.
        let opened = ["actualDuration": "", "actualDistance": "", "avgHr": ""]
        let now = ["actualDuration": "45", "actualDistance": "", "avgHr": ""]
        let changes = LogForm.changedOnly(now, openedWith: opened)
        XCTAssertEqual(changes, ["actualDuration": "45"])
        XCTAssertNil(LogForm.entry(from: changes, distanceUnit: "km").avgHr, "no start figure goes into the log")
        XCTAssertEqual(LogPick.savesLine(changes: changes, fields: fields, distanceUnit: "km", unsetOpen: pulse),
                       "Saves: time 45 min \u{00B7} average pulse stays empty")
        // Nothing else changed either.
        XCTAssertEqual(LogPick.savesLine(changes: [:], fields: fields, distanceUnit: "km", unsetOpen: pulse),
                       "Saves: nothing yet \u{00B7} average pulse stays empty")
        // He turned the wheel, or tapped "Use 130": now it is his, and the line says the figure.
        let set = LogForm.changedOnly(["actualDuration": "45", "actualDistance": "", "avgHr": "130"], openedWith: opened)
        XCTAssertEqual(LogPick.savesLine(changes: set, fields: fields, distanceUnit: "km", unsetOpen: nil),
                       "Saves: time 45 min \u{00B7} average pulse 130 bpm")
        XCTAssertEqual(LogForm.entry(from: set, distanceUnit: "km").avgHr, "130")
        // No row open: the line is the one it always was; nothing changed, no line.
        XCTAssertEqual(LogPick.savesLine(changes: changes, fields: fields, distanceUnit: "km", unsetOpen: nil), "Saves: time 45 min")
        XCTAssertNil(LogPick.savesLine(changes: [:], fields: fields, distanceUnit: "km", unsetOpen: nil))
    }

    func testAStoredEffortThatIsNot1To10IsShownAsItStands() {
        XCTAssertEqual(LogPick.effortShown("6"), "Firm \u{00B7} 6 of 10")
        XCTAssertEqual(LogPick.effortShown("12"), "12 \u{00B7} not 1 to 10")
        XCTAssertEqual(LogPick.effortShown("0"), "0 \u{00B7} not 1 to 10")
        XCTAssertEqual(LogPick.effortShown(" hard "), "hard \u{00B7} not 1 to 10")
        XCTAssertNil(LogPick.effortShown(""))
        XCTAssertNil(LogPick.effortShown("  "))
        XCTAssertNil(LogPick.effortStep("12"), "and it lights no step")
    }
}
