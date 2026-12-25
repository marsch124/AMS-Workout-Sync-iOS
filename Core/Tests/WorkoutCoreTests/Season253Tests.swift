import XCTest
@testable import WorkoutCore

/* 2.53, lane season: the phases, last time, the Sunday recap, tomorrow's When, the race result. Invented figures only. */

final class Phases253Tests: XCTestCase {
    /* Twelve invented weeks from Mon 7 Sep 2026: Base 1 (4), Base 2 (5), Build 1 (3); the race on Sun 29 Nov. */
    private func weeks() -> [PhaseWeek253] {
        (0..<12).map { i in
            let phase = i < 4 ? "Base 1 \u{2014} Foundation" : (i < 9 ? "Base 2 \u{2014} Aerobic Development" : "Build 1 \u{2014} VO2 Work")
            return PhaseWeek253(number: i + 1, monday: PlanView.addDays("2026-09-07", i * 7), phase: phase,
                                isEasy: i == 3 || i == 7, isTest: i == 5,
                                plannedSeconds: i == 3 || i == 7 ? 4 * 3600 : (i < 9 ? 7 * 3600 : 8.5 * 3600))
        }
    }

    func testPhasesInOrderWithTheirWeeks() {
        let spans = Phases253.spans(weeks: weeks(), raceDay: "2026-11-29")
        XCTAssertEqual(spans.map(\.short), ["Base 1", "Base 2", "Build 1"])
        XCTAssertEqual(spans.map(\.weeks), [4, 5, 3])
        XCTAssertEqual(spans[1].about, "Aerobic development")
        XCTAssertEqual(spans[2].about, "VO2 work")
        XCTAssertEqual(spans[1].first, "2026-10-05")
        XCTAssertEqual(spans[1].last, "2026-11-08")
        XCTAssertEqual(spans[1].easyWeeks, 1)
        XCTAssertEqual(spans[1].testWeeks, 1)
        XCTAssertTrue(spans[2].holdsRace)
        XCTAssertEqual(Phases253.factsLine(spans[1]), "5 weeks in your plan, with 1 easy week and 1 test week.")
    }

    func testTodaysLineSaysPhaseKindOfWeekAndRace() {
        // Wed 28 Oct: week 8, an easy week of Base 2; the race is 32 days away.
        let now = Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-10-28")
        XCTAssertEqual(now.weekNumber, 8)
        XCTAssertEqual(now.weekInPhase, 4)
        XCTAssertEqual(Phases253.todayLine(now), "Base 2 \u{00B7} Aerobic development \u{00B7} easy week \u{00B7} race in 5 weeks")
        XCTAssertEqual(Phases253.hereLine(now), "You are here \u{00B7} week 8 of 12")
        // A test week, a normal week, race week.
        XCTAssertEqual(Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-10-13").weekKind, .test)
        XCTAssertEqual(Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-09-09").weekKind, .normal)
        let raceWeek = Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-11-25")
        XCTAssertEqual(Phases253.todayLine(raceWeek), "Build 1 \u{00B7} VO2 work \u{00B7} race week \u{00B7} race in 4 days")
    }

    func testTheLineNeverSaysEasyWeekOverABreak() {
        let now = Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-10-28")
        XCTAssertEqual(Phases253.todayLine(now, pause: .ill),
                       "Base 2 \u{00B7} Aerobic development \u{00B7} resting while ill \u{00B7} race in 5 weeks")
        XCTAssertEqual(Phases253.todayLine(now, pause: .wayBack),
                       "Base 2 \u{00B7} Aerobic development \u{00B7} on your way back \u{00B7} race in 5 weeks")
    }

    func testWhatAPhaseBuildsComesFromThePlanAndTheAppsOwnWords() {
        let spans = Phases253.spans(weeks: weeks(), raceDay: "2026-11-29")
        let base = Phases253.builds(spans[1])
        XCTAssertEqual(base.count, 3)
        XCTAssertEqual(base[0], BlockIntro.text(.base).forIt)
        XCTAssertEqual(base[2], "5 weeks in your plan, with 1 easy week and 1 test week.")
        // A name the app does not know: the plan's facts only, no coaching words.
        let odd = Phases253.spans(weeks: [PhaseWeek253(number: 1, monday: "2026-09-07", phase: "Winter Camp", plannedSeconds: 6.1 * 3600),
                                          PhaseWeek253(number: 2, monday: "2026-09-14", phase: "Winter Camp", plannedSeconds: 6.1 * 3600)], raceDay: nil)
        XCTAssertNil(odd[0].kind)
        XCTAssertEqual(Phases253.builds(odd[0]), ["2 weeks in your plan.", "A usual week holds about 6h 05m."])
    }

    func testWhatComesNextAndWhen() {
        let now = Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-11-05")
        let lines = Phases253.nextLines(now, today: "2026-11-05")
        XCTAssertEqual(lines[0], "Next: Build 1 \u{00B7} VO2 work starts Mon 9 Nov, in 4 days.")
        XCTAssertEqual(lines[1], "What changes: a few sessions are firmer and the long ones get longer.")
        // Base 1 to Base 2 is the same kind and the same usual week: only the date is said.
        let early = Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-09-09")
        XCTAssertEqual(Phases253.nextLines(early, today: "2026-09-09"), ["Next: Base 2 \u{00B7} Aerobic development starts Mon 5 Oct, in 4 weeks."])
        // The last phase.
        let last = Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-11-20")
        XCTAssertEqual(Phases253.nextLines(last, today: "2026-11-20"), ["This is the last phase before the race."])
    }

    func testOutsideThePlanAndWithoutPhases() {
        let before = Phases253.now(weeks: weeks(), raceDay: "2026-11-29", today: "2026-09-01")
        XCTAssertEqual(Phases253.todayLine(before), "Your plan starts Mon 7 Sep \u{00B7} race in 13 weeks")
        let none = Phases253.now(weeks: [], raceDay: nil, today: "2026-09-01")
        XCTAssertNil(Phases253.todayLine(none))
        XCTAssertNil(Phases253.hereLine(none))
        XCTAssertEqual(Phases253.raceWords(daysToRace: 0), "race today")
        XCTAssertEqual(Phases253.raceWords(daysToRace: 1), "race tomorrow")
        XCTAssertNil(Phases253.raceWords(daysToRace: nil))
        XCTAssertEqual(Words253.range("2026-12-02", "2026-12-23"), "2\u{2013}23 Dec")
        XCTAssertEqual(Words253.weekDates(monday: "2026-11-30"), "30 Nov \u{2013} 6 Dec")
        XCTAssertEqual(Words253.length(48 * 60), "48 min")
        XCTAssertEqual(Words253.length(63 * 60), "1h 03m")
    }
}

final class LastTime253Tests: XCTestCase {
    private func s(_ key: String, _ day: String, _ sport: String, _ title: String, _ intensity: String = "Z2", planned: Int = 45,
                   done: Bool = false, minutes: Double = 0, effort: Double = 0, pulse: Double = 0) -> LastTimeSession253 {
        LastTimeSession253(key: key, day: day, sport: sport, title: title, intensity: intensity, plannedMin: planned,
                           done: done, minutes: minutes, effort: effort, pulse: pulse)
    }

    func testLastTimeIsTheLastDoneSessionOfTheSameSportAndSort() {
        let all = [
            s("a", "2026-11-01", "run", "Long run", planned: 100, done: true, minutes: 104, effort: 4),
            s("b", "2026-11-04", "run", "Easy run", done: true, minutes: 44, effort: 2, pulse: 128),
            s("c", "2026-11-08", "run", "Long run", planned: 110),                        // not done: never "last time"
            s("d", "2026-11-11", "run", "Easy run", done: true, minutes: 30, pulse: 131),
            s("e", "2026-11-12", "bike", "Easy spin", done: true, minutes: 50, effort: 3),
            s("f", "2026-11-15", "run", "Long run", planned: 120),
            s("g", "2026-11-18", "run", "Easy run"),
            s("h", "2026-11-19", "run", "Test \u{2014} 30 min all-out", "Z5", planned: 50),
        ]
        // A long run finds the last DONE long run, not the easy run two days before.
        let long = LastTimeRule253.find(for: all[5], among: all)
        XCTAssertEqual(long?.key, "a")
        XCTAssertEqual(long.map(LastTimeRule253.line), "Last time: Sun 1 Nov \u{00B7} 1h 44m \u{00B7} effort 4")
        // An easy run finds the last easy run; no effort recorded, so the pulse is said.
        let easy = LastTimeRule253.find(for: all[6], among: all)
        XCTAssertEqual(easy?.key, "d")
        XCTAssertEqual(easy.map(LastTimeRule253.line), "Last time: Wed 11 Nov \u{00B7} 30 min \u{00B7} pulse 131")
        // A test with no earlier test: nothing.
        XCTAssertNil(LastTimeRule253.find(for: all[7], among: all))
        // The first of its kind: nothing.
        XCTAssertNil(LastTimeRule253.find(for: all[0], among: all))
    }

    func testDoneWithoutATimeCountsAsPlannedAndARestDayHasNoLastTime() {
        let all = [s("a", "2026-11-02", "swim", "Technique swim", done: true),
                   s("b", "2026-11-09", "swim", "Technique swim"),
                   s("r", "2026-11-10", "rest", "Rest day")]
        XCTAssertEqual(LastTimeRule253.find(for: all[1], among: all).map(LastTimeRule253.line), "Last time: Mon 2 Nov \u{00B7} 45 min")
        XCTAssertNil(LastTimeRule253.find(for: all[2], among: all))
        XCTAssertEqual(LastTimeRule253.sort(sport: "run", title: "Test: 5 km", intensity: "", plannedMin: 40, isKey: false, typicalMin: 45), .test)
        XCTAssertEqual(LastTimeRule253.sort(sport: "run", title: "Steady run", intensity: "Z2", plannedMin: 95, isKey: false, typicalMin: 45), .long)
    }
}

final class WeekRecap253Tests: XCTestCase {
    private func run(_ day: String, _ title: String = "Easy run", planned: Double = 45 * 60, done: Bool = false,
                     actual: Double? = nil, key: Bool = false, sport: String = "run", label: String = "Run") -> RecapSession253 {
        RecapSession253(day: day, sport: sport, label: label, title: title, plannedSeconds: planned, done: done, actualSeconds: actual, isKey: key)
    }

    func testAFullWeekReadsWell() {
        let sessions = [
            run("2026-11-09", done: true, actual: 44 * 60),
            run("2026-11-10", "Swim", done: true, actual: 50 * 60, sport: "swim", label: "Swim"),
            run("2026-11-13", "Long run", planned: 150 * 60, done: true, actual: 191 * 60, key: true),
            run("2026-11-14", "Easy spin", done: true, sport: "bike", label: "Bike"),              // done without a time: planned counts
            run("2026-11-17"), run("2026-11-18", "Swim", sport: "swim", label: "Swim"),
            run("2026-11-21", "Long run", planned: 160 * 60, key: true),
        ]
        let recap = WeekRecapRule253.make(monday: "2026-11-09", sessions: sessions, extras: [RecapExtra253(day: "2026-11-12", seconds: 30 * 60)],
                                          feel: ["2026-11-09": 4, "2026-11-10": 4, "2026-11-11": 3, "2026-11-12": 4, "2026-11-13": 4],
                                          biggestBefore: 5 * 3600)
        XCTAssertEqual(recap.title, "Your week \u{00B7} 9\u{2013}15 Nov")
        XCTAssertEqual(recap.lines, ["4 sessions \u{00B7} 5h 30m \u{00B7} your biggest week so far \u{00B7} longest: run 3h 11m \u{00B7} plus 1 extra workout \u{00B7} 30 min \u{00B7} felt Good 4 mornings."])
        XCTAssertEqual(recap.next, "Next week: 3 sessions; the main one is Saturday\u{2019}s long run.")
        XCTAssertEqual(recap.sessions, 4)
    }

    func testAnEmptyWeekIsCalmAndCountsNothingNotDone() {
        let sessions = [run("2026-11-09"), run("2026-11-11"), run("2026-11-17")]
        let recap = WeekRecapRule253.make(monday: "2026-11-09", sessions: sessions)
        XCTAssertEqual(recap.lines, ["No sessions recorded this week.", "Nothing to do."])
        XCTAssertEqual(recap.next, "Next week: 1 session.")
        for word in ["missed", "behind", "less", "of 2", "0 of"] { XCTAssertFalse(recap.text.lowercased().contains(word), word) }
    }

    func testAWeekInsideABreakIsNamedNotJudged() {
        let sessions = [run("2026-12-07"), run("2026-12-09"), run("2026-12-12", done: true, actual: 45 * 60), run("2026-12-15")]
        let week = Set((0..<7).map { PlanView.addDays("2026-12-07", $0) })
        let ill = WeekRecapRule253.make(monday: "2026-12-07", sessions: [sessions[0], sessions[1], sessions[3]], breakDays: week, breakWord: "ill", resting: true)
        XCTAssertEqual(ill.lines, ["You were ill this week.", "Nothing to do."])
        XCTAssertNil(ill.next)   // still resting: next week is not announced
        // He did one easy session while ill: it is counted, the rest is not mentioned.
        let some = WeekRecapRule253.make(monday: "2026-12-07", sessions: sessions, breakDays: week, breakWord: "ill")
        XCTAssertEqual(some.lines, ["You were ill this week.", "1 session \u{00B7} 45 min."])
        XCTAssertEqual(some.next, "Next week: 1 session.")
        // Two days away in a trained week: said among the figures.
        let part = WeekRecapRule253.make(monday: "2026-12-07", sessions: sessions, breakDays: ["2026-12-07", "2026-12-08"], breakWord: "away")
        XCTAssertEqual(part.lines, ["1 session \u{00B7} 45 min \u{00B7} 2 days away."])
    }

    func testTheWindowAndThePastWeeks() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }
        XCTAssertFalse(WeekRecapRule253.showing(now: at(2026, 11, 15, 16), calendar: cal))   // Sunday 16:00
        XCTAssertTrue(WeekRecapRule253.showing(now: at(2026, 11, 15, 17), calendar: cal))    // Sunday 17:00
        XCTAssertTrue(WeekRecapRule253.showing(now: at(2026, 11, 16, 23), calendar: cal))    // Monday night
        XCTAssertFalse(WeekRecapRule253.showing(now: at(2026, 11, 17, 0), calendar: cal))    // Tuesday
        XCTAssertEqual(WeekRecapRule253.week(today: "2026-11-15"), "2026-11-09")
        XCTAssertEqual(WeekRecapRule253.week(today: "2026-11-16"), "2026-11-09")
        // Wed 18 Nov: the weeks of 9 Nov and 2 Nov are over; the plan began on Mon 2 Nov.
        XCTAssertEqual(WeekRecapRule253.pastWeeks(firstDay: "2026-11-03", today: "2026-11-18", sundayEvening: false), ["2026-11-09", "2026-11-02"])
        // Sunday evening: the running week has its recap too.
        XCTAssertEqual(WeekRecapRule253.pastWeeks(firstDay: "2026-11-03", today: "2026-11-22", sundayEvening: true).first, "2026-11-16")
        XCTAssertEqual(WeekRecapRule253.pastWeeks(firstDay: "2026-11-03", today: "2026-11-22", sundayEvening: false).first, "2026-11-09")
    }
}

final class TomorrowWhen253Tests: XCTestCase {
    func testTheAnswerIsForOneDayAndGoneWhenTheDayIsOver() {
        var plan = DayPartPlan253()
        plan = plan.setting(.morning, on: "2026-11-11", today: "2026-11-10")
        XCTAssertEqual(plan.part(on: "2026-11-11"), .morning)
        XCTAssertNil(plan.part(on: "2026-11-12"))
        // The next evening he answers for the day after: yesterday's answer is dropped, today's stays.
        plan = plan.setting(.evening, on: "2026-11-12", today: "2026-11-11")
        XCTAssertEqual(plan.days, ["2026-11-11": "morning", "2026-11-12": "evening"])
        plan = plan.setting(.midday, on: "2026-11-13", today: "2026-11-12")
        XCTAssertEqual(plan.days, ["2026-11-12": "evening", "2026-11-13": "midday"])
        // Taken back.
        XCTAssertNil(plan.setting(nil, on: "2026-11-13", today: "2026-11-12").part(on: "2026-11-13"))
    }

    func testWordsAndANewerBuildsValueIsLeftAlone() throws {
        XCTAssertEqual(TomorrowWhen253.todayLine(.morning, sessions: [(sport: "Run", seconds: 48.0 * 60)]), "This morning: run 48 min")
        XCTAssertEqual(TomorrowWhen253.todayLine(.midday, sessions: [(sport: "Strength", seconds: 1800), (sport: "Run", seconds: 2700)]),
                       "At midday: strength 30 min and run 45 min")
        XCTAssertEqual(TomorrowWhen253.tomorrowLine(.evening, sessions: [(sport: "Swim", seconds: nil)]), "Tomorrow evening: swim")
        XCTAssertNil(TomorrowWhen253.todayLine(.morning, sessions: []))
        let newer = try JSONDecoder().decode(DayPartPlan253.self, from: Data(#"{"format":2,"days":{"2026-11-11":"dawn","2026-11-12":"morning"},"more":true}"#.utf8))
        XCTAssertTrue(newer.isNewer)
        XCTAssertNil(newer.part(on: "2026-11-11"))                 // a word this build does not know is not shown
        XCTAssertEqual(newer.part(on: "2026-11-12"), .morning)
        XCTAssertEqual(newer.setting(.evening, on: "2026-11-12", today: "2026-11-12"), newer)   // and nothing is changed
    }
}

final class RaceResult253Tests: XCTestCase {
    /* Invented: swim 38:05, T1 4:30, bike 3:02:10, T2 2:45, run 1:53:35 = 5:41:05. */
    private func full() -> RaceResult253 {
        RaceResult253(total: 5 * 3600 + 41 * 60 + 5, swim: 38 * 60 + 5, t1: 270, bike: 3 * 3600 + 130, t2: 165, run: 3600 + 53 * 60 + 35,
                      placeOverall: 412, fieldOverall: 1280, placeAgeGroup: 18, fieldAgeGroup: 64, ageGroup: "M55\u{2013}59",
                      sky: "sun", wind: "breezy", airC: 24, waterC: 19, comments: "Calm swim.\nHeadwind on the way back.")
    }

    func testTheTotalIsHisAndTheSplitsOnlySpeakWhenTheyDiffer() {
        var r = full()
        XCTAssertEqual(r.splitsSum, r.total)
        XCTAssertNil(r.totalNote)
        XCTAssertEqual(RaceResult253.words(r.total!), "5h 41m 05s")
        // He enters the official total, 40 seconds more than his splits: both are shown, with the reason.
        r.total = r.total! + 40
        XCTAssertEqual(r.shownTotal?.seconds, 5 * 3600 + 41 * 60 + 45)
        XCTAssertEqual(r.totalNote, "Splits add to 5h 41m 05s.")
        // T1 and T2 are optional: left out, the note says why the splits are short.
        r.t1 = nil; r.t2 = nil
        XCTAssertEqual(r.totalNote, "Splits add to 5h 33m 50s without T1 and T2.")
        // No total entered: the big time is the splits, and says so.
        r.total = nil
        XCTAssertEqual(r.shownTotal?.kind, .fromSplits)
        XCTAssertEqual(r.totalNote, "Added up from your splits without T1 and T2.")
        // One split only: no total is made up.
        let one = RaceResult253(swim: 2400)
        XCTAssertNil(one.shownTotal)
        XCTAssertNil(one.totalNote)
        XCTAssertEqual(one.bar.map(\.leg), [.swim])
    }

    func testWordsForPlaceConditionsAndTheBar() {
        let r = full()
        XCTAssertEqual(RaceResult253.placeWords(r.placeOverall, of: r.fieldOverall), "412 of 1,280")
        XCTAssertEqual(RaceResult253.placeWords(18, of: nil), "18")
        XCTAssertNil(RaceResult253.placeWords(nil, of: 64))
        XCTAssertEqual(r.conditionsLine, "Sunny \u{00B7} breezy \u{00B7} air 24\u{00A0}\u{00B0}C \u{00B7} water 19\u{00A0}\u{00B0}C")
        XCTAssertNil(RaceResult253().conditionsLine)
        XCTAssertEqual(r.bar.map(\.leg), [.swim, .t1, .bike, .t2, .run])
        XCTAssertEqual(r.bar.reduce(0) { $0 + $1.share }, 1, accuracy: 0.0001)
        XCTAssertTrue(RaceResult253().isEmpty)
        XCTAssertFalse(r.isEmpty)
    }

    func testSavedAndReadBackWholeAndANewerVersionIsNeverWrittenOver() throws {
        let r = full()
        let data = try ShelfDoc.valueEncoder.encode(r)
        XCTAssertEqual(try ShelfDoc.valueDecoder.decode(RaceResult253.self, from: data), r)
        // A newer build's value: read as far as it is understood, and Save writes nothing.
        let newer = try JSONDecoder().decode(RaceResult253.self, from: Data(#"{"format":3,"total":20000,"swim":"fast","penalty":120}"#.utf8))
        XCTAssertTrue(newer.isNewer)
        XCTAssertEqual(newer.total, 20000)
        XCTAssertNil(newer.swim)
        XCTAssertNil(RaceResult253.merged(opened: newer, edited: r, current: newer))
    }

    func testSaveKeepsWhatAnotherDeviceChangedMeanwhile() {
        // Opened on the Mac; meanwhile the iPhone saved a comment; on the Mac he changes only the run time.
        let opened = full()
        var onPhone = opened; onPhone.comments = "Added on the phone."
        var edited = opened; edited.run = 3600 + 54 * 60
        let saved = RaceResult253.merged(opened: opened, edited: edited, current: onPhone)
        XCTAssertEqual(saved?.comments, "Added on the phone.")
        XCTAssertEqual(saved?.run, 3600 + 54 * 60)
        XCTAssertEqual(saved?.swim, opened.swim)
        // Nothing on the shelf yet: the page's value is saved as it is.
        XCTAssertEqual(RaceResult253.merged(opened: RaceResult253(), edited: edited, current: nil), edited)
    }

    func testTheWatchsTimesFillAnEmptyResult() {
        let report = RaceReport(day: "2026-11-29", legs: [RaceLegResult(leg: .swim, seconds: 2455), RaceLegResult(leg: .t1, seconds: 262),
                                                           RaceLegResult(leg: .bike, seconds: 10960), RaceLegResult(leg: .run, seconds: 7820)])
        let r = RaceResult253.from(report: report)
        XCTAssertEqual(r?.swim, 2455)
        XCTAssertNil(r?.t2)
        XCTAssertEqual(r?.total, 2455 + 262 + 10960 + 7820)
        XCTAssertNil(RaceResult253.from(report: RaceReport(day: "2026-11-29", legs: [RaceLegResult(leg: .swim, seconds: 2455)])))
    }

    /* "week 14 of 28": weeks are counted to the race week; after it the plan's own count stands. Invented: 30 weeks, race in week 28. */
    func testWeeksAreCountedToTheRaceWeek() {
        let weeks = (0..<30).map { PhaseWeek253(number: $0 + 1, monday: PlanView.addDays("2026-01-05", $0 * 7), phase: $0 < 27 ? "Build" : "Race") }
        let race = PlanView.addDays("2026-01-05", 27 * 7 + 6)
        let mid = Phases253.now(weeks: weeks, raceDay: race, today: PlanView.addDays("2026-01-05", 13 * 7 + 2))
        XCTAssertEqual(mid.weekNumber, 14); XCTAssertEqual(mid.weekCount, 28)
        let raceWeek = Phases253.now(weeks: weeks, raceDay: race, today: race)
        XCTAssertEqual(raceWeek.weekNumber, 28); XCTAssertEqual(raceWeek.weekCount, 28)
        let after = Phases253.now(weeks: weeks, raceDay: race, today: PlanView.addDays(race, 3))
        XCTAssertEqual(after.weekNumber, 29); XCTAssertEqual(after.weekCount, 30)
        XCTAssertEqual(Phases253.now(weeks: weeks, raceDay: nil, today: "2026-01-07").weekCount, 30)
    }
}
