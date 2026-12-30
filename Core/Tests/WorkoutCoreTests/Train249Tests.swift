import XCTest
@testable import WorkoutCore

/* 2.49, the train lane: what easy means, the week-jump card, the "still sore?" follow-up, old zones. Invented values only. */
final class Train249Tests: XCTestCase {
    private func d(_ week: Int, _ weekday: Int) -> String { Fixture.day(week, weekday) }

    // MARK: what "easy" means

    // MARK: the week jump

    /* Weeks 9–11 done with `did` minutes each, today Monday of week 13 … no: week 12 is easy. Weeks 9, 10, 11 load; 13 is the week judged, so 10, 11, 12. */
    private func jumpFixture(did: [Int: Int], planned: Int) -> Fixture {
        var f = Fixture()
        for w in 1...5 {
            // One 100-minute long ride and one 60-minute long run each week, the rest in one easy bike.
            f.addWeek(w, .load, [(1, .bike, "Easy spin", 40, "Z2", false),
                                 (5, .run, "Long run, relaxed", 60, "Z2", true),
                                 (6, .bike, "Long ride, even pace", 100, "Z2", true)])
        }
        for (w, minutes) in did {
            f.done(f.id(w, "Easy spin"), minutes)
            f.missed(f.id(w, "Long run")); f.missed(f.id(w, "Long ride"))
        }
        // Week 5 planned at `planned` minutes in all: the easy spin takes what the two long sessions (160) leave.
        f.sessions[f.index(f.id(5, "Easy spin"))].plannedMin = planned - 160
        return f
    }

    func testWeekJumpAt31PerCentNotAt29() {
        // Did 200 a week in weeks 2–4. 29 % above = 258, 31 % above = 262.
        let below = jumpFixture(did: [2: 200, 3: 200, 4: 200], planned: 258)
        XCTAssertEqual(below.input(d(5, 0)).weekJumpVerdict(), WeekJump.Verdict(planned: 258, mean: 200, weeks: 3))
        XCTAssertNil(below.suggest(d(5, 0)))

        let above = jumpFixture(did: [2: 200, 3: 200, 4: 200], planned: 262)
        let s = above.suggest(d(5, 0))
        XCTAssertEqual(s?.trigger, .weekJump)
        XCTAssertEqual(s?.headline, "Long sessions at 80 %: Sat run 60 → 50 min, Sun bike 100 → 80 min")
        XCTAssertEqual(s?.why, "Why: this week is 4h\u{00A0}20m. Your last three weeks averaged 3h\u{00A0}20m.")
        XCTAssertEqual(s?.moves, [.shorten(session: above.id(5, "Long run"), minutes: 50), .shorten(session: above.id(5, "Long ride"), minutes: 80)])
        XCTAssertEqual(s?.otherChoices.map(\.headline), ["Sat run: 60 → 50 min", "Sun bike: 100 → 80 min"])
    }

    func testWeekJumpFirstOpenedLaterInTheWeekAndOnlyOnce() {
        var f = jumpFixture(did: [2: 200, 3: 200, 4: 200], planned: 300)
        // First opened on Wednesday: still offered, for the long sessions still ahead.
        let s = f.suggest(d(5, 2))
        XCTAssertEqual(s?.trigger, .weekJump)
        // Kept: not again this week, and not for 14 days.
        var r = s!.record; r.answer = .keptPlan; r.answeredOn = d(5, 2)
        f.log = [r]
        XCTAssertNil(f.suggest(d(5, 3)))
    }

    func testWeekJumpSilentWithoutHistoryAndWhenTheDifferenceIsSmall() {
        // The plan's first weeks: no three finished weeks yet.
        var early = jumpFixture(did: [1: 100, 2: 100], planned: 300)
        early.sessions.removeAll { $0.originalWeek > 3 }
        XCTAssertNil(early.input(d(3, 0)).weekJumpVerdict())
        // Nothing logged in two of the three weeks: no verdict, no card.
        let thin = jumpFixture(did: [4: 100], planned: 300)
        XCTAssertNil(thin.input(d(5, 0)).weekJumpVerdict())
        XCTAssertNil(thin.suggest(d(5, 0)))
        // One week with nothing logged is left out; the other two are the mean.
        let two = jumpFixture(did: [2: 200, 4: 100], planned: 300)
        XCTAssertEqual(two.input(d(5, 0)).weekJumpVerdict(), WeekJump.Verdict(planned: 300, mean: 150, weeks: 2))
        XCTAssertEqual(two.suggest(d(5, 0))?.why, "Why: this week is 5h\u{00A0}00m. Your last two logged weeks averaged 2h\u{00A0}30m.")
        // 50 % more, but only 40 minutes: too small for a card.
        XCTAssertFalse(WeekJump.Verdict(planned: 120, mean: 80, weeks: 3).isJump)
        XCTAssertTrue(WeekJump.Verdict(planned: 125, mean: 80, weeks: 3).isJump)
    }

    func testWeekJumpSilentInAnEasyWeekAndOnTheWayBack() {
        var easy = jumpFixture(did: [2: 200, 3: 200, 4: 200], planned: 300)
        easy.weeks[4].tag = .easy
        XCTAssertNil(easy.suggest(d(5, 0)))
        var taper = jumpFixture(did: [2: 200, 3: 200, 4: 200], planned: 300)
        taper.weeks[4].isTaper = true
        XCTAssertNil(taper.suggest(d(5, 0)))

        // Sick in weeks 3 and 4: those weeks count with what he did in them. While he is sick the card stays away;
        // 2.56: once he is back there is no way back, and the card speaks as on any other day.
        let ill = jumpFixture(did: [2: 200, 3: 200, 4: 200], planned: 300)
        var input = ill.input(d(5, 0))
        input.sickDays = [d(3, 2), d(4, 1)]
        XCTAssertTrue(input.illnessWeek(3) && input.illnessWeek(4) && !input.illnessWeek(2))
        XCTAssertEqual(input.weekJumpVerdict(), WeekJump.Verdict(planned: 300, mean: 200, weeks: 3))
        XCTAssertNotNil(RuleBook.weekJump(input))
        input.health = RBHealthTaps(illSince: d(4, 6), illness: .belowNeck)
        XCTAssertNil(RuleBook.weekJump(input))
    }

    // MARK: still sore?

    func testTwoYesInARowMakeTheCardYesNoDoesNot() {
        var keep = SuggestionKeep()
        let mon = d(6, 0), tue = d(6, 1), wed = d(6, 2), thu = d(6, 3)
        keep.hurts("knee", session: "s1", on: mon)
        XCTAssertNil(keep.hurtFollowUp(on: mon), "not on the day of the tap")
        XCTAssertEqual(keep.hurtFollowUp(on: tue), .ask(place: "knee"))
        XCTAssertEqual(HurtFollowUp.question(place: "knee"), "Is your knee still sore?")
        XCTAssertEqual(HurtFollowUp.question(place: "achilles"), "Is your Achilles still sore?")

        // Yes, then No: a closing line, no card.
        var yesNo = keep
        XCTAssertTrue(yesNo.answerStillSore(true, on: tue))
        XCTAssertEqual(yesNo.hurtFollowUp(on: tue), .answered(["Noted. The app asks once more tomorrow morning."]))
        XCTAssertNil(yesNo.stillSore(on: tue))
        XCTAssertEqual(yesNo.hurtFollowUp(on: wed), .ask(place: "knee"))
        XCTAssertTrue(yesNo.answerStillSore(false, on: wed))
        XCTAssertEqual(yesNo.hurtFollowUp(on: wed), .answered(["Good. No more questions about it; your plan stays as it is."]))
        XCTAssertNil(yesNo.stillSore(on: wed))
        XCTAssertNil(yesNo.hurtFollowUp(on: thu))

        // Yes, then Yes: the physio line and the card.
        var yesYes = keep
        yesYes.answerStillSore(true, on: tue)
        yesYes.answerStillSore(true, on: wed)
        XCTAssertEqual(yesYes.stillSore(on: wed), HurtFollowUp.Sore(place: "knee", day: wed))
        guard case .answered(let lines)? = yesYes.hurtFollowUp(on: wed) else { return XCTFail() }
        XCTAssertEqual(lines.first, "Two days in a row: one for a physio.")
        XCTAssertNil(yesYes.hurtFollowUp(on: thu), "two mornings, never more")
        XCTAssertEqual(yesYes.stillSore(on: d(6, 4))?.day, wed, "the card may still come two days later")
        XCTAssertNil(yesYes.stillSore(on: d(6, 5)))
        XCTAssertFalse(yesYes.answerStillSore(true, on: thu), "no question open: nothing kept")

        // No on the first morning ends it.
        var no = keep
        no.answerStillSore(false, on: tue)
        XCTAssertNil(no.hurtFollowUp(on: wed))
        // Not opened on the first morning: asked once on the second; a Yes then is one Yes, no card.
        var late = keep
        XCTAssertEqual(late.hurtFollowUp(on: wed), .ask(place: "knee"))
        late.answerStillSore(true, on: wed)
        XCTAssertNil(late.stillSore(on: wed))
        // "Other" and "Nothing hurts" start no questions.
        var other = SuggestionKeep(); other.hurts("other", session: "s1", on: mon); other.hurts(nil, session: "s2", on: mon)
        XCTAssertNil(other.hurtFollowUp(on: tue))
    }

    /* 2.84: the ache or pain he notes does what the panel "Something hurts?" did. */
    func testAnAcheNotedMarksTheDayAndTakenBackUnmarksIt() throws {
        let mon = d(6, 0), tue = d(6, 1)
        var keep = SuggestionKeep()
        XCTAssertTrue(keep.ache("Knee", session: "a", on: mon))
        XCTAssertEqual(keep.hurtFollowUp(on: tue), .ask(place: "knee"))
        XCTAssertFalse(keep.ache("Knee", session: "a", on: tue), "only his words changed: no new mark")
        XCTAssertEqual(keep.hurtDays, [mon])
        // The marks survive the file, and a new plan.
        keep = try JSONDecoder().decode(SuggestionKeep.self, from: JSONEncoder().encode(keep))
        keep.belong(to: 1); keep.belong(to: 2)
        // Another place, or removed (also when it may mark nothing any more): no question.
        var foot = keep
        XCTAssertTrue(foot.ache("Foot", session: "a", on: tue))
        XCTAssertNil(foot.hurtFollowUp(on: tue)); XCTAssertEqual(foot.hurtDays, [])
        var gone = keep
        XCTAssertTrue(gone.ache(nil, session: "a", on: tue, marks: false))
        XCTAssertNil(gone.hurtFollowUp(on: tue))
        // Two sessions on one day: taking one back leaves the other's.
        XCTAssertTrue(keep.ache("Calf", session: "b", on: mon))
        XCTAssertEqual(keep.hurtFollowUp(on: tue), .ask(place: "calf"))
        XCTAssertTrue(keep.ache(nil, session: "b", on: mon))
        XCTAssertEqual(keep.hurtFollowUp(on: tue), .ask(place: "knee"))
        // Nothing marked: nothing made, nothing taken back. Later, when it may count, the same place does.
        var off = SuggestionKeep()
        XCTAssertFalse(off.ache("Knee", session: "a", on: mon, marks: false))
        XCTAssertFalse(off.ache(nil, session: "old", on: mon))
        XCTAssertTrue(off.ache("Knee", session: "a", on: mon))
    }

    func testStillSoreSwapsTheNextRunOfAnyKind() {
        var f = Fixture.standard(); f.allDone(before: d(6, 2))
        f.hurtDays = [d(6, 0)]
        var input = f.input(d(6, 2))
        XCTAssertNil(RuleBook.hurtsOn(input))
        input.stillSore = HurtFollowUp.Sore(place: "calf", day: d(6, 2))
        let s = RuleBook.suggest(input)
        // Wednesday's run with Z3 reps — not the easy run on Thursday.
        XCTAssertEqual(s?.trigger, .hurtsOn)
        XCTAssertEqual(s?.headline, "Wed run → easy spin, same minutes")
        XCTAssertEqual(s?.moves, [.makeEasier(session: f.id(6, "Run with short"), instead: .easySpin)])
        XCTAssertEqual(s?.why, "Why: your calf was still sore two mornings running. Two days in a row: one for a physio.")
        XCTAssertEqual(s?.otherChoices.map(\.headline), ["Wed run → row, same minutes, easy"])
        let after = try? RuleBook.apply(s!.moves, to: input.sessions, input: input)
        XCTAssertEqual(after?.first { $0.id == f.id(6, "Run with short") }?.plannedMin, 55, "the same length")
        // Once in 7 days.
        input.log = [s!.record]
        input.today = d(6, 3)
        XCTAssertNil(RuleBook.hurtsOn(input))
        // Another card was in the way on the day: offered the next day, but not three days on.
        input.log = []
        XCTAssertEqual(RuleBook.hurtsOn(input)?.first?.headline, "Thu run → easy spin, same minutes")
        input.today = d(6, 5)
        XCTAssertNil(RuleBook.hurtsOn(input))
    }

    // MARK: the keep, read by older builds

    func testNewCardsAreWrittenApartAndTheNewKeysAreOptional() throws {
        var keep = SuggestionKeep()
        func entry(_ t: RBTrigger, _ day: String) -> SuggestionEntry {
            SuggestionEntry(record: SuggestionRecord(day: day, trigger: t, step: 0, key: "k", headline: "h", why: "w", choices: [[]], tried: [],
                                                     sessions: [], closesOn: day))
        }
        keep.entries = [entry(.t1, "2030-01-07"), entry(.weekJump, "2030-01-08"), entry(.away, "2030-01-09"), entry(.hurtsOn, "2030-01-10")]
        keep.hurts("knee", session: "s", on: "2030-01-09")
        keep.answerStillSore(true, on: "2030-01-10")
        let data = try keep.encoded()
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        // What builds up to 2.48 read: only triggers they know.
        XCTAssertEqual((json["entries"] as? [[String: Any]])?.count, 1)
        let later = try XCTUnwrap(json["later"] as? [[String: Any]])
        XCTAssertEqual(later.count, 1)
        XCTAssertEqual(((later[0]["entry"] as? [String: Any])?["record"] as? [String: Any])?["trigger"] as? String, "AW")
        XCTAssertEqual((json["newer"] as? [[String: Any]])?.count, 2)
        // Read back: every card in its place, the answers kept.
        XCTAssertEqual(try SuggestionKeep.decoded(data), keep)

        // A card of a trigger this build does not know, under "newer": left out, the file still reads.
        var odd = json
        var newer = try XCTUnwrap(json["newer"] as? [[String: Any]])
        var e = try XCTUnwrap(newer[0]["entry"] as? [String: Any]); var r = try XCTUnwrap(e["record"] as? [String: Any])
        r["trigger"] = "ZZ"; e["record"] = r; newer[0]["entry"] = e; odd["newer"] = newer
        let read = try SuggestionKeep.decoded(JSONSerialization.data(withJSONObject: odd))
        XCTAssertEqual(read.entries.map(\.record.trigger), [.t1, .away, .hurtsOn])
        // A file from before 2.49 has neither key.
        XCTAssertEqual(try SuggestionKeep.decoded(Data("{\"format\":1}".utf8)).hurtStill, [:])
    }

    // MARK: old zones

    func testZonesOldAtTwelveWeeksPlusADayNotMinusADay() {
        let tests = [TestResult(name: "Test 1", dates: "05 Jan–07 Jan 2030", lthr: 158, ftp: 210, css: 110)]
        XCTAssertEqual(ZonesAge.lastDay(of: "05 Jan–07 Jan 2030"), "2030-01-07")
        XCTAssertEqual(ZonesAge.lastDay(of: "28 Dec 2029–02 Jan 2030"), "2030-01-02")
        XCTAssertEqual(ZonesAge.lastDay(of: "07 Jan 2030"), "2030-01-07")
        XCTAssertNil(ZonesAge.lastDay(of: "\u{2014}"))
        XCTAssertNil(ZonesAge.lastDay(of: ""))
        let day84 = PlanView.addDays("2030-01-07", 84)
        func note(_ today: String, _ sport: String = "run") -> String? { ZonesAge.note(sport: sport, tests: tests, illnesses: [], today: today) }
        XCTAssertNil(note(PlanView.addDays(day84, -1)))
        XCTAssertNil(note(day84), "12 weeks to the day is not older than 12 weeks")
        XCTAssertEqual(note(PlanView.addDays(day84, 1)), "Your run zones are from a test 12 weeks ago. Go by feel on easy days; a new test is worth it.")
        XCTAssertEqual(note(PlanView.addDays(day84, 14), "brick"), "Your bike zones are from a test 14 weeks ago. Go by feel on easy days; a new test is worth it.")
        XCTAssertNil(note(PlanView.addDays(day84, 14), "strength"))
        XCTAssertEqual(ZonesAge.pageNotes(tests: tests, illnesses: [], today: PlanView.addDays(day84, 14)),
                       ["Your swim, bike and run zones are from a test 14 weeks ago. Go by feel on easy days; a new test is worth it."])

        // A newer swim test: only run and bike are old.
        let more = tests + [TestResult(name: "Test 2", dates: "01 Apr 2030", css: 108)]
        XCTAssertEqual(ZonesAge.pageNotes(tests: more, illnesses: [], today: "2030-04-20"),
                       ["Your bike and run zones are from a test 14 weeks ago. Go by feel on easy days; a new test is worth it."])
        // No day kept with the test: nothing is said.
        XCTAssertTrue(ZonesAge.pageNotes(tests: [TestResult(name: "Test 1", lthr: 158)], illnesses: [], today: "2031-01-01").isEmpty)
    }

    func testZonesFromBeforeALongIllness() {
        let tests = [TestResult(name: "Test 1", dates: "07 Jan 2030", lthr: 158)]
        func note(_ from: String, _ to: String?, today: String = "2030-02-20") -> String? {
            ZonesAge.note(sport: "run", tests: tests, illnesses: [TrainingBreak(kind: .travel, from: "2030-01-10", to: "2030-02-10"),
                                                                    TrainingBreak(kind: .ill, from: from, to: to)], today: today)
        }
        XCTAssertEqual(note("2030-01-20", "2030-02-02"), "Your run zones are from a test before your illness. Go by feel on easy days; a new test is worth it.")
        XCTAssertNil(note("2030-01-20", "2030-02-01"), "13 sick days")
        XCTAssertNil(note("2030-01-01", "2030-01-20"), "the test came after it began")
        // Still sick: counted to today.
        XCTAssertNil(note("2030-02-10", nil))
        XCTAssertNotNil(note("2030-02-07", nil))
    }
}
