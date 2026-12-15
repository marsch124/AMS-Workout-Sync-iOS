import XCTest
@testable import WorkoutCore

/*
 * 2.42: the Coach chat on every device (CoachDoc), the Sunday check-in, and
 * questions from a session's page. Invented data only.
 */
final class Coach242Tests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_796_000_000)

    private func msg(_ text: String, _ s: Double, role: CoachMessage.Role = .you, id: UUID = UUID(), card: CoachCard? = nil) -> CoachMessage {
        CoachMessage(id: id, role: role, text: text, at: t0.addingTimeInterval(s), card: card)
    }

    private func card(_ state: CoachCard.State) -> CoachCard {
        CoachCard(headline: "Thu bike 60 → 40 min", moves: [], rows: [], broken: nil, snapshot: [], state: state)
    }

    // MARK: A. the chat on every device

    func testMergeIsAUnionInTimeOrderTheSameEitherWayRound() {
        let a = CoachDoc(messages: [msg("iPhone 1", 1), msg("iPhone 2", 5)])
        let b = CoachDoc(messages: [msg("Mac 1", 3)])
        let ab = CoachDoc.merged(a, b), ba = CoachDoc.merged(b, a)
        XCTAssertEqual(ab, ba)
        XCTAssertEqual(ab.messages.map(\.text), ["iPhone 1", "Mac 1", "iPhone 2"])
    }

    func testMergeKeepsTheNewest60() {
        let a = CoachDoc(messages: (0..<50).map { msg("a\($0)", Double($0) * 2) })
        let b = CoachDoc(messages: (0..<50).map { msg("b\($0)", Double($0) * 2 + 1) })
        let m = CoachDoc.merged(a, b)
        XCTAssertEqual(m.messages.count, CoachDoc.kept)
        XCTAssertEqual(m.messages.last?.text, "b49")
        XCTAssertEqual(m.messages.first?.text, "a20")
    }

    func testCardStateNewestWinsAndAppliedBeatsOpen() {
        let id = UUID()
        let open = msg("card", 1, role: .coach, id: id, card: card(.open))
        var applied = open
        applied.card?.state = .applied
        applied.card?.appliedOn = "Mac"
        applied.changedAt = t0.addingTimeInterval(100)
        let m = CoachDoc.merged(CoachDoc(messages: [open]), CoachDoc(messages: [applied]))
        XCTAssertEqual(m.messages.count, 1)
        XCTAssertEqual(m.messages[0].card?.state, .applied)
        XCTAssertEqual(m.messages[0].card?.appliedOn, "Mac")
        // Undone later on the iPhone beats applied.
        var undone = applied
        undone.card?.state = .undone
        undone.changedAt = t0.addingTimeInterval(200)
        XCTAssertEqual(CoachDoc.merged(CoachDoc(messages: [undone]), CoachDoc(messages: [applied])).messages[0].card?.state, .undone)
        // Same mark: the one further along wins, either way round.
        var cancelled = open
        cancelled.card?.state = .cancelled
        XCTAssertEqual(CoachDoc.merged(CoachDoc(messages: [open]), CoachDoc(messages: [cancelled])).messages[0].card?.state, .cancelled)
        XCTAssertEqual(CoachDoc.merged(CoachDoc(messages: [cancelled]), CoachDoc(messages: [open])).messages[0].card?.state, .cancelled)
    }

    func testALateCancelNeverHidesAnApply() {
        let id = UUID()
        var applied = msg("card", 1, role: .coach, id: id, card: card(.applied))
        applied.card?.changeIDs = ["c1"]
        applied.changedAt = t0.addingTimeInterval(10)
        var cancelled = msg("card", 1, role: .coach, id: id, card: card(.cancelled))
        cancelled.changedAt = t0.addingTimeInterval(40)   // the iPhone had not seen the Apply yet
        XCTAssertEqual(CoachDoc.merged(CoachDoc(messages: [applied]), CoachDoc(messages: [cancelled])).messages[0].card?.state, .applied)
        XCTAssertEqual(CoachDoc.merged(CoachDoc(messages: [cancelled]), CoachDoc(messages: [applied])).messages[0].card?.state, .applied)
    }

    func testAMessageReadBackEqualsTheOneWritten() throws {
        var doc = CoachDoc()
        doc.put(CoachMessage(role: .you, text: "Now", at: Date(timeIntervalSince1970: 1_796_000_000.123456789)))
        doc.clear(now: Date(timeIntervalSince1970: 1_796_000_000.987654321))
        let back = try CoachDoc.decoded(try doc.encoded())
        XCTAssertEqual(back, doc, "else the file is written again at every meeting")
        XCTAssertFalse(CoachDoc.join(local: doc, cloud: [back], cloudFileThere: true).changesCloud)
    }

    func testNewChatHidesEverywhereAndNeverComesBack() {
        var mac = CoachDoc(messages: [msg("old", 1), msg("older", 0)])
        let phone = mac
        mac.clear(now: t0.addingTimeInterval(10))
        mac.put(msg("new on Mac", 20))
        let joined = CoachDoc.merged(phone, mac)
        XCTAssertEqual(joined.visible.map(\.text), ["new on Mac"])
        XCTAssertEqual(joined.messages.count, 3, "nothing is deleted: the old ones only hide")
        XCTAssertEqual(joined.clearedBefore, t0.addingTimeInterval(10))
    }

    func testAFileFromANewerAppIsNeverWrittenOver() throws {
        var newer = CoachDoc(messages: [msg("x", 1)])
        newer.format = 2
        let j = CoachDoc.join(local: CoachDoc(messages: [msg("mine", 2)]), cloud: [newer], cloudFileThere: true)
        XCTAssertTrue(j.newerApp)
        XCTAssertFalse(j.changesCloud)
    }

    func testAnUnreadableMessageIsPassedOverNotTheWholeFile() throws {
        let good = try CoachDoc(messages: [msg("kept", 1)]).encoded()
        var root = try XCTUnwrap(JSONSerialization.jsonObject(with: good) as? [String: Any])
        var list = try XCTUnwrap(root["messages"] as? [[String: Any]])
        list.append(["id": "not-a-uuid", "role": "robot"])
        root["messages"] = list
        root["somethingNew"] = 1
        let doc = try CoachDoc.decoded(try JSONSerialization.data(withJSONObject: root))
        XCTAssertEqual(doc.messages.map(\.text), ["kept"])
    }

    func testOldDeviceChatIsTakenOverOnce() {
        let old = [msg("asked on the Mac in 2.41", 1)]
        let shared = CoachDoc(messages: [msg("asked on the iPhone", 2)])
        let taken = CoachDoc.takingOver(old, into: shared)
        XCTAssertEqual(taken.messages.map(\.text), ["asked on the Mac in 2.41", "asked on the iPhone"])
        XCTAssertEqual(CoachDoc.takingOver(old, into: taken), taken, "taking over twice changes nothing")
    }

    /* Two devices, two folders standing for their iCloud views, one file passed between them. */
    func testTwoDevicesMeetThroughTheFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("coach242-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent(CoachDoc.fileName)
        func meet(_ local: CoachDoc) -> CoachDoc {
            var cloud: [CoachDoc] = [], there = false
            if case .found(let data, _, _) = CloudFiles.read(file), let d = try? CoachDoc.decoded(data) { cloud = [d]; there = true }
            let j = CoachDoc.join(local: local, cloud: cloud, cloudFileThere: there)
            if j.changesCloud { CloudFiles.write(try! j.doc.encoded(), to: file) }
            return j.doc
        }
        XCTAssertEqual(CloudFiles.read(file), .absent)
        let id = UUID()
        var phone = CoachDoc(messages: [msg("How did my week go?", 1), msg("Well.", 2, role: .coach, id: id, card: card(.open))])
        phone = meet(phone)
        var mac = meet(CoachDoc())
        XCTAssertEqual(mac.visible.count, 2, "the Mac shows the iPhone's chat")
        // Apply on the Mac, a new question on the iPhone, before they meet again.
        var m = mac.messages[1]; m.card?.state = .applied; m.card?.changeIDs = ["c1"]; m.changedAt = t0.addingTimeInterval(50)
        mac.put(m)
        phone.put(msg("And Saturday?", 60))
        mac = meet(mac)
        phone = meet(phone)
        mac = meet(mac)
        XCTAssertEqual(phone, mac)
        XCTAssertEqual(phone.visible.map(\.text), ["How did my week go?", "Well.", "And Saturday?"])
        XCTAssertEqual(phone.messages.first { $0.id == id }?.card?.changeIDs, ["c1"])
    }

    // MARK: Undo on another device

    private func book() throws -> PlanBook {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/plan", withExtension: "xlsx"))
        return try PlanImport.read(try Data(contentsOf: url), fileName: "plan.xlsx", today: "2026-09-16",
                                   now: Date(timeIntervalSince1970: 1_789_000_000)).book
    }

    func testUndoOnlyWhereThePlanWithTheChangeHasArrived() throws {
        let before = try book()
        var after = before
        let input = RuleBook.input(book: before, today: "2026-09-16")
        let s = try XCTUnwrap(input.sessions.first { $0.counts && $0.status == .open && $0.day >= "2026-09-16" && $0.plannedMin >= 30 })
        let ids = try SuggestionApply.take([.shorten(session: s.id, minutes: s.plannedMin - 10)], input: input, to: &after, why: "Coach: test")
        var c = card(.applied)
        c.changeIDs = ids
        XCTAssertEqual(c.undoReadiness(in: after), .ready)
        XCTAssertEqual(c.undoReadiness(in: before), .notArrived, "the other device's plan has not caught up: no Undo")
        var undone = after
        for id in ids { try undone.undo(id) }
        XCTAssertEqual(c.undoReadiness(in: undone), .undoneElsewhere)
    }

    // MARK: B. Sunday check-in

    func testCheckinIdComesFromTheWeekSoTwoDevicesKeepOne() {
        XCTAssertEqual(CoachCheckin.id(week: "2026-12-07"), CoachCheckin.id(week: "2026-12-07"))
        XCTAssertNotEqual(CoachCheckin.id(week: "2026-12-07"), CoachCheckin.id(week: "2026-12-14"))
        let fromPhone = CoachCheckin.message(week: "2026-12-07", text: "From the iPhone", card: nil, at: t0)
        let fromMac = CoachCheckin.message(week: "2026-12-07", text: "From the Mac, a little later", card: nil, at: t0.addingTimeInterval(30))
        let a = CoachDoc.merged(CoachDoc(messages: [fromPhone]), CoachDoc(messages: [fromMac]))
        let b = CoachDoc.merged(CoachDoc(messages: [fromMac]), CoachDoc(messages: [fromPhone]))
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.messages.count, 1)
        XCTAssertNotNil(a.checkin(week: "2026-12-07"))
    }

    func testTheDotGoesOnceReadOnAnyDevice() {
        var phone = CoachDoc(messages: [CoachCheckin.message(week: "2026-12-07", text: "x", card: nil, at: t0)])
        XCTAssertEqual(phone.unreadCheckin, "2026-12-07")
        var mac = phone
        mac.markSeen("2026-12-07")
        phone = CoachDoc.merged(phone, mac)
        XCTAssertNil(phone.unreadCheckin)
    }

    func testWhoWritesItAndWhen() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        func at(_ y: Int, _ mo: Int, _ d: Int, _ h: Int) -> Date { cal.date(from: DateComponents(year: y, month: mo, day: d, hour: h))! }
        // Sun 13 Dec 2026 18:00: the iPhone writes, the Mac waits; Monday 07:00 the Mac may; Tuesday nobody.
        XCTAssertTrue(CoachCheckin.due(now: at(2026, 12, 13, 18), isPhone: true, calendar: cal))
        XCTAssertFalse(CoachCheckin.due(now: at(2026, 12, 13, 18), isPhone: false, calendar: cal))
        XCTAssertTrue(CoachCheckin.due(now: at(2026, 12, 14, 7), isPhone: false, calendar: cal))
        XCTAssertFalse(CoachCheckin.due(now: at(2026, 12, 13, 16), isPhone: true, calendar: cal))
        XCTAssertFalse(CoachCheckin.due(now: at(2026, 12, 15, 9), isPhone: true, calendar: cal))
    }

    func testSkipsSayWhyOnlyWhenHeCanDoSomething() {
        XCTAssertEqual(CoachCheckin.skip(switchOn: false, claudeOn: true, capReached: true, hasPlan: true), .switchOff)
        XCTAssertNil(CoachCheckin.Skip.switchOff.words)
        XCTAssertEqual(CoachCheckin.skip(switchOn: true, claudeOn: true, capReached: true, hasPlan: true), .capReached)
        XCTAssertNotNil(CoachCheckin.Skip.capReached.words)
        XCTAssertEqual(CoachCheckin.skip(switchOn: true, claudeOn: true, capReached: false, hasPlan: false), .noPlan)
        XCTAssertNil(CoachCheckin.skip(switchOn: true, claudeOn: true, capReached: false, hasPlan: true))
    }

    func testUnwellOrPainMeansLighterOnly() throws {
        XCTAssertTrue(CoachCheckin.lighterOnly(unwellToday: true, recentNotes: []))
        XCTAssertTrue(CoachCheckin.lighterOnly(unwellToday: false, recentNotes: ["knee pain after the run"]))
        XCTAssertFalse(CoachCheckin.lighterOnly(unwellToday: false, recentNotes: ["felt strong"]))
        let f = Fixture.standard()
        let input = f.input(Fixture.day(2, 6))
        let next = Fixture.day(3, 0)
        let ride = f.id(3, "Long ride")
        let longer = CoachCheckin.card(headline: "x", moves: [.lengthen(session: ride, minutes: 120)], input: input, why: nil,
                                       nextMonday: next, lighter: true)
        XCTAssertNotNil(longer.broken)
        XCTAssertTrue(CoachCheckin.problem([.lengthen(session: ride, minutes: 120)], input: input, nextMonday: next, lighter: true)?
            .contains("not well or sore") ?? false)
        XCTAssertFalse(longer.canApply)
        XCTAssertNil(CoachCheckin.problem([.shorten(session: ride, minutes: 60)], input: input, nextMonday: next, lighter: true))
        XCTAssertTrue(CoachCheckin.question(nextMonday: next, cardAllowed: true, lighter: true).contains("lighter only"))
    }

    func testTheCheckinOnlyChangesNextWeek() {
        let f = Fixture.standard()
        let input = f.input(Fixture.day(2, 6))
        let thisWeek = f.id(2, "Long ride"), nextWeek = f.id(3, "Long ride"), later = f.sessions.first { $0.originalWeek == 4 && $0.plannedMin >= 40 }!.id
        let next = Fixture.day(3, 0)
        XCTAssertNil(CoachCheckin.problem([.shorten(session: nextWeek, minutes: 60)], input: input, nextMonday: next, lighter: false))
        XCTAssertNotNil(CoachCheckin.problem([.shorten(session: thisWeek, minutes: 60)], input: input, nextMonday: next, lighter: false))
        XCTAssertNotNil(CoachCheckin.problem([.shorten(session: later, minutes: 20)], input: input, nextMonday: next, lighter: false))
        XCTAssertNotNil(CoachCheckin.problem([.extraRestDay(day: Fixture.day(4, 2))], input: input, nextMonday: next, lighter: false))
    }

    func testRaceOrTaperWeekGetsWordsOnly() {
        var f = Fixture.standard()
        f.weeks[2].isTaper = true
        let input = f.input(Fixture.day(2, 6))
        XCTAssertFalse(CoachCheckin.cardAllowed(input: input, nextMonday: Fixture.day(3, 0)))
        XCTAssertTrue(CoachCheckin.cardAllowed(input: input, nextMonday: Fixture.day(2, 0)))
        XCTAssertTrue(CoachCheckin.question(nextMonday: Fixture.day(3, 0), cardAllowed: false, lighter: false).contains("no change card"))
    }

    func testClaudeSeesItsOwnCheckinInTheNextTurns() {
        let checkin = CoachCheckin.message(week: "2026-12-07", text: "Your week was good.", card: nil, at: t0)
        let chat = [checkin, msg("Why shorten Monday?", 10)]
        let turns = ClaudeCoach.turns(chat)
        XCTAssertEqual(turns.map(\.role), [.you, .coach, .you])
        XCTAssertEqual(turns[0].text, CoachCheckin.standIn)
        XCTAssertEqual(turns[1].text, "Your week was good.")
    }

    // MARK: C. asking from a session

    func testChipsPerSessionState() {
        XCTAssertEqual(CoachAsk.chips(.open), [CoachAsk.howToDo, CoachAsk.lighter, CoachAsk.moveIt])
        XCTAssertEqual(CoachAsk.chips(.done), [CoachAsk.howDidItGo])
        XCTAssertEqual(CoachAsk.chips(.missed), [CoachAsk.missedOne])
        XCTAssertEqual(CoachAsk.state(day: "2026-12-08", today: "2026-12-10", done: false, missed: false), .past)
        XCTAssertEqual(CoachAsk.state(day: "2026-12-10", today: "2026-12-10", done: false, missed: false), .open)
        XCTAssertEqual(CoachAsk.state(day: "2026-12-08", today: "2026-12-10", done: true, missed: false), .done)
    }

    func testTheSessionGoesByKeyNeverItsTitle() {
        let about = CoachAsk.about(key: "2026-12-08#2", day: "2026-12-08", sport: "Run", plannedMinutes: 50, zone: "Z2",
                                   state: .done, figures: [("Duration", "45:10"), ("Effort", "6 / 10")])
        XCTAssertTrue(about.contains("session 2026-12-08#2"))
        XCTAssertTrue(about.contains("50 min planned") && about.contains("Duration 45:10") && about.contains("Words only"))
        let m = CoachMessage(role: .you, text: CoachAsk.howDidItGo, about: about, aboutLabel: "Run · Tue 8 Dec")
        XCTAssertTrue(m.sentText.hasPrefix("[He is asking about session"))
        XCTAssertTrue(m.sentText.hasSuffix(CoachAsk.howDidItGo))
        let body = String(data: ClaudeCoach.body(chat: [m], background: ""), encoding: .utf8) ?? ""
        XCTAssertTrue(body.contains("2026-12-08#2"))
        XCTAssertFalse(body.contains("Run · Tue 8 Dec"), "the label on screen is never sent")
        let open = CoachAsk.about(key: "k", day: "2026-12-12", sport: "Bike", plannedMinutes: 60, zone: nil, state: .open, figures: [])
        XCTAssertFalse(open.contains("Words only"))
    }
}
