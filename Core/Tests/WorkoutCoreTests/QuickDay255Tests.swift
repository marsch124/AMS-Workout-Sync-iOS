import XCTest
@testable import WorkoutCore

/* 2.55: the quick date sums give exactly what the calendar gives, and refuse exactly what it refuses. */
final class QuickDay255Tests: XCTestCase {
    func testSameAsTheCalendar() {
        func slowKey(_ d: Date) -> String {
            let c = utc.dateComponents([.year, .month, .day], from: d)
            return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
        }
        // Every day of 1999 to 2041, then every 97th day from 1601 to 2500.
        for n in Array(10_592...26_000) + Array(stride(from: -134_000, to: 193_000, by: 97)) {
            let date = Date(timeIntervalSince1970: Double(n) * 86400), key = slowKey(date)
            XCTAssertEqual(dayKey(date), key)
            XCTAssertEqual(dayKey(date.addingTimeInterval(86399)), key)
            XCTAssertEqual(parseDayKey(key), date)
            let back = (utc.component(.weekday, from: date) + 5) % 7
            XCTAssertEqual(PlanView.weekStart(key), slowKey(date.addingTimeInterval(Double(-back) * 86400)))
            XCTAssertEqual(PlanView.addDays(key, 40), slowKey(date.addingTimeInterval(40 * 86400)))
        }
        for odd in ["", "x", "2026-02-29", "2024-02-29", "2026-13-01", "2026-00-10", "2026-04-31", "2026-12-00", " 2026-12-25 ",
                    "2026-12-25T10", "2026-1-5", "26-12-25", "2026/12/25", "0999-01-01", "1500-02-29", "2026-12-255", "\u{0662}026-12-25"] {
            XCTAssertEqual(parseDayKey(odd), parseDayKeySlowly(odd), odd)
        }
        XCTAssertNil(parseDayKey(nil))
    }
}
