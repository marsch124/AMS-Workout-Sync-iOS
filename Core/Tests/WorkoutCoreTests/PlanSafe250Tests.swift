import XCTest
@testable import WorkoutCore

/*
 * 2.50 (T8): Settings › "Your plan is safe" says safe only with proof — iCloud the same on all devices,
 * or a copy really saved in Dropbox. Every date here is invented.
 */
final class PlanSafe250Tests: XCTestCase {

    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return c
    }()

    /* Tuesday 15 Dec 2026, 10:00 in Stockholm. */
    private var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 10))! }
    private func daysAgo(_ d: Int) -> Date { cal.date(byAdding: .day, value: -d, to: now)! }

    private func facts(home: PlanSafety250.Home = .app, cloud: PlanSafety250.Cloud = .same, copies: Int = 4,
                       newest: String? = "2026-12-15", dropbox: PlanSafety250.DropboxCopy = .notUsed,
                       sheet: Date? = nil) -> PlanSafety250.Facts {
        .init(home: home, cloud: cloud, safetyCopies: copies, newestSafetyCopy: newest, dropbox: dropbox, spreadsheet: sheet)
    }

    private func state(_ f: PlanSafety250.Facts) -> PlanSafety250.State { PlanSafety250.state(f, now: now, calendar: cal) }

    // MARK: safe, with its proof

    func testInICloudWithATodaySafetyCopyIsSafe() {
        let s = state(facts())
        XCTAssertEqual(s, .safe(["In iCloud", "safety copy from today"]))
        XCTAssertEqual(PlanSafety250.title(s), "Your plan is safe")
        XCTAssertEqual(PlanSafety250.line(s), "In iCloud · safety copy from today")
    }

    /* Reviewer, 2.50: a Dropbox copy older than a week proves nothing about today's plan. */
    func testAnOldDropboxCopyIsNoProof() {
        let s = state(facts(cloud: .off, dropbox: .saved(daysAgo(30))))
        XCTAssertFalse(s.isSafe)
    }

    func testDropboxCopyAloneIsProofWhenICloudIsOff() {
        let s = state(facts(cloud: .off, newest: "2026-12-14", dropbox: .saved(daysAgo(3))))
        XCTAssertEqual(s, .safe(["copy in Dropbox from 12 Dec", "safety copy from yesterday"]))
    }

    func testNoSafetyCopyNamesTheSpreadsheetCopyInstead() {
        XCTAssertEqual(state(facts(copies: 0, newest: nil, sheet: daysAgo(2))), .safe(["In iCloud", "spreadsheet copy from 13 Dec"]))
    }

    // MARK: needs a look — each reason

    func testICloudOffAndOldSafetyCopy() {
        let s = state(facts(cloud: .off, newest: "2026-12-06"))
        XCTAssertEqual(s, .attention("iCloud is off and the newest safety copy is 9 days old. Sign in to iCloud on this device, then open the app again."))
        XCTAssertEqual(PlanSafety250.title(s), "Your plan needs a look")
        // 2.51.1: the line never repeats the title.
        XCTAssertFalse(PlanSafety250.line(s).contains("needs a look"))
        XCTAssertFalse(s.isSafe)
    }

    func testICloudOffWithFreshCopySaysOnlyOnThisDevice() {
        XCTAssertEqual(state(facts(cloud: .off)), .attention("iCloud is off and your copies are only on this device. Sign in to iCloud on this device, then open the app again."))
    }

    func testICloudProblemAndNoSafetyCopy() {
        XCTAssertEqual(state(facts(cloud: .trouble("Two different plans"), copies: 0, newest: nil)),
                       .attention("iCloud has a problem and there is no safety copy yet. Open iCloud on the next page to see what it needs."))
    }

    func testFailedDropboxCopyIsNotProof() {
        XCTAssertEqual(state(facts(cloud: .off, dropbox: .failed(daysAgo(1)))),
                       .attention("iCloud is off, the copy in Dropbox could not be saved and your copies are only on this device. Sign in to iCloud on this device, then open the app again."))
    }

    func testDropboxNotYetSavedIsNotProof() {
        XCTAssertFalse(state(facts(cloud: .off, dropbox: .notYet)).isSafe)
    }

    // MARK: not known

    func testICloudStillOnItsWayIsNotCheckedYet() {
        let s = state(facts(cloud: .onItsWay))
        XCTAssertEqual(s, .unknown("iCloud is still sending your plan. Nothing to do: the app checks again by itself."))
        XCTAssertEqual(PlanSafety250.title(s), "Not checked yet")
        XCTAssertFalse(PlanSafety250.line(s).contains("Not checked yet"))
    }

    func testPlanInExcelOrNotArrivedCannotBeChecked() {
        XCTAssertEqual(state(facts(home: .excel)),
                       .unknown("Your plan lives in the Excel file in Dropbox, so the app cannot check its copies"))
        XCTAssertEqual(state(facts(home: .notHereYet)), .unknown("Your plan has not arrived on this device yet"))
    }
}
