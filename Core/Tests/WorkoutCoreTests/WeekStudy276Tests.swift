import XCTest
@testable import WorkoutCore

/* 2.76 "Your week with Claude": what the app works out, and what may be shown of Claude's answer. Invented numbers only. */
final class WeekStudy276Tests: XCTestCase {
    // Mondays: 2030-01-07 is the first; the week looked back at is the sixth.
    private let start = "2030-01-07"
    private func monday(_ w: Int) -> String { PlanView.addDays(start, 7 * (w - 1)) }

    /* Seven weeks: swim Mon, easy run Tue, hard bike Wed, easy bike Thu, long bike Sat. Weeks before `now` are logged. */
    private func input(now: Int = 6, easy: [Int] = [3, 3, 3, 3, 3, 3], swims: [Bool] = Array(repeating: true, count: 6), logged: Bool = true) -> RuleBookInput {
        var all: [RBSession] = []
        for w in 1...7 {
            func add(_ d: Int, _ sport: RBSport, _ title: String, _ min: Int, _ zone: String, _ rpe: Int, done: Bool = true, star: Bool = false) {
                let past = w <= now && logged
                all.append(RBSession(id: "w\(w)d\(d)", day: PlanView.addDays(monday(w), d), sport: sport, title: title, plannedMin: min, intensity: zone,
                                     star: star, phase: "Base 3 \u{2014} Aerobic Endurance", row: all.count, originalWeek: w,
                                     status: past ? (done ? .done : .missed) : .open, rpe: past && done ? rpe : nil))
            }
            let e = w <= 6 ? easy[w - 1] : 3
            add(0, .swim, "Secret swim", 40, "Z1-Z2", e, done: w <= 6 ? swims[w - 1] : true)
            add(1, .run, "Secret run", 45, "Z1-Z2", e)
            add(2, .bike, "Secret bike", 60, "Z4", 8, star: true)
            add(3, .bike, "Secret spin", 50, "Z1-Z2", e)
            add(5, .bike, "Long ride", 150 + 5 * w, "Z2", e + 1)
        }
        var feel = FeelLog()
        for d in 0..<49 { feel.set(.good, on: PlanView.addDays(start, d)) }
        return RuleBookInput(sessions: all, weeks: (1...7).map { RBWeek(number: $0, monday: monday($0), tag: .load, phase: "Base 3 \u{2014} Aerobic Endurance") },
                             planStart: start, feel: feel, today: PlanView.addDays(monday(now), 6), moment: .evening)
    }

    func testHarderEasySessionsAreSeenAgainstHisOwnWeeks() throws {
        let study = WeekStudy276.make(from: input(easy: [3, 3, 3, 3, 3, 5]), monday: monday(6))
        XCTAssertNil(study.tooLittle)
        XCTAssertEqual(study.effortTurn, 1)
        XCTAssertEqual(study.signals, [.effort])
        XCTAssertTrue(try XCTUnwrap(study.fact("F5")).text.contains("harder than usual"), study.text)
        let chart = try XCTUnwrap(study.charts[.effort])
        XCTAssertEqual(chart.bars.map(\.text), ["3", "3", "3", "5"])
        XCTAssertEqual(chart.title, "Easy sessions felt like 5 of 10")
        XCTAssertEqual(chart.note, "The line is this week\u{2019}s plan: 3.")
        XCTAssertTrue(try XCTUnwrap(study.fact("F2")).text.contains("week 6 of 7"), study.text)
        XCTAssertFalse(study.text.contains("Secret"), "titles never leave the device")
        XCTAssertEqual(study.next.map(\.name), ["easy swim", "easy run", "hard bike", "easy bike", "long bike"])
        XCTAssertEqual(study.pick, "N5", "the long one matters most")
    }

    /* Most real plan weeks hold one or two easy sessions: then all sessions are measured against the plan. */
    func testWithFewEasySessionsAllAreCompared() throws {
        var i = input(easy: [3, 3, 3, 3, 3, 6])
        i.sessions.removeAll { $0.title == "Secret swim" }
        let study = WeekStudy276.make(from: i, monday: monday(6))
        XCTAssertEqual(study.effortTurn, 1, study.text)
        XCTAssertEqual(study.charts[.effort]?.title, "Sessions felt like 7 of 10")
        XCTAssertFalse(study.fact("F4")!.text.contains("easy sessions"))
    }

    func testAnOrdinaryWeekHasNoSignal() {
        let study = WeekStudy276.make(from: input(), monday: monday(6))
        XCTAssertEqual(study.effortTurn, 0)
        XCTAssertTrue(study.signals.isEmpty)
        XCTAssertTrue(study.fact("F13")!.text.contains("nothing"))
    }

    func testTheSportThatGivesWay() {
        let study = WeekStudy276.make(from: input(swims: [true, false, false, true, false, false]), monday: monday(6))
        XCTAssertEqual(study.signals, [.rhythm])
        XCTAssertEqual(study.charts[.rhythm]?.title, "Swim: 2 of 6 done")
        XCTAssertTrue(study.fact("F7")!.text.contains("Monday, 4"), study.text)
        // The same days inside a break are not missed sessions.
        let off = Set((1...4).flatMap { w in [PlanView.addDays(monday(w + 1), 0)] })
        let rested = WeekStudy276.make(from: input(swims: [true, false, false, true, false, false]), monday: monday(6), offDays: off)
        XCTAssertTrue(rested.signals.isEmpty, rested.text)
    }

    func testTooLittleIsSaidAndNothingIsAsked() {
        let i = input()
        XCTAssertTrue(WeekStudy276.make(from: input(now: 1), monday: monday(1)).tooLittle!.contains("no earlier week"))
        XCTAssertTrue(WeekStudy276.make(from: input(logged: false), monday: monday(6)).tooLittle!.contains("Fewer than two"))
        let off = Set((0..<5).map { PlanView.addDays(monday(6), $0) })
        let words = WeekStudy276.make(from: i, monday: monday(6), offDays: off).tooLittle!
        XCTAssertTrue(words.contains("5 days off"))
        XCTAssertFalse(words.lowercased().contains("sick"))
        // Nothing at all: no crash, no question.
        let empty = RuleBookInput(sessions: [], weeks: [], planStart: start, today: monday(6))
        XCTAssertNotNil(WeekStudy276.make(from: empty, monday: monday(6)).tooLittle)
    }

    // MARK: the check

    private var study: WeekStudy276 { WeekStudy276.make(from: input(easy: [3, 3, 3, 3, 3, 5]), monday: monday(6)) }

    private func raw(_ change: (inout WeekAsk276.Raw) -> Void = { _ in }) -> WeekAsk276.Raw {
        var r = WeekAsk276.Raw(lead: "effort", insight: "Your easy sessions are no longer easy.",
                               seen: "They felt like a 5 this week, up from 3 in the weeks before.",
                               matters: "Base 3 builds endurance at low effort, and at 5 you have less left for the long bike.",
                               session: "N2", next: "Slow down until you can talk in full sentences.", question: "What pushed the easy sessions up?",
                               answers: ["Trained with others", "Hilly route"], usesSeen: ["F5"], usesMatters: ["F2", "F5"])
        change(&r); return r
    }

    func testAGoodAnswerIsShownWhole() throws {
        let l = try XCTUnwrap(WeekAsk276.accepted(raw(), study: study))
        XCTAssertEqual(l.nextTitle, "Tuesday\u{2019}s easy run")
        XCTAssertFalse(l.seen.isEmpty); XCTAssertFalse(l.matters.isEmpty)
        XCTAssertEqual(l.answers.count, 2)
        XCTAssertNotNil(l.chart)
        XCTAssertFalse(l.showsSeen, "the chart says it already")
        XCTAssertEqual(l.asLines.lines.count, 4, "an older version still has something to show")
    }

    func testABadPartIsLeftOutAndTheRestStays() throws {
        func got(_ c: (inout WeekAsk276.Raw) -> Void) -> WeekLetter276? { WeekAsk276.accepted(raw(c), study: study) }
        XCTAssertEqual(got { $0.seen = "They felt like a 7 this week." }?.seen, "", "a figure in no named fact")
        XCTAssertEqual(got { $0.usesSeen = ["F1"]; $0.seen = "They felt like 6 of 10." }?.seen, "", "a figure from another fact")
        XCTAssertEqual(got { $0.seen = "Five sessions felt hard." }?.seen, "", "a count as a word")
        XCTAssertEqual(got { $0.matters = "You should have done the swim; make up for it." }?.matters, "", "a missed session is gone")
        XCTAssertEqual(got { $0.matters = "A solid week for Base 3." }?.matters, "", "no grades")
        XCTAssertEqual(got { $0.question = "Think about it." }?.answers, [])
        XCTAssertEqual(got { $0.next = "Swap it for a swim." }?.next?.name, "easy run")
        XCTAssertFalse(got { $0.next = "Swap it for a swim." }!.how.contains("Swap"), "no change of the plan here; the app's own words stand in")
        XCTAssertEqual(got { $0.session = "N99" }?.next?.name, "long bike", "a session that is not there: the app's own pick")
        XCTAssertEqual(got { $0.next = "Keep the ride easy." }?.how, "Keep the bike session easy.", "always bike")
    }

    func testARetellingOrAWrongTurnIsNotShown() {
        func got(_ c: (inout WeekAsk276.Raw) -> Void) -> WeekLetter276? { WeekAsk276.accepted(raw(c), study: study) }
        XCTAssertNil(got { $0.usesSeen = ["F1"]; $0.usesMatters = ["F1"] }, "nothing compared")
        XCTAssertNil(got { $0.insight = "Your easy sessions felt easier." }, "the app found the opposite")
        XCTAssertNil(got { $0.insight = "You did 5 of 5 sessions." }, "figures in the head")
        XCTAssertNil(got { $0.insight = "" })
        XCTAssertNil(got { $0.lead = "mood" })
    }

    func testReadingAndTheRequest() throws {
        let s = study
        func reply(_ inner: [String: Any], stop: String = "end_turn") -> Data {
            let text = String(data: try! JSONSerialization.data(withJSONObject: inner), encoding: .utf8)!
            return try! JSONSerialization.data(withJSONObject: ["stop_reason": stop, "content": [["type": "text", "text": text]]])
        }
        let r = raw()
        let j: [String: Any] = ["lead": r.lead, "insight": r.insight, "seen": r.seen, "matters": r.matters, "session": r.session, "next": r.next,
                                "question": r.question, "answers": r.answers, "uses": ["seen": r.usesSeen, "matters": r.usesMatters]]
        XCTAssertEqual(WeekAsk276.read(reply(j), study: s), WeekAsk276.accepted(r, study: s))
        XCTAssertNil(WeekAsk276.read(reply(j, stop: "max_tokens"), study: s))
        XCTAssertNil(WeekAsk276.read(reply(["lead": "effort"]), study: s))
        XCTAssertNil(WeekAsk276.read(Data("x".utf8), study: s))
        let letter = try XCTUnwrap(WeekAsk276.accepted(r, study: s))
        XCTAssertEqual(WeekAsk276.readReply(reply(["reply": "Then let the hills be slow."]), letter: letter, answer: "Hilly route", study: s), "Then let the hills be slow.")
        XCTAssertNil(WeekAsk276.readReply(reply(["reply": "Hold 987 watts."]), letter: letter, answer: "Hilly route", study: s))
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: WeekAsk276.body(s)) as? [String: Any])
        XCTAssertEqual(root["model"] as? String, ClaudePick.model)
        XCTAssertNil(root["tools"], "no tools, no way to change anything")
        // The invented answer of the pictures passes the same word checks.
        for t in WeekAsk276.invented.asLines.lines + [WeekAsk276.inventedReply] + WeekAsk276.invented.answers { XCTAssertFalse(WeekAsk276.clean(t, 260).isEmpty, t) }
    }

    /* The second reviewer's findings, 28 Dec 2026. */
    func testHealthStaysOutOfIt() {
        var i = input()
        for d in 0..<3 { i.feel.set(.unwell, on: PlanView.addDays(monday(6), d)) }
        let study = WeekStudy276.make(from: i, monday: monday(6))
        XCTAssertFalse(study.signals.contains(.mornings), study.text)
        XCTAssertFalse(study.text.contains("Tired or lower: 3"))
        for t in ["My knee was bad", "stomach bug", "pulled a calf muscle", "I was ill", "My back was bad", "my foot"] { XCTAssertNotEqual(WeekAsk276.gate(t), .open, t) }
        for t in ["Hilly route", "Pool times do not suit", "Too tired by evening", "Stiff headwind", "Pulled along by the group", "A bug in my watch", "Back to work"] { XCTAssertEqual(WeekAsk276.gate(t), .open, t) }
        XCTAssertEqual(WeekAsk276.accepted(raw { $0.answers = ["Sore legs", "Hilly route", "The heat"] }, study: self.study)?.answers, ["Hilly route", "The heat"])
    }

    func testDaysOffNextWeekAndTodayStillOpen() {
        var i = input()
        let gone = Set((0..<7).map { PlanView.addDays(monday(7), $0) })
        let away = WeekStudy276.make(from: i, monday: monday(6), offDays: gone)
        XCTAssertTrue(away.next.isEmpty); XCTAssertNil(away.fact("F10"))
        XCTAssertFalse(away.text.contains("biggest"))
        // Sunday's long bike not done yet: open, not missing.
        let k = i.sessions.firstIndex { $0.id == "w6d5" }!
        i.sessions[k].day = PlanView.addDays(monday(6), 6); i.sessions[k].status = .open; i.sessions[k].rpe = nil
        let open = WeekStudy276.make(from: i, monday: monday(6)).text
        XCTAssertTrue(open.contains("Still open today"), open)
        XCTAssertFalse(open.contains("none this week"), open)
    }

    func testNoFalseNoughtsAndNoCardOutsideThePlan() {
        let early = WeekStudy276.make(from: input(now: 2), monday: monday(2))
        XCTAssertTrue(early.fact("F9")!.text.contains("not known, not known, "), early.text)
        XCTAssertTrue(WeekStudy276.make(from: input(), monday: monday(9), onlyWhether: true).nothingPlanned)
        XCTAssertFalse(WeekStudy276.make(from: input(), monday: monday(6), onlyWhether: true).nothingPlanned)
    }

    func testTheReplyChangesNoPlanAndAsksNothing() throws {
        let s = study, letter = try XCTUnwrap(WeekAsk276.accepted(raw(), study: s))
        func got(_ t: String) -> String? {
            let text = String(data: try! JSONSerialization.data(withJSONObject: ["reply": t]), encoding: .utf8)!
            let d = try! JSONSerialization.data(withJSONObject: ["stop_reason": "end_turn", "content": [["type": "text", "text": text]]])
            return WeekAsk276.readReply(d, letter: letter, answer: "Hilly route", study: s)
        }
        XCTAssertNil(got("Then shorten the run on Tuesday."))
        XCTAssertNil(got("Move the run to Wednesday."))
        XCTAssertNil(got("Drop the swim and rest."))
        XCTAssertNil(got("Is there a flat route near you?"))
        XCTAssertEqual(got("Ride easily and talk."), "Bike easily and talk.")
    }

    /* 2.77: the advice on the session's page, only while it is still that session. */
    func testTheAdviceStandsOnItsOwnSessionOnly() {
        let i = input(), run = i.sessions.first { $0.id == "w7d1" }!, bike = i.sessions.first { $0.id == "w7d2" }!
        var letter = WeekAsk276.invented
        letter.next = WeekNext276(number: "N2", session: "w7d1", day: run.day, sport: "run", name: "easy run", purpose: "builds endurance")
        func words(_ s: RBSession, today: String? = nil, off: Set<String> = [], _ l: WeekLetter276? = nil) -> String? {
            WeekAdvice277.words(for: s, in: [ClaudeSavedReview(week: monday(6), writtenAt: Date(), letter: l ?? letter)], today: today ?? monday(7), offDays: off)
        }
        XCTAssertEqual(words(run), letter.how)
        XCTAssertNil(words(bike))
        XCTAssertNil(words(run, off: [run.day]))
        XCTAssertNil(words(run, today: PlanView.addDays(run.day, 1)))
        var s = run; s.star = true; XCTAssertEqual(words(s), letter.how, "a star changes nothing")
        s = run; s.status = .done; XCTAssertNil(words(s))
        s = run; s.day = PlanView.addDays(run.day, 1); XCTAssertEqual(words(s), letter.how, "moved within its week")
        s = run; s.day = PlanView.addDays(run.day, 7); XCTAssertNil(words(s), "moved out of its week")
        s = run; s.intensity = "Z4"; s.title = "Hard intervals"; XCTAssertNil(words(s), "another kind of run now")
        var own = letter; own.how = "Builds endurance"; XCTAssertNil(words(run, own), "the app's own words are in the Why line")
    }

    // MARK: week to week, device to device

    func testTwoDevicesThatWroteTheSameWeekEndUpWithOne() {
        let first = ClaudeSavedReview(week: start, writtenAt: Date(timeIntervalSince1970: 1_000), letter: WeekAsk276.invented)
        var second = ClaudeSavedReview(week: start, writtenAt: Date(timeIntervalSince1970: 1_060), letter: WeekAsk276.invented)
        XCTAssertEqual(ClaudeReviewShare.joined(own: [first], shared: [second]), ClaudeReviewShare.joined(own: [second], shared: [first]))
        second.letter?.answer = "Hilly route"
        XCTAssertEqual(ClaudeReviewShare.joined(own: [first], shared: [second]).first?.letter?.answer, "Hilly route")
        XCTAssertEqual(ClaudeReviewShare.joined(own: [second], shared: [first]).first?.letter?.answer, "Hilly route")
        XCTAssertTrue(ClaudeReviewShare.changes(own: [first], shared: [second]).add.isEmpty)
    }

    func testHisAnswerComesBackNextSundayButNeverPain() throws {
        var letter = try XCTUnwrap(WeekAsk276.accepted(raw(), study: study))
        letter.next?.session = "w6d1"
        letter.answer = "Hilly route"
        let before = ClaudeSavedReview(week: monday(5), writtenAt: Date(), letter: letter)
        let t = WeekStudy276.make(from: input(), monday: monday(6), before: before).fact("F12")!.text
        XCTAssertTrue(t.contains("He answered: Hilly route"), t)
        XCTAssertTrue(t.contains("He did it, it felt 3"), t)
        letter.answer = "My knee hurts"
        let pain = WeekStudy276.make(from: input(), monday: monday(6), before: ClaudeSavedReview(week: monday(5), writtenAt: Date(), letter: letter))
        XCTAssertFalse(pain.text.contains("knee"))
    }

    func testAnAnswerIsNotLostBetweenDevicesOrVersions() throws {
        let at = Date(timeIntervalSince1970: 1_000)
        let plain = ClaudeSavedReview(week: start, writtenAt: at, letter: WeekAsk276.invented)
        var answered = plain
        answered.letter?.answer = "Hilly route"
        XCTAssertEqual(ClaudeReviewShare.joined(own: [answered], shared: [plain]).first?.letter?.answer, "Hilly route")
        XCTAssertEqual(ClaudeReviewShare.changes(own: [answered], shared: [plain]).add, [answered])
        XCTAssertEqual(ClaudeReviewShare.joined(own: [plain], shared: [answered]).first?.letter?.answer, "Hilly route")
        XCTAssertTrue(ClaudeReviewShare.changes(own: [plain], shared: [answered]).add.isEmpty)
        // Kept and read back; a week from before has no letter; a letter that cannot be read still has its lines.
        XCTAssertEqual(try JSONDecoder().decode(ClaudeSavedReview.self, from: JSONEncoder().encode(answered)), answered)
        let old = #"{"week":"2030-01-07","writtenAt":0,"answer":{"lines":["a"],"question":"b?"}}"#
        XCTAssertNil(try JSONDecoder().decode(ClaudeSavedReview.self, from: Data(old.utf8)).letter)
        let newer = #"{"week":"2030-01-07","writtenAt":0,"answer":{"lines":["a"],"question":"b?"},"letter":{"lead":"new"}}"#
        XCTAssertEqual(try JSONDecoder().decode(ClaudeSavedReview.self, from: Data(newer.utf8)).answer.lines, ["a"])
    }
}
