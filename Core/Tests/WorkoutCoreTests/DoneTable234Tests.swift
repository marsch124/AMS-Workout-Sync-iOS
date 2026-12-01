import XCTest
@testable import WorkoutCore

/* 2.34: the table's spreadsheet tools — sort, search, sport filter, totals and the Excel file. Invented rows only. */
final class DoneTable234Tests: XCTestCase {
    private func row(_ id: String, _ day: String, _ sport: String, pulse: Double?, km: Double?, min: Double, notes: String = "", extra: Bool = false) -> DoneTable.Row {
        DoneTable.Row(id: id, dayKey: day, sportId: sport, sport: sport.capitalized, title: "T " + id, planned: "", time: "",
                      distance: "", pulse: "", effort: "", from: "", notes: notes, sessionKey: extra ? nil : id, extraId: extra ? id : nil,
                      plannedMin: min, minutes: min, km: km, pulseValue: pulse, effortValue: pulse.map { _ in 5 })
    }

    func testSortFilterTotalsAndExcelFile() throws {
        let rows = [row("a", "2030-01-03", "run", pulse: 150, km: 10, min: 50, notes: "Hills & wind"),
                    row("b", "2030-01-02", "swim", pulse: nil, km: 2, min: 40),
                    row("c", "2030-01-01", "run", pulse: 130, km: nil, min: 30),
                    row("d", "2030-01-01", "walk", pulse: 90, km: 3, min: 20, extra: true)]
        XCTAssertEqual(DoneTable.sort(rows, by: .pulse, ascending: false).map(\.id), ["a", "c", "d", "b"], "empty last")
        XCTAssertEqual(DoneTable.sort(rows, by: .pulse, ascending: true).map(\.id), ["d", "c", "a", "b"], "empty last both ways")
        XCTAssertEqual(DoneTable.sort(rows, by: .date, ascending: true).map(\.id), ["c", "d", "b", "a"])
        XCTAssertEqual(DoneTable.filter(rows, search: "", sport: .run).map(\.id), ["a", "c"])
        XCTAssertEqual(DoneTable.filter(rows, search: "", sport: .extras).map(\.id), ["d"])
        XCTAssertEqual(DoneTable.filter(rows, search: "hills", sport: .all).map(\.id), ["a"])
        XCTAssertEqual(DoneTable.filter(rows, search: "january 2030 swim", sport: .all).map(\.id), ["b"])
        let t = DoneTable.totals(rows)
        XCTAssertEqual(t.minutes, 140); XCTAssertEqual(t.km, 15); XCTAssertEqual(t.pulse, 370.0 / 3)
        let zip = try ZipArchive(data: DoneTable.xlsx(rows))
        let sheet = try XCTUnwrap(zip.text("xl/worksheets/sheet1.xml"))
        XCTAssertTrue(sheet.contains("Hills &amp; wind"))
        XCTAssertTrue(sheet.contains("<f>SUM(E2:E5)</f>"))
        XCTAssertTrue(sheet.contains("<c r=\"A1\"") && sheet.contains("<c r=\"J1\""), "headings in A1…J1")
        XCTAssertTrue(zip.has("xl/workbook.xml") && zip.has("[Content_Types].xml"))
    }
}
