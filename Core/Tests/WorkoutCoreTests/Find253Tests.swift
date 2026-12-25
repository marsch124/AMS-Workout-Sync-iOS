import XCTest
@testable import WorkoutCore

/* 2.53 lane "find": one small data test per rule. Every date and number is invented. */
final class Find253Tests: XCTestCase {

    // MARK: how a session is drawn

    func testLook253APastSessionWithoutAMarkIsMissedNeverToDo() {
        let today = "2026-12-24"
        func look(_ day: String, logged: Bool = false, missed: Bool = false, breaks: Set<String> = []) -> SessionLook {
            SessionRules253.look(day: day, today: today, logged: logged, missed: missed, breakDays: breaks)
        }
        XCTAssertEqual(look("2026-12-23"), .missed, "yesterday, no mark: missed by itself")
        XCTAssertEqual(look("2026-12-24"), .toDo, "today is still to do")
        XCTAssertEqual(look("2026-12-30"), .toDo)
        XCTAssertEqual(look("2026-12-10", logged: true), .done, "done stays done")
        XCTAssertEqual(look("2026-12-26", missed: true), .missed, "he said so himself")
        XCTAssertEqual(look("2026-12-26", logged: true, missed: true), .missed, "a missed mark waiting to be sent")
        let ill: Set<String> = ["2026-12-10", "2026-12-11", "2026-12-25"]
        XCTAssertEqual(look("2026-12-11", breaks: ill), .onBreak, "an ill day is the break's, not a miss")
        XCTAssertEqual(look("2026-12-11", missed: true, breaks: ill), .onBreak)
        XCTAssertEqual(look("2026-12-10", logged: true, breaks: ill), .done, "what he did while ill still counts as done")
        XCTAssertEqual(look("2026-12-25", breaks: ill), .onBreak, "a break still running")
    }

    // MARK: what may be changed

    func testChange253APastSessionWithoutAMarkCannotBeMovedSwappedOrDragged() {
        let today = "2026-12-24"
        func can(_ day: String, logged: Bool = false, missed: Bool = false, rest: Bool = false) -> Bool {
            SessionRules253.canChange(day: day, today: today, logged: logged, missed: missed, isRest: rest)
        }
        XCTAssertFalse(can("2026-12-23"), "yesterday without a mark: gone, no catching up")
        XCTAssertFalse(can("2026-12-01"))
        XCTAssertTrue(can("2026-12-24"), "today")
        XCTAssertTrue(can("2026-12-31"))
        XCTAssertFalse(can("2026-12-26", logged: true), "done stays on its day")
        XCTAssertFalse(can("2026-12-26", missed: true), "missed is gone")
        XCTAssertFalse(can("2026-12-26", rest: true))
        XCTAssertFalse(SessionRules253.canLand(on: "2026-12-23", today: today), "never onto a day that has passed")
        XCTAssertTrue(SessionRules253.canLand(on: today, today: today))
        XCTAssertNil(SessionRules253.whyNot(day: today, today: today, logged: false, missed: false, isRest: false))
        let why = SessionRules253.whyNot(day: "2026-12-23", today: today, logged: false, missed: false, isRest: false) ?? ""
        XCTAssertTrue(why.contains("passed"), why)
        for words in [why, SessionRules253.pastDayWords] {
            for guilt in ["behind", "catch", "owe", "make up"] { XCTAssertFalse(words.lowercased().contains(guilt), words) }
        }
    }

    func testChange253SwapOffersOnlySessionsOfTodayOrLater() {
        let today = "2026-12-24"
        func session(_ key: String, _ day: String, logged: Bool = false, missed: Bool = false, sport: String = "run") -> Workout {
            var w = Workout(key: key, sheet: "Plan", row: 1, rows: [1], date: parseDayKey(day)!, dayKey: day,
                            disciplineRaw: sport, discipline: Disciplines.five.first { $0.id == sport } ?? Disciplines.other,
                            title: key, phase: "", sections: [], planned: Planned(durationRaw: nil, distanceRaw: nil, intensity: "", description: ""), results: [:], loggedInSheet: logged, missed: missed)
            w.logged = logged
            return w
        }
        let mine = session("mine", today)
        let shown = [mine, session("yesterday", "2026-12-23"), session("tomorrow", "2026-12-25"),
                     session("done", "2026-12-25", logged: true), session("missed", "2026-12-26", missed: true),
                     session("later", "2026-12-27", sport: "swim")]
        XCTAssertEqual(Sync.swapCandidates(for: mine, in: shown, today: today).map(\.workout.key), ["tomorrow", "later"])
        XCTAssertTrue(Sync.swapCandidates(for: session("old", "2026-12-22"), in: shown, today: today).isEmpty,
                      "a past session is offered no swap at all")
        XCTAssertTrue(Sync.swapCandidates(for: mine, in: shown).contains { $0.workout.key == "yesterday" },
                      "without a day the old answer stands (the plan check tool)")
    }

    func testChange253ShortenOffersOnlyShorterLengthsToPick() {
        XCTAssertEqual(Shorten253.choices(planned: 60), [45, 30, 20])
        XCTAssertEqual(Shorten253.choices(planned: 90), [70, 45, 30])
        XCTAssertEqual(Shorten253.choices(planned: 15), [10])
        XCTAssertEqual(Shorten253.choices(planned: 10), [], "nothing shorter than ten minutes")
        XCTAssertEqual(Shorten253.choices(planned: 0), [])
        for planned in 0...300 {
            let c = Shorten253.choices(planned: planned)
            XCTAssertTrue(c.allSatisfy { $0 < planned && $0 >= 10 && $0 % 5 == 0 }, "\(planned): \(c)")
            XCTAssertEqual(c, c.sorted(by: >), "longest first")
            XCTAssertEqual(Set(c).count, c.count)
        }
    }

    // MARK: search

    func testSearch253FindsWholeWordsFromTheirStart() {
        func entry(_ id: String, _ title: String, day: String = "2026-11-25") -> SearchEntry {
            SearchEntry(id: id, kind: .session, dayKey: day, group: .toCome, sportId: "run", sportLabel: "Run", title: title)
        }
        let list = [entry("a", "Easy run with 4x20 s strides"), entry("b", "Long ride, steady"),
                    entry("c", "Two rides back to back", day: "2025-11-02"), entry("d", "Override the plan")]
        func ids(_ q: String) -> [String] { SessionSearch.results(q, in: list).flatMap { $0.hits.map(\.entry.id) }.sorted() }
        XCTAssertEqual(ids("ride"), ["b", "c"], "\"ride\" finds ride and rides, never strides or override")
        XCTAssertEqual(ids("strides"), ["a"])
        XCTAssertEqual(ids("stri"), ["a"], "the start of a word is enough while he types")
        XCTAssertEqual(ids("25"), ["a", "b", "d"], "the 25th, not the year 2025")
        XCTAssertEqual(ids("2026-11-25"), ["a", "b", "d"])
        XCTAssertEqual(ids("4x20"), ["a"])
        XCTAssertEqual(SearchEntry.Group.toCome.rawValue, "Upcoming", "one word for what is ahead")
    }

    // MARK: five tabs, Settings is the gear

    func testTabs253EveryLinkStillLandsAndSettingsOpensOverToday() {
        XCTAssertEqual(PhoneTabs253.tabs, ["today", "plan", "progress", "body", "coach"])
        XCTAssertEqual(PhoneTabs253.landing(page: "settings"), .init(tab: "today", settings: true))
        XCTAssertEqual(PhoneTabs253.landing(page: "Settings"), .init(tab: "today", settings: true))
        XCTAssertEqual(PhoneTabs253.landing(page: "sessions"), .init(tab: "plan", settings: false))
        XCTAssertEqual(PhoneTabs253.landing(page: "plan"), .init(tab: "plan", settings: false))
        XCTAssertEqual(PhoneTabs253.landing(page: "glance"), .init(tab: "progress", settings: false))
        XCTAssertEqual(PhoneTabs253.landing(page: "coach"), .init(tab: "coach", settings: false))
        XCTAssertEqual(PhoneTabs253.landing(page: "nonsense"), .init(tab: "today", settings: false))
        for page in SystemLink.pages + ["today"] {
            let l = PhoneTabs253.landing(page: page)
            XCTAssertTrue(PhoneTabs253.tabs.contains(l.tab), page)
            XCTAssertEqual(l.settings, page == "settings", page)
        }
    }

    // MARK: a window left open

    func testDayTurn253WeekAndMonthFollowTodayUnlessHeSteppedAway() {
        // Left open on Wed 16 Dec, looked at again on Thu 24 Dec.
        XCTAssertEqual(DayTurn253.week(shown: "2026-12-14", was: "2026-12-16", now: "2026-12-24"), "2026-12-21")
        XCTAssertEqual(DayTurn253.week(shown: "", was: "2026-12-16", now: "2026-12-24"), "2026-12-21")
        XCTAssertEqual(DayTurn253.week(shown: "2026-11-30", was: "2026-12-16", now: "2026-12-24"), "2026-11-30",
                       "a week he stepped to on purpose stays")
        XCTAssertEqual(DayTurn253.month(shown: "2026-12", was: "2026-12-31", now: "2027-01-01"), "2027-01")
        XCTAssertEqual(DayTurn253.month(shown: "2026-10", was: "2026-12-31", now: "2027-01-01"), "2026-10")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let lateEvening = Date(timeIntervalSince1970: 1_798_156_800 - 600)   // ten minutes before a UTC midnight
        XCTAssertEqual(DayTurn253.secondsToMidnight(from: lateEvening, calendar: cal), 602, accuracy: 0.5)
    }

    // MARK: old version warning

    func testDevices253OlderVersionIsNamedAndALongUnseenDeviceDropsOff() {
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        func seen(_ kind: String, _ version: String, daysAgo: Double, this: Bool = false) -> DeviceVersions253.Seen {
            .init(id: kind + version, kind: kind, version: version, build: "1", lastMet: now.addingTimeInterval(-daysAgo * 86400), isThis: this)
        }
        let all = [seen("iPhone", "2.53", daysAgo: 0, this: true), seen("Mac", "2.53", daysAgo: 3),
                   seen("iPad", "2.34", daysAgo: 19), seen("iPad", "2.11", daysAgo: 61)]
        XCTAssertEqual(DeviceVersions253.shown(all, now: now).map(\.version), ["2.53", "2.53", "2.34"],
                       "not seen for more than 60 days: off the list")
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(DeviceVersions253.lines(all, now: now, timeZone: utc), ["Your iPad ran 2.34 when last seen, 4 Dec. Update it."],
                       "only what is known: it may have been updated since")
        let mine = [seen("Mac", "2.51.1", daysAgo: 0, this: true), seen("iPhone", "2.53", daysAgo: 1)]
        XCTAssertEqual(DeviceVersions253.lines(mine, now: now), ["This Mac runs 2.51.1. Update it."])
        XCTAssertTrue(DeviceVersions253.lines([seen("iPhone", "2.53", daysAgo: 0, this: true)], now: now).isEmpty)
        XCTAssertTrue(DeviceVersions253.lines([], now: now).isEmpty, "a new phone with nothing on it")
        XCTAssertLessThan(DeviceVersions253.compare("2.9", "2.10"), 0, "numbers, not letters")
        XCTAssertEqual(DeviceVersions253.compare("2.53", "2.53.0"), 0)
        XCTAssertGreaterThan(DeviceVersions253.compare("2.51.1", "2.51"), 0)
        let old = [seen("iPad", "2.34", daysAgo: 400, this: true)]
        XCTAssertEqual(DeviceVersions253.shown(old, now: now).count, 1, "this device is always listed")
    }

    // MARK: the Mac's words

    func testWords253TheMacClicksAndIsNoPhone() {
        XCTAssertEqual(DeviceWords253.forMac("Tap a month to open it"), "Click a month to open it")
        XCTAssertEqual(DeviceWords253.forMac("One tap away: tap the card."), "One click away: click the card.")
        XCTAssertEqual(DeviceWords253.forMac("Logged on this phone"), "Logged on this Mac")
        XCTAssertEqual(DeviceWords253.forMac("Tape the tapas"), "Tape the tapas", "whole words only")
        XCTAssertEqual(DeviceWords253.words("Tap it", mac: false), "Tap it")
        XCTAssertEqual(DeviceWords253.words("Tap it", mac: true), "Click it")
    }

    // MARK: the Key

    func testKey253EveryMarkHasOneShortMeaningAndEveryPageItsRows() {
        let meanings = KeyMark.allCases.map(\.meaning)
        XCTAssertEqual(Set(meanings).count, meanings.count, "no meaning is given to two marks")
        XCTAssertEqual(Set(KeyMark.allCases.map(\.name)).count, KeyMark.allCases.count, "no two marks look the same in words")
        for mark in KeyMark.allCases {
            let words = mark.meaning.split(separator: " ").count
            XCTAssertTrue((1...KeyTable253.mostWords).contains(words), "\(mark): \(mark.meaning)")
            XCTAssertTrue(mark.meaning.hasSuffix("."), mark.meaning)
            for computer in ["sync", "file", "format", "token", "cache"] {
                XCTAssertFalse(mark.meaning.lowercased().contains(computer), mark.meaning)
            }
        }
        var used = Set<KeyMark>()
        for page in KeyPage.allCases {
            let marks = KeyTable253.marks(on: page)
            XCTAssertGreaterThanOrEqual(marks.count, 3, page.rawValue)
            XCTAssertEqual(Set(marks).count, marks.count, "\(page): a mark listed twice")
            used.formUnion(marks)
        }
        XCTAssertEqual(used, Set(KeyMark.allCases), "no mark without a page")
        // A past session without a mark is "Missed" everywhere: no page that draws sessions is without it,
        // and no page says "To do" without also saying what missed looks like.
        for page in KeyPage.allCases where KeyTable253.marks(on: page).contains(.toDo) {
            XCTAssertTrue(KeyTable253.marks(on: page).contains(.missed), page.rawValue)
        }
        XCTAssertFalse(KeyMark.missed.meaning.lowercased().contains("to do"))
        // Drawn as the page draws it: no two marks of a page read the same, green round a thing is never Today,
        // and hatching is named only where something is hatched.
        for page in KeyPage.allCases {
            let names = KeyTable253.marks(on: page).map { $0.name(on: page) }
            XCTAssertEqual(Set(names).count, names.count, page.rawValue)
            XCTAssertFalse(KeyMark.today.name(on: page).lowercased().contains("green outline"), page.rawValue)
        }
        XCTAssertEqual(KeyMark.missed.name(on: .sessionsList), "Grey frame")
        XCTAssertFalse(KeyTable253.marks(on: .session).contains(.missed), "said in words there")
    }

    // MARK: "Edit the session…" and links

    func testEdit253APastSessionNotDoneKeepsItsDay() {
        let today = "2026-12-24"
        func refuse(_ from: String, _ to: String, logged: Bool = false, missed: Bool = false) -> String? {
            SessionRules253.refuseDay(from: from, to: to, today: today, logged: logged, missed: missed)
        }
        XCTAssertNotNil(SessionRules253.dayStays(day: "2026-12-21", today: today, logged: false, missed: false))
        XCTAssertNotNil(refuse("2026-12-21", "2026-12-28"), "no catching up")
        XCTAssertNotNil(refuse("2026-12-24", "2026-12-28", missed: true), "marked missed is gone too")
        XCTAssertNil(refuse("2026-12-21", "2026-12-21"), "its words and length can still be mended")
        XCTAssertNil(refuse("2026-12-24", "2026-12-28"))
        XCTAssertEqual(refuse("2026-12-26", "2026-12-20"), SessionRules253.pastDayWords)
        XCTAssertNil(SessionRules253.dayStays(day: "2026-12-24", today: today, logged: false, missed: false))
    }

    func testEdit253ADonePassedSessionKeepsItsDayToo() {
        // Monday's run passed and is done. Edit › Day = Thursday, then "Not done after all", left an open run on Thursday.
        let today = "2026-12-24"
        func refuse(_ from: String, _ to: String) -> String? {
            SessionRules253.refuseDay(from: from, to: to, today: today, logged: true, missed: false)
        }
        XCTAssertEqual(SessionRules253.dayStays(day: "2026-12-21", today: today, logged: true, missed: false), SessionRules253.passedStaysWords,
                       "the Edit page shows the day as words, no picker")
        XCTAssertEqual(refuse("2026-12-21", "2026-12-28"), SessionRules253.passedStaysWords, "not to a later day")
        XCTAssertNotNil(refuse("2026-12-21", "2026-12-20"), "nor to an earlier one: it has passed, it stays")
        XCTAssertNil(refuse("2026-12-21", "2026-12-21"), "its words and length can still be mended")
        // Done today, or done early on a coming day: the day is not past, it may still be corrected.
        XCTAssertNil(SessionRules253.dayStays(day: "2026-12-24", today: today, logged: true, missed: false))
        XCTAssertNil(refuse("2026-12-24", "2026-12-23"))
        XCTAssertNil(refuse("2026-12-26", "2026-12-24"))
        // The words are the same as for a passed session that is not done: one sentence for one thing.
        XCTAssertEqual(SessionRules253.dayStays(day: "2026-12-21", today: today, logged: false, missed: false), SessionRules253.passedStaysWords)
    }

    func testTabs253TheSettingsLinkLeavesSettingsOpen() {
        let landing = PhoneTabs253.landing(page: "settings")
        XCTAssertTrue(landing.settings)
        XCTAssertFalse(PhoneTabs253.closesSettings(turningTo: landing.tab), "turning to its own tab must not close it")
        for tab in PhoneTabs253.tabs where tab != landing.tab { XCTAssertTrue(PhoneTabs253.closesSettings(turningTo: tab)) }
    }

    /* A rest day cannot be missed: once its day has passed it is still a rest day; in a break it is the break's. */
    func testAPassedRestDayIsNeverMissed() throws {
        let rest = Disciplines.rest
        func day(_ d: String, sport: Discipline, logged: Bool = false, missed: Bool = false) -> Workout {
            var w = Workout(key: d, sheet: "Plan", row: 1, rows: [1], date: parseDayKey(d)!, dayKey: d,
                            disciplineRaw: sport.id, discipline: sport, title: d, phase: "", sections: [],
                            planned: Planned(durationRaw: nil, distanceRaw: nil, intensity: "", description: ""), results: [:], loggedInSheet: logged, missed: missed)
            w.logged = logged
            return w
        }
        let today = "2026-12-24"
        XCTAssertEqual(day("2026-12-20", sport: rest).look(today: today), .toDo)
        XCTAssertEqual(day("2026-12-20", sport: rest).look(today: today, breakDays: ["2026-12-20"]), .onBreak)
        XCTAssertEqual(day("2026-12-20", sport: rest, missed: true).look(today: today), .missed)
        // A session of a sport on the same passed day is Missed, as before.
        let run = try XCTUnwrap(Disciplines.five.first { $0.id == "run" })
        XCTAssertEqual(day("2026-12-20", sport: run).look(today: today), .missed)
    }
}
