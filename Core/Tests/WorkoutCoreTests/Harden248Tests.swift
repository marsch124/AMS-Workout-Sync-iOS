import XCTest
@testable import WorkoutCore

/*
 * 2.48, the connections round: one small test per new rule.
 * All plans and numbers here are invented.
 */
final class Harden248Tests: XCTestCase {

    private let bike12 = "Weekly Schedules!6"
    private let run13 = "Weekly Schedules!7"
    private let t0 = 1_789_000_000.0
    private func at(_ s: Double) -> Date { Date(timeIntervalSince1970: t0 + s) }

    private func base() throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        return try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16", now: at(0)).book
    }

    private func edit(_ book: inout PlanBook, _ key: String, minutes: Double, _ s: Double) throws {
        var d = try XCTUnwrap(book.draft(of: key))
        d.minutes = minutes
        try book.change(key, to: d, now: at(s))
    }

    private func log(_ book: inout PlanBook, _ key: String, _ minutes: String, _ s: Double) throws {
        let w = try XCTUnwrap(book.session(key))
        var e = LogEntry(); e.actualDuration = minutes
        try book.apply(QueuedEntry(workout: w, entry: e, now: at(s)), now: at(s))
    }

    // MARK: 1. the plan's change marks never go backwards

    func testAnEditWithAClockTenMinutesBehindStillWins() throws {
        // The Mac's clock is 20 minutes ahead: its edit and its log carry the mark 20:00.
        var mac = try base()
        try edit(&mac, bike12, minutes: 40, 1200)
        try log(&mac, run13, "30", 1200)

        // The iPhone takes that in, and then he corrects both there — its clock says 10:00, ten minutes behind the mark.
        var phone = try BookMerge.merged(try base(), mac)
        try edit(&phone, bike12, minutes: 55, 600)
        try log(&phone, run13, "45", 600)

        // The marks moved forward, by the smallest step.
        XCTAssertEqual(phone.stamps[bike12].map(PlanBook.ms), PlanBook.ms(at(1200)) + 1)
        XCTAssertEqual(phone.stamps["log:" + run13].map(PlanBook.ms), PlanBook.ms(at(1200)) + 1)

        // At the next meeting the correction stays, whichever copy is named first.
        for all in [try BookMerge.merged(mac, phone), try BookMerge.merged(phone, mac)] {
            XCTAssertEqual(all.draft(of: bike12)?.minutes, 55)
            XCTAssertEqual(all.session(run13)?.results["actualDuration"]?.text, "45")
        }

        // Taking a session out with the late clock holds too.
        var gone = phone
        try gone.remove(bike12, now: at(300))
        XCTAssertNil(try BookMerge.merged(mac, gone).session(bike12))

        // The file is the same as before: an older version reads it.
        XCTAssertEqual(try PlanBook.decoded(phone.encoded()).stamps[bike12], phone.stamps[bike12])
    }

    // MARK: 2. Garmin: an error answer is never "no data"

    func testOnlyAListOfActivitiesCountsAsOne() {
        XCTAssertTrue(GarminActivity.isActivityList(nil), "no content: no activities")
        XCTAssertTrue(GarminActivity.isActivityList([Any]()))
        XCTAssertTrue(GarminActivity.isActivityList([["activityId": 1]]))
        XCTAssertTrue(GarminActivity.isActivityList(["activityList": [["activityId": 1]]]))
        XCTAssertTrue(GarminActivity.isActivityList(["activities": [Any]()]))
        // An error text, in any wrapping, is not a list.
        XCTAssertFalse(GarminActivity.isActivityList(["message": "Too many requests"]))
        XCTAssertFalse(GarminActivity.isActivityList(["error": ["code": 500]]))
        XCTAssertFalse(GarminActivity.isActivityList(["oops"]))
    }

    func testAfterAFailedReadTheNextComesAfterTwoMinutes() {
        let now = at(0)
        let mark = GarminMorning.triedMark(afterFailureAt: now)
        XCTAssertFalse(GarminMorning.mayRead(lastTried: mark, now: now.addingTimeInterval(60)))
        XCTAssertTrue(GarminMorning.mayRead(lastTried: mark, now: now.addingTimeInterval(GarminMorning.retryAfterFailure)))
        // A good read still waits the half hour.
        XCTAssertFalse(GarminMorning.mayRead(lastTried: now, now: now.addingTimeInterval(GarminMorning.retryAfterFailure)))
    }

    // MARK: 6. Claude: a refused question gets a plain word

    private func body(_ type: String, _ message: String) -> Data {
        try! JSONSerialization.data(withJSONObject: ["type": "error", "error": ["type": type, "message": message]])
    }

    func testAModelThatIsGoneIsSaidInPlainWords() {
        XCTAssertEqual(ClaudeTrouble.read(status: 404, body: body("not_found_error", "model: invented-model")), .notUnderstood)
        XCTAssertEqual(ClaudeTrouble.read(status: 400, body: body("invalid_request_error", "model: invented-model is not supported")), .notUnderstood)
        // One question that is too long is its own fault: never "update the app".
        XCTAssertNil(ClaudeTrouble.read(status: 400, body: body("invalid_request_error", "prompt is too long")))
        XCTAssertNil(ClaudeTrouble.read(status: 400, body: Data()))
        // An empty account answered as a bad request is still "no credit"; one question too large says nothing.
        XCTAssertEqual(ClaudeTrouble.read(status: 400, body: body("invalid_request_error", "Your credit balance is too low")), .noCredit)
        XCTAssertNil(ClaudeTrouble.read(status: 413, body: body("request_too_large", "too large")))
        let t = ClaudeTrouble.notUnderstood
        XCTAssertTrue(t.needsHim)
        for line in [t.pageLine, t.cardLine, t.restLine] {
            XCTAssertTrue(line.contains("Update the app"))
            for word in ["HTTP", "400", "404", "JSON", "request", "model"] { XCTAssertFalse(line.contains(word), word) }
        }
        XCTAssertEqual(ClaudeTrouble(rawValue: "notUnderstood"), .notUnderstood)
    }

    // MARK: 7. the month's cap: questions asked together

    func testQuestionsOnTheirWayCountAgainstTheCap() {
        let now = at(0)
        var meter = ClaudeMeter.fresh(now: now)
        meter.dollars = 11.90
        // Alone it may ask; with 0.10 or more already on its way it may not.
        XCTAssertTrue(meter.canSpend(reserved: 0, now: now))
        XCTAssertTrue(meter.canSpend(reserved: 0.05, now: now))
        XCTAssertFalse(meter.canSpend(reserved: 0.10, now: now))
        XCTAssertFalse(meter.canSpend(reserved: 0.50, now: now))
        // A negative figure never opens the cap.
        meter.dollars = 12.00
        XCTAssertFalse(meter.canSpend(reserved: -5, now: now))
    }

    func testAnAnswerWithoutItsUsageIsBookedAtACautiousGuess() throws {
        let question = try JSONSerialization.data(withJSONObject: ["max_tokens": 1200, "messages": [["role": "user", "content": String(repeating: "word ", count: 600)]]])
        let guess = ClaudeUsage.estimate(forBody: question)
        XCTAssertEqual(guess.output, 1200)
        XCTAssertEqual(guess.input, (question.count + 2) / 3)
        XCTAssertGreaterThan(guess.dollars, 0.02)
        // Unreadable: still never 0.
        XCTAssertGreaterThan(ClaudeUsage.estimate(forBody: Data("x".utf8)).dollars, 0)
        var meter = ClaudeMeter.fresh(now: at(0))
        meter.add(usage: guess, now: at(0))
        XCTAssertEqual(meter.dollars, guess.dollars, accuracy: 0.000001)
    }
}
