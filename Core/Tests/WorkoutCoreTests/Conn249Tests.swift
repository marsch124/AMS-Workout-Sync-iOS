import XCTest
@testable import WorkoutCore

/*
 * 2.49, lane "conn": the Connections page, the honest iCloud words, one Claude limit for all devices,
 * and the line on Today when Garmin was not read for over a day. One small test per rule.
 * Every time, sum and device here is invented.
 */
final class Conn249Tests: XCTestCase {

    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        return c
    }()

    /* Monday 14 Dec 2026, 09:00 in Stockholm. */
    private var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9))! }
    private func ago(hours: Double) -> Date { now.addingTimeInterval(-hours * 3600) }

    // MARK: 16. one row, one mark, the same words on every row

    func testOffSaysOffAndWhereToSwitchItOn() {
        let s = ConnectionState(isOn: false, offHint: "Switch it on in Settings › Garmin.", lastGood: ago(hours: 1))
        XCTAssertEqual(s.mark(now: now), .off)
        XCTAssertEqual(s.lines(now: now, calendar: cal), ["Off. Switch it on in Settings › Garmin."])
    }

    func testReadTodayIsFineAndSaysTheTime() {
        let s = ConnectionState(isOn: true, offHint: "", lastGood: ago(hours: 1.8))   // 07:12
        XCTAssertEqual(s.mark(now: now), .fine)
        XCTAssertEqual(s.lines(now: now, calendar: cal), ["Last read today 07:12"])
    }

    func testNotReadForOverADayIsTheGentleNoteWithTheDay() {
        let s = ConnectionState(isOn: true, offHint: "", lastGood: ago(hours: 24 * 4))   // Thursday 10 Dec
        XCTAssertEqual(s.mark(now: now), .note)
        XCTAssertEqual(s.lines(now: now, calendar: cal),
                       ["Last read Thu 10 Dec", "Not read for over a day. The app reads again by itself."])
    }

    func testAHiccupIsTheGentleNoteWithItsReason() {
        let s = ConnectionState(isOn: true, offHint: "", lastGood: ago(hours: 2),
                                problem: .passing("Garmin did not answer. The app tries again by itself."))
        XCTAssertEqual(s.mark(now: now), .note)
        XCTAssertEqual(s.lines(now: now, calendar: cal).last, "Garmin did not answer. The app tries again by itself.")
    }

    func testWhatOnlyHeCanSetRightIsNeedsYouEvenWhenReadToday() {
        let s = ConnectionState(isOn: true, offHint: "", lastGood: ago(hours: 1),
                                problem: .needsYou("Your Anthropic account has no credit left. Add credit at Anthropic."),
                                lastWord: "Last answered")
        XCTAssertEqual(s.mark(now: now), .needsYou)
        XCTAssertEqual(s.lines(now: now, calendar: cal),
                       ["Last answered today 08:00", "Your Anthropic account has no credit left. Add credit at Anthropic."])
    }

    func testNeverReadSaysSoAndIsNotGreen() {
        let s = ConnectionState(isOn: true, offHint: "")
        XCTAssertEqual(s.mark(now: now), .note)
        XCTAssertEqual(s.lines(now: now, calendar: cal), ["Not read yet. The app reads by itself."])
    }

    func testASourceWithoutAClockIsFineWhenOn() {
        let s = ConnectionState(isOn: true, offHint: "", timeless: true)
        XCTAssertEqual(s.mark(now: now), .fine)
        XCTAssertEqual(s.lines(now: now, calendar: cal), ["On"])
    }

    func testASlowSourceMayBeOlderThanADay() {
        // The gym file changes only when he trains there: a week is its rhythm.
        let s = ConnectionState(isOn: true, offHint: "", lastGood: ago(hours: 24 * 4), staleAfter: 7 * 86400)
        XCTAssertEqual(s.mark(now: now), .fine)
    }

    // MARK: 19. the line on Today

    func testGarminLineOnlyAfterMoreThanADay() {
        XCTAssertNil(ConnectionState.garminOldLine(on: true, lastGood: ago(hours: 23), now: now, calendar: cal))
        XCTAssertEqual(ConnectionState.garminOldLine(on: true, lastGood: ago(hours: 25), now: now, calendar: cal),
                       "Garmin not read since Sunday. Tap to see why.")
        XCTAssertEqual(ConnectionState.garminOldLine(on: true, lastGood: ago(hours: 24 * 4), now: now, calendar: cal),
                       "Garmin not read since Thursday. Tap to see why.")
    }

    func testGarminLineNeverWhenOffOrNeverRead() {
        XCTAssertNil(ConnectionState.garminOldLine(on: false, lastGood: ago(hours: 100), now: now, calendar: cal))
        XCTAssertNil(ConnectionState.garminOldLine(on: true, lastGood: nil, now: now, calendar: cal))
    }

    func testGarminLineOlderThanAWeekNamesTheDate() {
        XCTAssertEqual(ConnectionState.garminOldLine(on: true, lastGood: ago(hours: 24 * 11), now: now, calendar: cal),
                       "Garmin not read since Thu 3 Dec. Tap to see why.")
    }

    // MARK: 17. "Same on all devices" only when every shared file has gone up

    func testSameOnlyWhenEveryFileIsUploadedAndCurrent() {
        let files = [CloudUpload.File(name: "plan.json"), CloudUpload.File(name: "diary.json")]
        XCTAssertEqual(CloudUpload.truth(files), .same)
        XCTAssertEqual(CloudUpload.headline(.same), "Same on all devices")
    }

    func testTwoFilesNotUpYetAreTwoChangesWaiting() {
        let files = [CloudUpload.File(name: "plan.json", uploaded: false, uploading: true),
                     CloudUpload.File(name: "diary.json", uploaded: false),
                     CloudUpload.File(name: "coach.json")]
        let truth = CloudUpload.truth(files)
        XCTAssertEqual(truth, .sending(2))
        XCTAssertEqual(CloudUpload.headline(truth), "Waiting to send 2 changes to iCloud")
        XCTAssertEqual(CloudUpload.detail(truth, since: ago(hours: 0.5), now: now, device: "iPhone", calendar: cal),
                       "Waiting since 08:30. They go by themselves when iCloud takes them.")
        XCTAssertFalse(CloudUpload.needsYou(truth, since: ago(hours: 0.5), now: now))
    }

    func testICloudFullIsSaidInPlainWordsAndNeedsHimAtOnce() {
        XCTAssertEqual(CloudUpload.reason(domain: "NSCocoaErrorDomain", code: 4355), .full)
        let truth = CloudUpload.truth([CloudUpload.File(name: "plan.json", uploaded: false, error: .full)])
        XCTAssertEqual(CloudUpload.headline(truth), "iCloud is full")
        XCTAssertEqual(CloudUpload.detail(truth, since: ago(hours: 2), now: now, device: "iPhone", calendar: cal),
                       "1 change made on this iPhone waits here since 07:00. Free space in iCloud, and it goes by itself.")
        XCTAssertTrue(CloudUpload.needsYou(truth, since: ago(hours: 2), now: now))
    }

    func testNoConnectionPassesByItselfUntilADay() {
        XCTAssertEqual(CloudUpload.reason(domain: "NSURLErrorDomain", code: -1009), .offline)
        XCTAssertEqual(CloudUpload.reason(domain: "NSCocoaErrorDomain", code: 4356), .offline)
        XCTAssertEqual(CloudUpload.reason(domain: "NSCocoaErrorDomain", code: 4353), .other)
        let truth = CloudUpload.truth([CloudUpload.File(name: "plan.json", uploaded: false, error: .offline),
                                       CloudUpload.File(name: "diary.json", uploaded: false)])
        XCTAssertEqual(CloudUpload.headline(truth), "No connection")
        XCTAssertFalse(CloudUpload.needsYou(truth, since: ago(hours: 23), now: now))
        XCTAssertTrue(CloudUpload.needsYou(truth, since: ago(hours: 25), now: now))
        XCTAssertEqual(CloudUpload.detail(truth, since: ago(hours: 25), now: now, device: "Mac", calendar: cal),
                       "2 changes made on this Mac wait here since Sun 13 Dec, over a day. Check Wi-Fi or mobile data on this Mac.")
    }

    func testANewerFileStillOnItsWayDownIsNotTheSame() {
        let truth = CloudUpload.truth([CloudUpload.File(name: "plan.json", current: false), CloudUpload.File(name: "diary.json")])
        XCTAssertEqual(truth, .receiving(1))
        XCTAssertEqual(CloudUpload.headline(truth), "Fetching 1 change from iCloud")
        XCTAssertFalse(CloudUpload.needsYou(truth, since: nil, now: now))
    }

    // MARK: 18. one Claude limit for all devices

    private let december = "2026-12"
    private func meter(_ dollars: Double, month: String = "2026-12", answers: Int = 3) -> ClaudeMeter {
        ClaudeMeter(month: month, dollars: dollars, answers: answers)
    }

    func testTwoDevicesJoinToTheSameSumInBothOrders() {
        // Each device knows its own newest total, and an older one of the other.
        var phone = ClaudeSpendDoc()
        phone.setOwn(device: "phone", kind: "iPhone", meter: meter(2.10))
        phone.devices["mac"] = .init(month: december, dollars: 1.00, kind: "Mac")
        var mac = ClaudeSpendDoc()
        mac.setOwn(device: "mac", kind: "Mac", meter: meter(1.60))
        mac.devices["phone"] = .init(month: december, dollars: 0.40, kind: "iPhone")

        let a = ClaudeSpendDoc.joined([phone, mac], thisMonth: december)
        let b = ClaudeSpendDoc.joined([mac, phone], thisMonth: december)
        XCTAssertEqual(a, b)
        // Each device's own latest value: never one sum written over the other.
        XCTAssertEqual(a.devices["phone"]?.dollars, 2.10)
        XCTAssertEqual(a.devices["mac"]?.dollars, 1.60)
        XCTAssertEqual(a.total(own: meter(2.10), device: "phone", now: now, calendar: cal), 3.70, accuracy: 0.0001)
        XCTAssertEqual(a.total(own: meter(1.60), device: "mac", now: now, calendar: cal), 3.70, accuracy: 0.0001)
    }

    func testTheCapCountsAllDevicesTogether() {
        var doc = ClaudeSpendDoc()
        doc.devices["mac"] = .init(month: december, dollars: 6.00, kind: "Mac")
        doc.devices["pad"] = .init(month: december, dollars: 4.00, kind: "iPad")
        // Alone the iPhone is far from 12; together they are at 11.50, then over.
        XCTAssertTrue(doc.canSpend(own: meter(1.50), device: "phone", now: now, calendar: cal))
        XCTAssertFalse(doc.canSpend(own: meter(2.00), device: "phone", now: now, calendar: cal))
        XCTAssertFalse(doc.canSpend(own: meter(1.50), device: "phone", reserved: 0.60, now: now, calendar: cal))
    }

    func testOfflineTheDeviceUsesTheLastSumItKnewPlusItsOwnSpend() {
        // The last meeting: the Mac stood at 5.00. Since then no meeting; the iPhone goes on spending.
        var known = ClaudeSpendDoc()
        known.devices["mac"] = .init(month: december, dollars: 5.00, kind: "Mac")
        known.setOwn(device: "phone", kind: "iPhone", meter: meter(1.00))
        XCTAssertEqual(known.total(own: meter(6.50), device: "phone", now: now, calendar: cal), 11.50, accuracy: 0.0001)
        XCTAssertTrue(known.canSpend(own: meter(6.50), device: "phone", now: now, calendar: cal))
        XCTAssertFalse(known.canSpend(own: meter(7.00), device: "phone", now: now, calendar: cal))
    }

    func testANewMonthStartsFromNothingOnEveryDevice() {
        var doc = ClaudeSpendDoc()
        doc.devices["mac"] = .init(month: "2026-11", dollars: 11.00, kind: "Mac")
        // November's totals count for nothing in December, on the Mac's entry and on this device's own meter.
        XCTAssertEqual(doc.total(own: meter(9.00, month: "2026-11"), device: "phone", now: now, calendar: cal), 0)
        XCTAssertTrue(doc.canSpend(own: meter(9.00, month: "2026-11"), device: "phone", now: now, calendar: cal))
        // The Mac's first December entry (small) replaces its large November one.
        var newer = ClaudeSpendDoc()
        newer.devices["mac"] = .init(month: december, dollars: 0.20, kind: "Mac")
        XCTAssertEqual(ClaudeSpendDoc.joined([doc, newer], thisMonth: december).devices["mac"]?.dollars, 0.20)
        XCTAssertEqual(ClaudeSpendDoc.joined([newer, doc], thisMonth: december).devices["mac"]?.dollars, 0.20)
    }

    func testAMonthThatHasNotBegunNeverHidesARealOne() {
        // A device whose clock stood in 2031 for a moment: its real December entry still wins.
        let wrong = ClaudeSpendDoc(devices: ["mac": .init(month: "2031-01", dollars: 0.10)])
        let real = ClaudeSpendDoc(devices: ["mac": .init(month: december, dollars: 3.00)])
        XCTAssertEqual(ClaudeSpendDoc.joined([wrong, real], thisMonth: december).devices["mac"]?.dollars, 3.00)
        XCTAssertEqual(ClaudeSpendDoc.joined([real, wrong], thisMonth: december).devices["mac"]?.dollars, 3.00)
    }

    func testAFileFromAnOlderBuildWithoutTheNewPartReadsAsNothingSpentElsewhere() throws {
        // No "devices" at all, an empty file, and an entry with half its keys: none is "unreadable".
        for text in ["{}", "{\"format\":1}", "{\"format\":1,\"devices\":{}}", "{\"devices\":{\"mac\":{\"dollars\":2.5}}}",
                     "{\"format\":1,\"devices\":{\"mac\":{\"month\":\"2026-12\"}},\"later\":true}"] {
            let doc = try ClaudeSpendDoc.decoded(Data(text.utf8))
            XCTAssertEqual(doc.total(own: meter(4.20), device: "phone", now: now, calendar: cal), 4.20, accuracy: 0.0001, text)
        }
        // And what this build writes reads back the same.
        var doc = ClaudeSpendDoc()
        doc.setOwn(device: "phone", kind: "iPhone", meter: meter(4.20))
        XCTAssertEqual(try ClaudeSpendDoc.decoded(try doc.encoded()), doc)
    }

    func testAMeetingWritesUpOnlyWhatICloudLacksAndNeverOverANewerApp() {
        var local = ClaudeSpendDoc()
        local.setOwn(device: "phone", kind: "iPhone", meter: meter(2.10))
        let cloud = ClaudeSpendDoc(devices: ["mac": .init(month: december, dollars: 1.60, kind: "Mac")])
        let join = ClaudeSpendDoc.join(local: local, cloud: [cloud], cloudFileThere: true, thisMonth: december)
        XCTAssertTrue(join.changesLocal)
        XCTAssertTrue(join.changesCloud)
        // The next meeting has nothing to do.
        let again = ClaudeSpendDoc.join(local: join.doc, cloud: [join.doc], cloudFileThere: true, thisMonth: december)
        XCTAssertFalse(again.changesLocal)
        XCTAssertFalse(again.changesCloud)
        // A file from a newer app is read for the sum, never written over.
        let future = ClaudeSpendDoc(format: 2, devices: cloud.devices)
        let careful = ClaudeSpendDoc.join(local: local, cloud: [future], cloudFileThere: true, thisMonth: december)
        XCTAssertFalse(careful.changesCloud)
        XCTAssertEqual(careful.doc.devices["mac"]?.dollars, 1.60)
    }

    func testTheLinesInSettings() {
        var doc = ClaudeSpendDoc()
        doc.devices["mac"] = .init(month: december, dollars: 1.60, kind: "Mac")
        doc.devices["pad"] = .init(month: december, dollars: 0.50, kind: "iPad")
        doc.devices["old"] = .init(month: "2026-11", dollars: 9.00, kind: "Mac")
        let total = doc.total(own: meter(2.10), device: "phone", now: now, calendar: cal)
        XCTAssertEqual(ClaudeSpendDoc.monthLine(total: total), "This month: 4.20 of 12 US dollars, all devices")
        XCTAssertEqual(doc.partsLine(own: meter(2.10), device: "phone", kind: "iPhone", now: now, calendar: cal),
                       "Of that: this iPhone 2.10, Mac 1.60, iPad 0.50.")
    }
}
