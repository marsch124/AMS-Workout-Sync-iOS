import XCTest
@testable import WorkoutCore

/*
 * 2.49, lane "ill": the way back follows how long he was away, "Not well after all"
 * on every step, and the card for an illness close to the race. All dates invented.
 */
final class Ill249Tests: XCTestCase {

    private let s = RuleBookSettings()
    private func day(_ n: Int) -> String { PlanView.addDays("2030-03-01", n) }
    private func step(_ h: RBHealthTaps, _ d: String) -> RBLadder { ReturnLadder.ladder(h, s, d) }

    /* How careful a step is: the lower, the more careful. */
    private func rank(_ l: RBLadder) -> Int {
        switch l {
        case .paused, .rest: return 0
        case .cold, .easyDays: return 1
        case .week1: return 2
        case .week2: return 3
        case .back: return 4
        default: return 5
        }
    }

    /* A cold from day 0 that left him away `n` days (training starts again on day n). */
    private func cold(away n: Int) -> RBHealthTaps {
        RBHealthTaps(illSince: day(0), illness: .aboveNeck, symptomFreeSince: day(n - 1))
    }

    /* The 2.48 rule, word for word, to measure the new one against. */
    private func step248(_ h: RBHealthTaps, _ today: String) -> RBLadder {
        guard let ill = h.illSince, ill <= today, let kind = h.illness else { return .none }
        guard let free = h.symptomFreeSince, free <= today else { return kind == .belowNeck ? .rest : .cold }
        var resume = PlanView.addDays(free, 1)
        if kind == .belowNeck {
            let restEnd = PlanView.addDays(free, 2)
            if today <= restEnd { return .rest }
            let easyEnd = PlanView.addDays(restEnd, 2)
            if today <= easyEnd { return .easyDays }
            resume = PlanView.addDays(easyEnd, 1)
        }
        let off = RuleBook.daysBetween(ill, resume)
        if off >= 21 { return .outLong }
        guard off >= 7 else { return .none }
        if today <= PlanView.addDays(resume, 6) { return .week1 }
        if today <= PlanView.addDays(resume, 13) { return .week2 }
        if today <= PlanView.addDays(resume, 20) { return .back }
        return .none
    }

    // MARK: 1 · the way back follows the days away

    func testRuleTableEachRow() {
        // days away → days of "Week 1 back" and of "Week 2 back"
        let table: [(Int, Int)] = [(3, 0), (6, 0), (7, 7), (14, 7), (15, 8), (16, 8), (20, 10), (21, 11), (24, 12),
                                   (28, 14), (35, 18), (41, 21), (42, 21), (90, 21)]
        for (away, each) in table {
            XCTAssertEqual(RuleBook.wayBackStepDays(away: away), each, "away \(away)")
            let h = cold(away: away)
            XCTAssertEqual(RuleBook.daysAway(h, s), away)
            if each == 0 {
                XCTAssertEqual(step(h, day(away)), .none, "away \(away)")
                continue
            }
            XCTAssertEqual(step(h, day(away)), .week1)
            XCTAssertEqual(step(h, day(away + each - 1)), .week1, "away \(away)")
            XCTAssertEqual(step(h, day(away + each)), .week2, "away \(away)")
            XCTAssertEqual(step(h, day(away + 2 * each - 1)), .week2, "away \(away)")
            XCTAssertEqual(step(h, day(away + 2 * each)), .back, "away \(away)")
            XCTAssertEqual(step(h, day(away + 2 * each + 6)), .back, "away \(away)")
            XCTAssertEqual(step(h, day(away + 2 * each + 7)), .none, "away \(away)")
            XCTAssertEqual(ReturnLadder.lastDay(health: h, settings: s), day(away + 2 * each - 1))
        }
    }

    func testNeverLessCarefulThan248() {
        for kind in [RBIllness.aboveNeck, .belowNeck] {
            for ill in 0...19 {
                let h = RBHealthTaps(illSince: day(0), illness: kind, symptomFreeSince: day(ill))
                for d in 0...80 {
                    let old = step248(h, day(d))
                    guard old != .outLong else { continue }
                    XCTAssertLessThanOrEqual(rank(step(h, day(d))), rank(old), "\(kind) well on day \(ill), day \(d)")
                }
            }
        }
    }

    func testThreeWeeksAwayHasStepsALastDayAndPlainWords() {
        // Fever from 1 Mar, well on 26 Mar: rest to 28 Mar, easy 29–30 Mar, training again 31 Mar = 30 days away.
        let h = RBHealthTaps(illSince: day(0), illness: .belowNeck, symptomFreeSince: day(25))
        XCTAssertEqual(RuleBook.daysAway(h, s), 30)
        XCTAssertEqual(step(h, day(27)), .rest)
        XCTAssertEqual(step(h, day(29)), .easyDays)
        XCTAssertEqual(step(h, day(30)), .week1)
        XCTAssertEqual(step(h, day(44)), .week1)       // 15 days
        XCTAssertEqual(step(h, day(45)), .week2)
        XCTAssertEqual(step(h, day(59)), .week2)
        XCTAssertEqual(step(h, day(60)), .back)
        XCTAssertEqual(step(h, day(67)), .none)        // it ends
        for d in 0...400 { XCTAssertNotEqual(step(h, day(d)), .outLong) }
        // The stairs are there on every day of it, and the note says what to do.
        let stairs = ReturnLadder.stairs(health: h, settings: s, today: day(35))
        XCTAssertEqual(stairs.map(\.step), [.rest, .easyDays, .week1, .week2, .back])
        XCTAssertEqual(stairs.first { $0.state == .current }?.step, .week1)
        XCTAssertEqual(stairs[2].days, 15)
        let words = try? XCTUnwrap(ReturnLadder.longAwayWords(health: h, settings: s, today: day(35)))
        XCTAssertEqual(words, "You were away 30 days. After so long, the later weeks of your plan may be too much. "
                       + "Stay on these steps until their last day, \(ReturnLadder.dayWords(day(59))). "
                       + "Before then, make a new plan from where you are now: Settings, Your plan, Make a new plan.")
        XCTAssertNil(ReturnLadder.longAwayWords(health: h, settings: s, today: day(67)))
        XCTAssertNil(ReturnLadder.longAwayWords(health: cold(away: 20), settings: s, today: day(22)))
        // Still ill after five weeks: the rest card and its steps stay (2.48 finding, kept).
        let open = RBHealthTaps(illSince: day(0), illness: .belowNeck)
        let now = ReturnLadder.stairs(health: open, settings: s, today: day(35))
        XCTAssertEqual(now.first { $0.state == .current }?.step, .rest)
        XCTAssertEqual(now.map(\.step), [.rest, .easyDays, .week1, .week2, .back])
    }

    // MARK: a second illness during a way back

    func testSecondIllnessCountsFromTheFirst() {
        // Flu 1 Mar, well 4 Mar: rest to 6, easy 7–8, week 1 from 9 Mar (8 days away), week 2 to 22 Mar.
        let first = RBHealthTaps(illSince: day(0), illness: .belowNeck, symptomFreeSince: day(3))
        XCTAssertEqual(step(first, day(10)), .week1)
        XCTAssertEqual(step(first, day(21)), .week2)
        // A cold on 11 Mar, gone on 13 Mar.
        var second = RuleBook.fallIll(first, kind: .aboveNeck, today: day(10), settings: s)
        XCTAssertEqual(second.illSince, day(10))
        XCTAssertEqual(second.wayBackFrom, day(0))
        XCTAssertEqual(step(second, day(11)), .cold)
        second.symptomFreeSince = day(12)
        XCTAssertEqual(RuleBook.daysAway(second, s), 13)
        XCTAssertEqual(step(second, day(13)), .week1)          // 2.48: "back on your plan" here
        XCTAssertEqual(step(second, day(19)), .week1)
        XCTAssertEqual(step(second, day(26)), .week2)
        for d in 10...60 { XCTAssertLessThanOrEqual(rank(step(second, day(d))), rank(step(first, day(d))), "day \(d)") }
        // A third on top still counts from the very first day.
        let third = RuleBook.fallIll(second, kind: .belowNeck, today: day(15), settings: s)
        XCTAssertEqual(third.wayBackFrom, day(0))
        // Within a week after the way back ended: still the same way back. Later: a fresh one.
        let short = RBHealthTaps(illSince: day(0), illness: .aboveNeck, symptomFreeSince: day(2))
        XCTAssertEqual(step(short, day(3)), RBLadder.none)
        XCTAssertEqual(RuleBook.fallIll(short, kind: .aboveNeck, today: day(6), settings: s).wayBackFrom, day(0))
        XCTAssertNil(RuleBook.fallIll(short, kind: .aboveNeck, today: day(20), settings: s).wayBackFrom)
        XCTAssertNil(RuleBook.fallIll(RBHealthTaps(), kind: .belowNeck, today: day(0), settings: s).wayBackFrom)
    }

    func testSecondIllnessIsOneEntryInHistory() {
        let first = RBHealthTaps(illSince: day(0), illness: .belowNeck, symptomFreeSince: day(3))
        var keep = SuggestionKeep()
        keep.health = first
        var second = RuleBook.fallIll(first, kind: .aboveNeck, today: day(10), settings: s)
        XCTAssertTrue(keep.rememberIllness(keep.health, replacedBy: second))
        second.symptomFreeSince = day(12)
        keep.health = second
        XCTAssertEqual(keep.pastIllness.map(\.illSince), [day(0)])
        // Sessions: one on the easy days of the first illness, one in week 1 of the second.
        let sessions = [RBSession(id: "a", day: day(7), sport: .run, title: "Easy run", plannedMin: 30, intensity: "Z2", originalWeek: 1, status: .done),
                        RBSession(id: "b", day: day(15), sport: .run, title: "Easy run", plannedMin: 30, intensity: "Z2", originalWeek: 3, status: .done)]
        let all = ReturnLadder.history(past: keep.pastIllness, health: keep.health, settings: s, sessions: sessions, today: day(80))
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.illSince, day(0))          // counted from the first illness
        XCTAssertEqual(all.first?.backOn, day(34))           // week 1 13–19 Mar… week 2 to 27 Mar, back to 3 Apr
        XCTAssertEqual(all.first?.easySessions, 2)
        XCTAssertEqual(all.first?.daysAway, 7)
        // The rest days of the first illness stay rest days.
        XCTAssertTrue(ReturnLadder.restDays(health: second, settings: s, today: day(14), past: keep.pastIllness).contains(day(5)))
        // Two illnesses far apart are still two entries (2.48).
        var later = RBHealthTaps(illSince: day(100), illness: .belowNeck, symptomFreeSince: day(103))
        later = RuleBook.fallIll(first, kind: .belowNeck, today: day(100), settings: s)
        later.symptomFreeSince = day(103)
        XCTAssertNil(later.wayBackFrom)
        XCTAssertEqual(ReturnLadder.history(past: [first], health: later, settings: s, sessions: [], today: day(200)).count, 2)
    }

    // MARK: 2 · "Not well after all" on every step

    /* After the tap, no day is less careful than it was. */
    private func assertOnlyMoreCareful(_ was: RBHealthTaps, _ now: RBHealthTaps, from d0: Int, file: StaticString = #filePath, line: UInt = #line) {
        for d in d0...(d0 + 90) {
            XCTAssertLessThanOrEqual(rank(step(now, day(d))), rank(step(was, day(d))), "day \(d)", file: file, line: line)
        }
    }

    func testNotWellAfterAllOnEveryStep() {
        // Fever 1 Mar, well 4 Mar: rest to 6, easy 7–8, week 1 9–15, week 2 16–22, back 23–29 Mar.
        let h = RBHealthTaps(illSince: day(0), illness: .belowNeck, symptomFreeSince: day(3))
        XCTAssertEqual(RuleBook.notWellChoices(RBHealthTaps(illSince: day(0), illness: .belowNeck), s, today: day(2)), [])   // not said well yet: "I feel well again" is the button
        XCTAssertEqual(RuleBook.notWellChoices(h, s, today: day(40)), [])

        // Resting, after "I feel well again": both answers take it back.
        XCTAssertEqual(RuleBook.notWellChoices(h, s, today: day(4)), [.illnessBack, .tooEarly])
        let early = RuleBook.notWell(h, .tooEarly, today: day(4), settings: s)
        XCTAssertNil(early.symptomFreeSince)
        XCTAssertEqual(early.illSince, day(0))
        XCTAssertEqual(step(early, day(30)), .rest)
        XCTAssertNil(ReturnLadder.notWellWords(health: early, settings: s, today: day(4)))
        let back = RuleBook.notWell(h, .illnessBack, today: day(4), settings: s)
        XCTAssertNil(back.symptomFreeSince)
        XCTAssertEqual(back.illBack, [day(4)])
        XCTAssertEqual(ReturnLadder.notWellWords(health: back, settings: s, today: day(4)),
                       "You said today the illness is back. You are resting again. When it has gone, tap I feel well again. The 2 full days of rest start then.")
        assertOnlyMoreCareful(h, back, from: 4)

        // Two easy days (7–8 Mar): tap on the 8th → easy until the 10th, week 1 from the 11th.
        XCTAssertEqual(RuleBook.notWellChoices(h, s, today: day(7)), [.illnessBack, .notRightYet])
        let easy = RuleBook.notWell(h, .notRightYet, today: day(7), settings: s)
        XCTAssertEqual(step(easy, day(9)), .easyDays)
        XCTAssertEqual(step(easy, day(10)), .week1)
        XCTAssertEqual(step(easy, day(16)), .week1)
        XCTAssertEqual(step(easy, day(17)), .week2)
        XCTAssertEqual(ReturnLadder.notWellWords(health: easy, settings: s, today: day(7)),
                       "You said today you are not right yet. Easy days go on until \(ReturnLadder.dayWords(day(9))). Then: Half and all easy.")
        XCTAssertEqual(RuleBook.notWellChoices(easy, s, today: day(7)), [.illnessBack])       // once a day
        XCTAssertEqual(RuleBook.notWell(easy, .notRightYet, today: day(7), settings: s), easy)
        assertOnlyMoreCareful(h, easy, from: 7)

        // Week 1 (9–15 Mar): 3 days longer, as "Still not right" did.
        let w1 = RuleBook.notWell(h, .notRightYet, today: day(10), settings: s)
        XCTAssertEqual(step(w1, day(17)), .week1)
        XCTAssertEqual(step(w1, day(18)), .week2)
        XCTAssertEqual(step(w1, day(24)), .week2)
        XCTAssertEqual(step(w1, day(25)), .back)
        XCTAssertEqual(ReturnLadder.notWellWords(health: w1, settings: s, today: day(11)),
                       "You said yesterday you are not right yet. Half and all easy lasts 3 days longer, until \(ReturnLadder.dayWords(day(17))). Then: Three quarters.")
        XCTAssertNil(ReturnLadder.notWellWords(health: w1, settings: s, today: day(13)))       // said for its 3 days
        assertOnlyMoreCareful(h, w1, from: 10)

        // Week 2 (16–22 Mar): tap on the 18th → week 1 again 18–20, then week 2 to the 25th, back to 1 Apr.
        let w2 = RuleBook.notWell(h, .notRightYet, today: day(17), settings: s)
        XCTAssertEqual(step(w2, day(16)), .week2)
        XCTAssertEqual(step(w2, day(17)), .week1)
        XCTAssertEqual(step(w2, day(19)), .week1)
        XCTAssertEqual(step(w2, day(20)), .week2)
        XCTAssertEqual(step(w2, day(24)), .week2)
        XCTAssertEqual(step(w2, day(25)), .back)
        XCTAssertEqual(step(w2, day(32)), .none)
        XCTAssertEqual(ReturnLadder.notWellWords(health: w2, settings: s, today: day(17)),
                       "You said today you are not right yet. 3 days of half the minutes and all easy again, until \(ReturnLadder.dayWords(day(19))). "
                       + "Then Three quarters goes on until \(ReturnLadder.dayWords(day(24))).")
        // The stairs show the step down, and where he is.
        let stairs = ReturnLadder.stairs(health: w2, settings: s, today: day(18))
        XCTAssertEqual(stairs.map(\.step), [.rest, .easyDays, .week1, .week2, .week1, .week2, .back])
        XCTAssertEqual(stairs.first { $0.state == .current }?.number, 5)
        XCTAssertEqual(ReturnLadder.status(stairs, illSince: w2.illSince, today: day(18))?.line, "Half and all easy \u{00B7} day 2 of 3")
        assertOnlyMoreCareful(h, w2, from: 17)

        // Back on the plan (23–29 Mar): tap on the 24th → three quarters 24–26, then 7 days back on the plan.
        let b = RuleBook.notWell(h, .notRightYet, today: day(23), settings: s)
        XCTAssertEqual(step(b, day(23)), .week2)
        XCTAssertEqual(step(b, day(25)), .week2)
        XCTAssertEqual(step(b, day(26)), .back)
        XCTAssertEqual(step(b, day(32)), .back)
        XCTAssertEqual(step(b, day(33)), .none)
        XCTAssertEqual(ReturnLadder.notWellWords(health: b, settings: s, today: day(23)),
                       "You said today you are not right yet. 3 days at three quarters of the minutes again, until \(ReturnLadder.dayWords(day(25))). Then back on your plan.")
        assertOnlyMoreCareful(h, b, from: 23)

        // "The illness is back" on any later step: resting again, the same illness, and the way back only longer.
        for d in [7, 10, 17, 24] {
            let ill = RuleBook.notWell(h, .illnessBack, today: day(d), settings: s)
            XCTAssertEqual(ill.illSince, day(0))
            XCTAssertEqual(step(ill, day(d)), .rest)
            var well = ill; well.symptomFreeSince = day(d + 1)
            XCTAssertGreaterThanOrEqual(RuleBook.daysAway(well, s) ?? 0, RuleBook.daysAway(h, s) ?? 0)
            assertOnlyMoreCareful(h, well, from: d)
        }
        // A cold that comes back is a cold again, not a rest.
        let c = cold(away: 9)
        let again = RuleBook.notWell(c, .illnessBack, today: day(10), settings: s)
        XCTAssertEqual(step(again, day(10)), .cold)
        XCTAssertEqual(ReturnLadder.notWellLabel(.illnessBack, illness: .aboveNeck), "The cold is back")
        XCTAssertEqual(ReturnLadder.notWellWords(health: again, settings: s, today: day(12)),
                       "You said \(ReturnLadder.whenWords(day(10), today: day(12))) the cold is back. Easy and shorter sessions again. When it has gone, tap The cold is gone.")
    }

    func testCardsAfterAStepDownNeverCutTwice() throws {
        // Fever on Monday of week 1, well on Wednesday: training again Monday of week 2 (7 days away).
        let plan = Fixture.standard()
        var f = plan
        f.health = RBHealthTaps(illSince: Fixture.day(1, 0), illness: .belowNeck, symptomFreeSince: Fixture.day(1, 2))
        func take(_ today: String) throws -> SuggestionRecord {
            let out = RuleBook.evaluate(f.input(today))
            let card = try XCTUnwrap(out.suggestion, "no card on \(today): \(out.tried)")
            XCTAssertEqual(card.trigger, .section5)
            var r = card.record
            f.sessions = try RuleBook.apply(r.choices[0], to: f.input(today).sessions, input: f.input(today))
            // As the app reads the plan back: a changed session that is not dropped is open again.
            for i in f.sessions.indices where f.sessions[i].status == .changed && !f.sessions[i].dropped { f.sessions[i].status = .open }
            r.answer = .took(0); r.answeredOn = today
            f.log.append(r)
            return r
        }
        let ill = Fixture.day(1, 0)
        XCTAssertEqual(try take(Fixture.day(2, 0)).key, "week1|" + ill)         // the 2.48 name
        XCTAssertNil(f.suggest(Fixture.day(2, 1)))
        XCTAssertEqual(try take(Fixture.day(3, 0)).key, "week2|" + ill)
        // Wednesday of week 2 back: "Just not right yet".
        f.health = RuleBook.notWell(f.health, .notRightYet, today: Fixture.day(3, 2), settings: f.settings)
        XCTAssertEqual(RuleBook.ladderStep(f.input(Fixture.day(3, 2))).step, .week1)
        let down = try take(Fixture.day(3, 2))
        XCTAssertEqual(down.key, "week1|" + ill + "|b0n1")
        XCTAssertEqual(down.headline, "Next 3 days: half the minutes, all easy")
        var touched = 0
        for case .shorten(let id, let minutes) in down.choices[0] {
            let original = plan.session(id).plannedMin
            touched += 1
            XCTAssertGreaterThanOrEqual(minutes * 100, original * 42, "\(id) cut twice: \(original) → \(minutes)")
            XCTAssertLessThanOrEqual(minutes * 100, original * 55)
            XCTAssertTrue((Fixture.day(3, 2)...Fixture.day(3, 4)).contains(plan.session(id).day))
        }
        XCTAssertGreaterThan(touched, 0)
        // A session an earlier card brought to half is left alone by the next one.
        XCTAssertEqual(RuleBook.lighten(plan.session("w3-0"), to: 50, easy: true, instead: nil, at: ["w3-0": 50]), [])
    }

    func testLongStepGetsACardForEachSevenDays() {
        let h = cold(away: 28)                       // 14 days of week 1 from day 28
        let state = RuleBook.ladderStep(RuleBookInput(sessions: [], weeks: [], planStart: day(0), weekCaps: [:], today: day(36), health: h, settings: s))
        XCTAssertEqual(state.step, .week1)
        XCTAssertEqual(RuleBook.ladderCardKey(RBLadderState(step: .week1, from: day(28), to: day(41)), h, today: day(30)), "week1|\(day(0))")
        XCTAssertEqual(RuleBook.ladderCardKey(state, h, today: day(36)), "week1|\(day(0))|b1n0")
    }

    // MARK: 3 · ill close to the race

    func testRaceNoteCases() {
        // Fever 1 Mar, well 4 Mar: week 1 9–15, week 2 16–22 Mar (the last day of the way back), back 23–29 Mar.
        let h = RBHealthTaps(illSince: day(0), illness: .belowNeck, symptomFreeSince: day(3))
        func note(_ taps: RBHealthTaps, today: Int, race: Int?) -> ReturnLadder.RaceNote? {
            ReturnLadder.raceNote(health: taps, settings: s, today: day(today), raceDay: race.map(day))
        }
        // When it shows.
        XCTAssertNil(note(h, today: 10, race: nil))
        XCTAssertNil(note(h, today: 10, race: 21))                       // 11 days away
        XCTAssertNil(note(h, today: 10, race: 9))                        // the race is over
        XCTAssertNil(note(RBHealthTaps(), today: 10, race: 14))          // not ill
        XCTAssertNil(note(h, today: 31, race: 35))                       // the way back is done
        XCTAssertNotNil(note(h, today: 10, race: 20))                    // exactly 10 days
        // Which sentence.
        let after = note(h, today: 10, race: 18)
        XCTAssertEqual(after?.title, "Race day is in 8 days")
        XCTAssertEqual(after?.lines, ["Your way back ends on \(ReturnLadder.dayWords(day(21))), 3 days after race day.",
                                      "On race day the steps still say: about three quarters.",
                                      "Whether you start is a decision for a doctor, never for this app.",
                                      "Training app, not medical advice."])
        XCTAssertEqual(note(h, today: 12, race: 14)?.lines.prefix(2),
                       ["Your way back ends on \(ReturnLadder.dayWords(day(21))), 7 days after race day.", "On race day the steps still say: easy only."])
        XCTAssertEqual(note(h, today: 4, race: 5)?.title, "Race day is tomorrow")
        XCTAssertEqual(note(h, today: 4, race: 5)?.lines[1], "On race day the steps still say: rest.")
        XCTAssertEqual(note(h, today: 20, race: 21)?.lines.first, "Your way back ends on race day, \(ReturnLadder.dayWords(day(21))).")
        let before = note(h, today: 20, race: 22)
        XCTAssertEqual(before?.lines, ["Your way back ends on \(ReturnLadder.dayWords(day(21))), 1 day before race day.",
                                       "Whether you start is a decision for a doctor, never for this app.",
                                       "Training app, not medical advice."])
        XCTAssertEqual(note(h, today: 24, race: 24)?.title, "Race day is today")     // the week "Back on your plan"
        // Still ill, and the Stop sign.
        XCTAssertEqual(note(RBHealthTaps(illSince: day(0), illness: .belowNeck), today: 2, race: 9)?.lines.first,
                       "You are still ill, so the last day of your way back is not known yet.")
        XCTAssertEqual(note(RBHealthTaps(illSince: day(0), illness: .aboveNeck), today: 2, race: 9)?.lines.first,
                       "You are still ill, so the last day of your way back is not known yet.")
        XCTAssertEqual(note(RBHealthTaps(stopSignSince: day(1)), today: 2, race: 9)?.lines.first,
                       "The Stop sign is on. All training is paused until a doctor has seen you.")
        // Never a word of advice either way.
        for n in [after, before, note(h, today: 4, race: 5)] {
            let text = (n?.lines ?? []).joined(separator: " ").lowercased()
            for word in ["should", "do not start", "don't", "you can race", "skip"] { XCTAssertFalse(text.contains(word), word) }
        }
    }

    // MARK: files: 2.48 ↔ 2.49

    /* The taps exactly as a 2.48 build reads them: its six keys, strict. */
    private struct Taps248: Codable, Equatable {
        var stopSignSince: String?
        var doctorSeenOn: String?
        var illSince: String?
        var illness: RBIllness?
        var symptomFreeSince: String?
        var stillNotRight: [String] = []
    }
    private struct Pause248: Codable { var format: Int; var health: Taps248; var stop: PauseStamp; var ill: PauseStamp }
    private struct Keep248: Codable { var format: Int; var health: Taps248; var pastIllness: [Taps248]? }

    func testA248FileReadsAndA248BuildReadsOurs() throws {
        // A 2.48 suggestions.json (its health part and its past list) reads, and is written back with nothing added.
        let old = #"{"format":1,"health":{"illSince":"2030-03-01","illness":"belowNeck","symptomFreeSince":"2030-03-04","stillNotRight":["2030-03-10"]},"pastIllness":[{"illSince":"2030-01-02","illness":"aboveNeck","stillNotRight":[]}]}"#
        let keep = try SuggestionKeep.decoded(Data(old.utf8))
        XCTAssertEqual(keep.health.stillNotRight, ["2030-03-10"])
        XCTAssertNil(keep.health.wayBackFrom)
        XCTAssertEqual(keep.health.illBack, [])
        XCTAssertEqual(keep.pastIllness.count, 1)
        XCTAssertEqual(step(keep.health, "2030-03-18"), .week1)          // its tap still means 3 more days of week 1
        let again = String(decoding: try keep.encoded(), as: UTF8.self)
        XCTAssertFalse(again.contains("wayBackFrom"))
        XCTAssertFalse(again.contains("illBack"))
        XCTAssertEqual(try JSONDecoder().decode(Keep248.self, from: Data(again.utf8)).format, keep.format)

        // Ours, with both new keys, in suggestions.json and in pause.json: a 2.48 build reads every key it knows.
        var mine = SuggestionKeep()
        mine.health = RBHealthTaps(illSince: day(10), illness: .aboveNeck, stillNotRight: [day(12)], wayBackFrom: day(0), illBack: [day(11)])
        mine.rememberIllness(RBHealthTaps(illSince: day(0), illness: .belowNeck, symptomFreeSince: day(3), wayBackFrom: nil, illBack: [day(2)]),
                             replacedBy: mine.health)
        XCTAssertEqual(mine.format, SuggestionKeep.currentFormat)
        let there = try JSONDecoder().decode(Keep248.self, from: mine.encoded())
        XCTAssertEqual(there.health, Taps248(illSince: day(10), illness: .aboveNeck, stillNotRight: [day(12)]))
        XCTAssertEqual(there.pastIllness?.first?.illSince, day(0))
        XCTAssertEqual(try SuggestionKeep.decoded(mine.encoded()), mine)
        let pause = PauseShare.stamped(PauseShare(), to: mine.health, now: Date(timeIntervalSince1970: 1_900_000_000))
        XCTAssertEqual(pause.format, 1)
        let d = JSONDecoder(); d.dateDecodingStrategy = .millisecondsSince1970
        XCTAssertEqual(try d.decode(Pause248.self, from: pause.encoded()).health.illSince, day(10))
        XCTAssertEqual(try PauseShare.decoded(pause.encoded()), pause)

        // A 2.48 device writes the same illness back without the new keys, with a newer stamp: they are not lost.
        var from248 = pause
        from248.health.wayBackFrom = nil; from248.health.illBack = []
        from248.health.symptomFreeSince = day(13)
        from248.ill = PauseStamp(at: Date(timeIntervalSince1970: 1_900_000_500))
        let joined = PauseShare.join(pause, from248)
        XCTAssertEqual(joined.health.symptomFreeSince, day(13))
        XCTAssertEqual(joined.health.wayBackFrom, day(0))
        XCTAssertEqual(joined.health.illBack, [day(11)])
        // And a tap of the new kind is stamped, so it travels.
        var tapped = mine.health; tapped.illBack.append(day(14))
        XCTAssertNotEqual(PauseShare.stamped(pause, to: tapped, now: Date(timeIntervalSince1970: 1_900_001_000)).ill, pause.ill)
    }
}
