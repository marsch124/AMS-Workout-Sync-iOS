import Foundation

/*
 * 2.49, four small things a coach would say:
 *   · what "easy" means, on every session of an easy-only step of the way back;
 *   · the plan's own week checked against what he did in the last three weeks;
 *   · "Something hurts" asked about again on the next two mornings;
 *   · one grey line when the test behind his zones is old.
 * Pure: no clock but the `today` handed in. Fixed words only, never medical advice.
 */

// MARK: - what "easy" means

public enum EasyMeans {
    /* A check he can do without a device. */
    public static func easyLine(sport: String) -> String {
        switch sport {
        case "swim": return "Easy = calm breathing, and you could chat at every wall."
        case "strength": return "Easy = light weights. Stop each set while you could do several more."
        default: return "Easy = you can speak in full sentences the whole time."
        }
    }

    public static let stopLine = "Chest pain, a racing pulse or unusual breathlessness: stop, and tap Not well beside the title on Today."

    /*
     * The two lines on a session's page, or none. Shown only while he is on an
     * easy-only step (two easy days, a cold, week 1 back), on a session still to
     * do, from today to the last day of that step ("" or nil: its end is not known yet).
     */
    public static func lines(sport: String, easyOnly: Bool, done: Bool, missed: Bool, day: String, today: String,
                             stepEnds: String?) -> [String] {
        guard easyOnly, sport != "rest", !done, !missed, day >= today else { return [] }
        if let end = stepEnds, !end.isEmpty, day > end { return [] }
        return [easyLine(sport: sport), stopLine]
    }
}

// MARK: - is this week a big jump?

public enum WeekJump {
    /* More than this much above what he did. */
    public static let factor = 1.30
    /* A difference under this many minutes is never worth a card. */
    public static let smallMinutes = 45
    /* The long sessions are offered at this share. */
    public static let longPercent = 80
    /* The finished weeks looked at, and how many of them must be usable. */
    public static let weeksBack = 3
    public static let weeksNeeded = 2
    /* After "Keep my plan": silent this long. */
    public static let coolDownDays = 14

    public struct Verdict: Equatable {
        /* This week's planned minutes, as the plan now stands. */
        public let planned: Int
        /* The mean of the minutes he did in the usable weeks. */
        public let mean: Double
        /* How many of the last three weeks were usable (2 or 3). */
        public let weeks: Int
        public init(planned: Int, mean: Double, weeks: Int) { self.planned = planned; self.mean = mean; self.weeks = weeks }
        public var isJump: Bool {
            Double(planned) > WeekJump.factor * mean && Double(planned) - mean >= Double(WeekJump.smallMinutes)
        }
    }

    /* "This week is 6h 30m. Your last three weeks averaged 4h 10m." */
    public static func why(_ v: Verdict) -> String {
        let count = v.weeks >= 3 ? "three weeks" : "two logged weeks"
        return "Why: this week is \(hours(Double(v.planned))). Your last \(count) averaged \(hours(v.mean))."
    }

    static func hours(_ minutes: Double) -> String { formatDuration((minutes / 5).rounded() * 5 * 60) }
}

extension RuleBookInput {
    /* A week the illness steps touched (ill, resting, the way back, a pause): its minutes say nothing about a normal week. */
    func illnessWeek(_ number: Int) -> Bool {
        let monday = monday(of: number)
        var at = self
        return (0..<7).contains { i in
            at.today = PlanView.addDays(monday, i)
            return RuleBook.ladderStep(at).step != .none
        }
    }

    /*
     * This plan week against the last three finished ones. A week counts with
     * the minutes he DID (logged sessions and counted extras). Left out: a week
     * with nothing logged (the app cannot tell a week off from a week not
     * written down) and a week touched by an illness or its way back. Fewer
     * than two weeks left: no verdict.
     */
    public func weekJumpVerdict(breakWeeks: Set<Int> = []) -> WeekJump.Verdict? {
        let w = todayWeek
        guard w > WeekJump.weeksBack else { return nil }
        // 2.53 (fault): a week of an illness or its way back counts with what he did in it, nothing included.
        // Before, such weeks were left out, so after three ill weeks a full week was measured against the weeks
        // BEFORE the illness and never looked like a jump.
        let done = ((w - WeekJump.weeksBack)..<w).compactMap { n -> Int? in
            let minutes = countedMinutes(week: n)
            return minutes > 0 || illnessWeek(n) || breakWeeks.contains(n) ? minutes : nil
        }
        guard done.count >= WeekJump.weeksNeeded else { return nil }
        return WeekJump.Verdict(planned: plannedMinutes(week: w, in: sessions),
                                mean: Double(done.reduce(0, +)) / Double(done.count), weeks: done.count)
    }
}

extension RuleBook {

    /*
     * WJ · the plan's own jump. Once per plan week, on the first morning the
     * app is opened in it (Monday, or later). Silent in the plan's first three
     * weeks, in an easy, race or wrap-up week and the taper, during an illness
     * and the whole way back, and for 14 days after "Keep my plan".
     * Offers this week's long ride and long run, from today on, at 80 %.
     */
    static func weekJump(_ input: RuleBookInput) -> [Candidate]? {
        let today = input.today, w = input.todayWeek
        // 2.53: also in the week "Back on your plan" — the first full week after an illness is the one that jumps.
        guard input.moment == .morning, !input.easyStretch(today), [.none, .back].contains(ladderStep(input).step) else { return nil }
        if let ill = input.health.illSince, ill <= today, (input.health.symptomFreeSince ?? "9") > today { return nil }
        let tag = input.tag(w)
        if tag == .easy || tag == .race || tag == .wrapup || input.isTaper(w) { return nil }
        let key = "week|\(w)"
        if input.log.contains(where: { $0.trigger == .weekJump && $0.key == key }) { return nil }
        if input.log.contains(where: { $0.trigger == .weekJump && $0.wasKept && daysBetween($0.closedOn, today) < WeekJump.coolDownDays }) {
            return nil
        }
        guard let v = input.weekJumpVerdict(), v.isJump else { return nil }

        let longs = input.sessions.filter {
            input.week(of: $0.day) == w && $0.day >= today && ($0.sport == .bike || $0.sport == .run) && labels($0).long
                && touchable($0, input) && percent($0.plannedMin, WeekJump.longPercent) < $0.plannedMin
        }.sorted { ($0.day, $0.row) < ($1.day, $1.row) }
        guard !longs.isEmpty else { return nil }
        let why = WeekJump.why(v)
        func candidate(_ list: [RBSession]) -> Candidate {
            Candidate(trigger: .weekJump, step: 0, key: key,
                      moves: list.map { .shorten(session: $0.id, minutes: percent($0.plannedMin, WeekJump.longPercent)) },
                      headline: RuleBookWords.longsShorterLine(list), why: why)
        }
        var out = [candidate(longs)]
        if longs.count > 1 {
            // Other choices: only the long run (running loads the legs most), or only the long ride.
            for sport in [RBSport.run, .bike] {
                let some = longs.filter { $0.sport == sport }
                if !some.isEmpty && some.count < longs.count { out.append(candidate(some)) }
            }
        }
        return out
    }

    /*
     * Q3 · still sore two mornings running. The next run of ANY kind in the
     * coming 7 days (intervals and the long run too; never a test, a race
     * simulation or the race) becomes an easy spin of the same length; the
     * other choice is a row. Once in 7 days; offered on the day of the second
     * "Yes" or, when another card was in the way, on one of the two days after.
     */
    static func hurtsOn(_ input: RuleBookInput) -> [Candidate]? {
        let today = input.today
        guard input.settings.somethingHurtsTap, let sore = input.stillSore, sore.day <= today,
              daysBetween(sore.day, today) <= HurtFollowUp.cardDays,
              !input.log.contains(where: { $0.trigger == .hurtsOn && $0.day <= today && daysBetween($0.day, today) < 7 }) else { return nil }
        let end = PlanView.addDays(today, 6)
        guard let run = input.sessions.filter({ $0.sport == .run && $0.day >= today && $0.day <= end && touchable($0, input) })
            .min(by: { ($0.day, $0.row) < ($1.day, $1.row) }) else { return nil }
        let why = HurtFollowUp.whyStillSore(place: sore.place)
        let key = "sore|\(sore.day)"
        return [Candidate(trigger: .hurtsOn, step: 0, key: key, moves: [.makeEasier(session: run.id, instead: .easySpin)],
                          headline: RuleBookWords.easierLine(run, minutes: nil, easier: true, instead: .easySpin), why: why),
                Candidate(trigger: .hurtsOn, step: 0, key: key, moves: [.makeEasier(session: run.id, instead: .row)],
                          headline: RuleBookWords.easierLine(run, minutes: nil, easier: true, instead: .row), why: why)]
    }
}

extension RuleBookWords {
    /* "Sat run: 120 → 95 min" / "Long sessions at 80 %: Sat run 120 → 95 min, Sun bike 180 → 145 min" */
    static func longsShorterLine(_ list: [RBSession]) -> String {
        func target(_ s: RBSession) -> Int { RuleBook.percent(s.plannedMin, WeekJump.longPercent) }
        if list.count == 1, let s = list.first { return easierLine(s, minutes: target(s), easier: false) }
        let parts = list.map { "\(day($0.day)) \($0.sport == .bike ? "bike" : "run") \($0.plannedMin) → \(target($0)) min" }
        return "Long sessions at \(WeekJump.longPercent) %: " + parts.joined(separator: ", ")
    }
}

// MARK: - "Something hurts", asked about again

public enum HurtFollowUp {
    /* What Today shows this morning. */
    public enum Now: Equatable {
        /* The question, with the place he tapped (nil: a tap from before 2.49, its place not kept). */
        case ask(place: String?)
        /* He has answered today: the lines in the question's place for the rest of the day. */
        case answered([String])
    }

    /* Two "yes" in a row, the second one on `day`. */
    public struct Sore: Equatable, Sendable {
        public let place: String?
        public let day: String
        public init(place: String?, day: String) { self.place = place; self.day = day }
    }

    public static let physioLine = "Two days in a row: one for a physio."
    /* The card may still come on the two days after the second "Yes" (when another card was open that day). */
    public static let cardDays = 2

    /* "calf", "Achilles", "knee" — as said in a sentence. */
    public static func placeWord(_ id: String?) -> String? {
        switch id {
        case "calf": return "calf"
        case "achilles": return "Achilles"
        case "knee": return "knee"
        default: return nil
        }
    }

    public static func question(place: String?) -> String {
        placeWord(place).map { "Is your \($0) still sore?" } ?? "Is it still sore?"
    }

    /* Said on the spot, where "Something hurts?" was: what the app noted and what it will do. */
    public static func tapReply(place: String?) -> [String] {
        guard let place else { return ["Good. Nothing is noted."] }
        guard SuggestionKeep.markingPlaces.contains(place), let word = placeWord(place) else {
            return ["Noted. Your plan stays as it is."]
        }
        return ["Noted: your \(word).",
                "If an easy run is coming up, the app may offer rowing instead of that run. It asks about your \(word) again tomorrow morning."]
    }

    public static func whyStillSore(place: String?) -> String {
        let what = placeWord(place).map { "your \($0)" } ?? "it"
        return "Why: \(what) was still sore two mornings running. " + physioLine
    }

    /*
     * The tap this morning's question belongs to: one made yesterday (the first
     * morning), or one made the day before when yesterday's answer was not "No"
     * (the second morning). Two mornings, never more.
     */
    static func anchor(taps: [String], answers: [String: Bool], today: String) -> String? {
        let yesterday = PlanView.addDays(today, -1), before = PlanView.addDays(today, -2)
        if taps.contains(yesterday) { return yesterday }
        if taps.contains(before), answers[yesterday] != false { return before }
        return nil
    }

    public static func now(taps: [String], places: [String: String], answers: [String: Bool], today: String) -> Now? {
        guard let tap = anchor(taps: taps, answers: answers, today: today) else { return nil }
        guard let answer = answers[today] else { return .ask(place: places[tap]) }
        let yesterday = PlanView.addDays(today, -1)
        if !answer { return .answered(["Good. No more questions about it; your plan stays as it is."]) }
        if answers[yesterday] == true {
            return .answered([physioLine, "If a run is coming up this week, the app may offer a bike or row session instead."])
        }
        if tap == yesterday { return .answered(["Noted. The app asks once more tomorrow morning."]) }
        return .answered(["Noted. That was the last question. If it stays sore, that is one for a physio."])
    }

    /* "Yes" yesterday morning and "Yes" this morning. */
    public static func sore(taps: [String], places: [String: String], answers: [String: Bool], today: String) -> Sore? {
        guard let tap = anchor(taps: taps, answers: answers, today: today), answers[today] == true,
              answers[PlanView.addDays(today, -1)] == true else { return nil }
        return Sore(place: places[tap] ?? places[PlanView.addDays(today, -2)], day: today)
    }
}

extension SuggestionKeep {
    public func hurtFollowUp(on today: String) -> HurtFollowUp.Now? {
        guard settings.somethingHurtsTap else { return nil }
        return HurtFollowUp.now(taps: hurtDays, places: hurtPlaces, answers: hurtStill, today: today)
    }

    /* The second "Yes" in a row, said today or on one of the two days before (so a card that could not show that day still can). */
    public func stillSore(on today: String) -> HurtFollowUp.Sore? {
        guard settings.somethingHurtsTap else { return nil }
        for back in 0...HurtFollowUp.cardDays {
            if let s = HurtFollowUp.sore(taps: hurtDays, places: hurtPlaces, answers: hurtStill, today: PlanView.addDays(today, -back)) { return s }
        }
        return nil
    }

    /* His Yes or No this morning; only while the question is really open, and only the newest 30 days are kept. */
    @discardableResult
    public mutating func answerStillSore(_ yes: Bool, on today: String) -> Bool {
        guard case .ask? = hurtFollowUp(on: today) else { return false }
        hurtStill[today] = yes
        let oldest = PlanView.addDays(today, -30)
        hurtStill = hurtStill.filter { $0.key >= oldest }
        hurtPlaces = hurtPlaces.filter { $0.key >= oldest }
        return true
    }
}

// MARK: - when his zones are old

public enum ZonesAge {
    /* Older than 12 weeks. */
    public static let oldAfterDays = 84
    /* An illness that kept him away this many days or more. */
    public static let longIllnessDays = 14

    public enum Sport: String, CaseIterable, Sendable {
        case run, bike, swim

        /* A session's sport, as the app names it (a brick goes by its ride). */
        public init?(session: String) {
            switch session {
            case "run": self = .run
            case "bike", "brick": self = .bike
            case "swim": self = .swim
            default: return nil
            }
        }
    }

    public enum Reason: Equatable, Sendable {
        case old(weeks: Int)
        case beforeIllness
    }

    /* The last day of a test, from the words the plan keeps ("02 Nov–04 Nov 2026", "02 Nov 2026"); nil when they do not read as a day. */
    public static func lastDay(of dates: String) -> String? {
        let last = dates.split(whereSeparator: { "–—-".contains($0) }).last.map(String.init) ?? ""
        let parts = last.split(separator: " ").map(String.init)
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        guard parts.count == 3, let d = Int(parts[0]), (1...31).contains(d), let y = Int(parts[2]), (2000...2100).contains(y),
              let m = months.firstIndex(of: String(parts[1].lowercased().prefix(3))) else { return nil }
        let key = String(format: "%04d-%02d-%02d", y, m + 1, d)
        return parseDayKey(key) == nil ? nil : key
    }

    /* The test behind a sport's zones: run = the newest threshold pulse; bike = the newest bike power (else the pulse); swim = the newest swim pace. */
    public static func test(for sport: Sport, in tests: [TestResult]) -> TestResult? {
        switch sport {
        case .run: return tests.last { $0.lthr != nil }
        case .bike: return tests.last { $0.ftp != nil } ?? tests.last { $0.lthr != nil }
        case .swim: return tests.last { $0.css != nil }
        }
    }

    /*
     * Why a sport's zones count as old, or nil: its test's last day is more
     * than 12 weeks back, or lies before an illness that kept him away 14
     * days or more (from "I'm ill" to the day he felt well; to today while he
     * is still ill). A test whose day is not kept, or lies ahead, says nothing.
     */
    public static func reason(for sport: Sport, tests: [TestResult], illnesses: [RBHealthTaps], today: String) -> Reason? {
        guard let t = test(for: sport, in: tests), let day = lastDay(of: t.dates), day <= today else { return nil }
        let age = RuleBook.daysBetween(day, today)
        if age > oldAfterDays { return .old(weeks: age / 7) }
        let long = illnesses.contains { h in
            guard let ill = h.illSince, ill > day, ill <= today else { return false }
            let end = h.symptomFreeSince.map { min($0, today) } ?? today
            return RuleBook.daysBetween(ill, end) >= longIllnessDays
        }
        return long ? .beforeIllness : nil
    }

    static func words(_ sports: [Sport], _ reason: Reason) -> String {
        let names = sports.map(\.rawValue)
        let list = names.count <= 1 ? names.joined() : names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "")
        switch reason {
        case .old(let weeks):
            return "Your \(list) zones are from a test \(weeks) weeks ago. Go by feel on easy days; a new test is worth it."
        case .beforeIllness:
            return "Your \(list) zones are from a test before your illness. Go by feel on easy days; a new test is worth it once you are back on your plan."
        }
    }

    /* The one grey line in a session's zone sheet, for that session's sport. */
    public static func note(sport: String, tests: [TestResult], illnesses: [RBHealthTaps], today: String) -> String? {
        guard let s = Sport(session: sport), let r = reason(for: s, tests: tests, illnesses: illnesses, today: today) else { return nil }
        return words([s], r)
    }

    /* The Zones page: one line for the sports that share a reason (most often one line in all). */
    public static func pageNotes(tests: [TestResult], illnesses: [RBHealthTaps], today: String) -> [String] {
        var groups: [(Reason, [Sport])] = []
        for s in Sport.allCases {
            guard let r = reason(for: s, tests: tests, illnesses: illnesses, today: today) else { continue }
            if let i = groups.firstIndex(where: { $0.0 == r }) { groups[i].1.append(s) } else { groups.append((r, [s])) }
        }
        return groups.map { words($0.1, $0.0) }
    }
}
