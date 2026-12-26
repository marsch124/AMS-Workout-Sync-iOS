import Foundation

/*
 * 2.53, lane Progress (his picks of 24 Dec 2026): looking back with figures
 * that only grow, one figure per name, and a named break that is not counted.
 *
 * The ONE definition of each figure — every page that shows it calls the
 * function here, so two pages can never disagree:
 *
 *   Done     every session of the plan recorded as done, whatever its day.
 *            Extras are counted beside it ("+18 extras"), never inside it.
 *   Missed   a planned session not recorded as done that he marked missed, or
 *            whose day has passed without a mark — outside a named break.
 *   A break  days named Ill, Travel or Other. A session that PASSED on a break
 *            day is left out of every count (not planned, not missed, not due).
 *            A session he DID on a break day stays: what was done is never lost.
 *   Training done (hours)  the plan's done sessions (the watch's time, else the
 *            planned time) plus the extras that count as training, said so.
 *   Weeks trained  a week with at least one session or training extra done.
 *            Any other week with four or more break days is a break week
 *            (grey): it neither adds nor takes away.
 *
 * Every function takes `breakDays` (day keys, "yyyy-mm-dd") from
 * Breaks253.breakDays; an empty set counts as before. Pure: no clock but the
 * `today` handed in, no files, nothing stored.
 */
public enum LookBack {

    // MARK: - the rule every count shares

    /* A session of the plan (a rest day is none). */
    public static func isSession(_ w: Workout) -> Bool { w.discipline.id != "rest" && !w.dayKey.isEmpty }

    /* Recorded as done: logged and not missed. */
    public static func isDone(_ w: Workout) -> Bool { isSession(w) && w.logged && !w.missed }

    /* The watch's time, else the planned time. */
    public static func seconds(_ w: Workout, _ mapping: Mapping) -> Double {
        Stats.actualSeconds(w, mapping) ?? Plan.plannedSeconds(w, mapping) ?? 0
    }

    /*
     * The plan as every look-back page counts it: a session that passed on a
     * break day is left out; one he did on a break day stays. Any older count
     * (hours per week, per sport, the ★ sessions) run on this plan leaves the
     * break out without knowing about breaks.
     */
    public static func counted(_ plan: [Workout], breakDays: Set<String>) -> [Workout] {
        guard !breakDays.isEmpty else { return plan }
        return plan.filter { !isSession($0) || !breakDays.contains($0.dayKey) || isDone($0) }
    }

    // MARK: - Done and Missed (D5)

    /* Done: the one figure on Sessions and on Progress. */
    public static func done(_ plan: [Workout]) -> Int { plan.filter(isDone).count }

    /* Marked missed, or its day passed without a mark (a break is not looked at here). */
    static func isMissed(_ w: Workout, today: String) -> Bool { isSession(w) && !isDone(w) && (w.missed || w.dayKey < today) }

    /* Missed: the one figure on Sessions and on Progress. */
    public static func missed(_ plan: [Workout], today: String, breakDays: Set<String>) -> Int {
        plan.filter { isMissed($0, today: today) && !breakDays.contains($0.dayKey) }.count
    }

    /*
     * The number on a filter of the Sessions list, for the two names Progress
     * also shows. Nil for any other filter: the list counts those itself.
     */
    public static func chip(_ name: String, _ plan: [Workout], today: String, breakDays: Set<String>) -> Int? {
        switch name {
        case "Done": return done(plan)
        case "Missed": return missed(plan, today: today, breakDays: breakDays)
        default: return nil
        }
    }

    // MARK: the four lists on Sessions and their numbers

    /*
     * The sessions a filter lists. Every session of the plan stands in exactly one of Upcoming, Done and
     * Missed, so the three numbers add up to All. Upcoming and All keep their rest days, which no number counts.
     */
    public static func listed(_ name: String, _ view: PlanView, today: String) -> [Workout] {
        switch name {
        case "Upcoming": return view.visible.filter { $0.dayKey >= today && !$0.logged && !$0.missed }
        case "Done": return view.plan.filter(isDone).reversed()
        case "Missed": return view.plan.filter { isMissed($0, today: today) }.sorted { $0.dayKey > $1.dayKey }
        default: return view.visible
        }
    }

    public struct ListCounts: Equatable {
        public let upcoming: Int, done: Int, missed: Int
        /* Listed without being counted: extras (Done, All), sessions that passed in a break (Missed, All), rest days (Upcoming, All). */
        public let extras: Int, passedInBreak: Int
        public let restAhead: Bool, restAnywhere: Bool
        public var all: Int { upcoming + done + missed }

        public func number(_ name: String) -> Int {
            switch name {
            case "Upcoming": return upcoming
            case "Done": return done
            case "Missed": return missed
            default: return all
            }
        }

        /* The grey line: what the list holds beside its number. Missed has its own line about the break. Nil: number = rows. */
        public func alsoListed(_ name: String) -> String? {
            var parts: [String] = []
            if name == "Done" || name == "All", extras > 0 { parts.append("\(extras) extra\(extras == 1 ? "" : "s")") }
            if name == "All", passedInBreak > 0 { parts.append("\(passedInBreak) that passed in a break") }
            if (name == "Upcoming" && restAhead) || (name == "All" && restAnywhere) { parts.append("rest days") }
            return parts.isEmpty ? nil : "Also listed, not counted: " + parts.joined(separator: ", ") + "."
        }
    }

    public static func listCounts(_ view: PlanView, today: String, breakDays: Set<String>) -> ListCounts {
        let ahead = listed("Upcoming", view, today: today)
        let gone = listed("Missed", view, today: today)
        return ListCounts(upcoming: ahead.filter(isSession).count, done: done(view.plan),
                          missed: missed(view.plan, today: today, breakDays: breakDays),
                          extras: view.extras.count, passedInBreak: gone.filter { breakDays.contains($0.dayKey) }.count,
                          restAhead: ahead.contains { !isSession($0) }, restAnywhere: view.visible.contains { !isSession($0) })
    }

    // MARK: a day of the Year

    /* What one square of the Year shows. */
    public enum YearDay: Equatable {
        case session(sport: String, look: SessionLook)
        case onBreak
        case rest
    }

    /*
     * Something was done that day: the day is done, in the colour of the longest session done. Else its main
     * session by its look. A day without a session is a break day inside a break, else a rest day.
     */
    public static func yearDay(_ day: String, sessions: [Workout], mapping: Mapping, today: String, breakDays: Set<String>) -> YearDay {
        if let did = PlanOverview.main(sessions.filter(isDone), mapping) { return .session(sport: did.discipline.id, look: .done) }
        if let main = PlanOverview.main(sessions, mapping) {
            return .session(sport: main.discipline.id, look: main.look(today: today, breakDays: breakDays))
        }
        return breakDays.contains(day) ? .onBreak : .rest
    }

    public struct SoFar: Equatable {
        /* Done, every day (the figure named "Done"). */
        public let doneAll: Int
        /*
         * Outside a break: the sessions that have an outcome ("planned"), and how many of those were done.
         * An outcome = done (whatever its day), or missed by the one rule (marked missed, or its day passed).
         * So done + missed = planned, and done + doneInBreak = doneAll: the sentence under the figures can
         * never show a number the figures do not (second fix round: "missed 5" stood beside "36 of 40").
         */
        public let planned: Int, done: Int
        /* The figure named "Missed": the one rule above, outside a break. */
        public let missed: Int
        /* On break days: done all the same, and passed or marked missed there (not counted anywhere). */
        public let doneInBreak: Int, passedInBreak: Int
        public var any: Bool { planned + doneInBreak + passedInBreak > 0 || doneAll > 0 }
    }

    public static func soFar(_ plan: [Workout], today: String, breakDays: Set<String>) -> SoFar {
        // One rule for both lines of the card: a session counts once it has an outcome — done, or missed.
        let settled = plan.filter { isDone($0) || isMissed($0, today: today) }
        let outside = settled.filter { !breakDays.contains($0.dayKey) }
        let inside = settled.filter { breakDays.contains($0.dayKey) }
        return SoFar(doneAll: done(plan), planned: outside.count, done: outside.filter(isDone).count,
                     missed: missed(plan, today: today, breakDays: breakDays),
                     doneInBreak: inside.filter(isDone).count, passedInBreak: inside.filter { !isDone($0) }.count)
    }

    /* ★ sessions before today, the break left out; "missed" is the one Missed rule. */
    public static func keys(_ plan: [Workout], today: String, breakDays: Set<String>) -> Glance.Keys {
        Glance.keys(counted(plan, breakDays: breakDays), today: today)
    }

    // MARK: - the season's hours (D5: extras that count as training are in the total, and said)

    /* The first day the plan has a session on. */
    public static func since(_ plan: [Workout]) -> String? { plan.filter(isSession).map(\.dayKey).min() }

    /* The extras that count as training, from the plan's first day to today. */
    public static func trainingExtras(_ extras: [ExtraSummary], since: String?, today: String) -> [ExtraSummary] {
        extras.filter { $0.isTraining && $0.dayKey >= (since ?? "") && $0.dayKey <= today }
    }

    public struct Season: Equatable {
        /* Every session in the plan; those done. */
        public let sessions: Int, done: Int
        /* Time of the plan's done sessions; time of the extras that count as training, and how many. */
        public let planSeconds: Double, extraSeconds: Double
        public let extras: Int
        /* Planned time before today, the break left out; planned time of the whole plan. */
        public let plannedSoFar: Double, plannedAll: Double
        /* Training done: the plan's sessions plus the extras that count. */
        public var training: Double { planSeconds + extraSeconds }
    }

    public static func season(_ plan: [Workout], extras: [ExtraSummary], mapping: Mapping, today: String,
                              breakDays: Set<String>) -> Season {
        let sessions = plan.filter(isSession)
        let own = counted(sessions, breakDays: breakDays)
        let mine = trainingExtras(extras, since: since(plan), today: today)
        return Season(sessions: sessions.count, done: done(plan),
                      planSeconds: sessions.filter(isDone).reduce(0) { $0 + seconds($1, mapping) },
                      extraSeconds: mine.reduce(0) { $0 + $1.seconds }, extras: mine.count,
                      plannedSoFar: own.filter { $0.dayKey < today }.reduce(0) { $0 + (Plan.plannedSeconds($1, mapping) ?? 0) },
                      plannedAll: sessions.reduce(0) { $0 + (Plan.plannedSeconds($1, mapping) ?? 0) })
    }

    /* "Training done 89h 47m · plan 76h 59m + extras 12h 48m"; without extras only the first part. */
    public static func trainingWords(_ s: Season) -> String {
        var line = "Training done " + time(s.training)
        if s.extraSeconds > 0 { line += " \u{00B7} plan " + time(s.planSeconds) + " + extras " + time(s.extraSeconds) }
        return line
    }

    // MARK: - What you built (D2)

    public struct SportBuilt: Identifiable, Equatable {
        public let id: String
        public let label: String
        /* Sessions of the plan done in this sport. */
        public var sessions = 0
        /* Time: the plan's sessions and the extras that count. */
        public var seconds = 0.0
        /* Distance really logged, in km; 0 when none was. */
        public var km = 0.0
    }

    public struct Built: Equatable {
        public let since: String?
        /* Sessions of the plan done; extras that count as training (in the totals); the other extras (not in them). */
        public let sessions: Int, extras: Int, otherExtras: Int
        public let planSeconds: Double, extraSeconds: Double
        /* How many of the done sessions fell on break days (they count: they were done). */
        public let inBreak: Int
        public let sports: [SportBuilt]
        public var seconds: Double { planSeconds + extraSeconds }
        public var any: Bool { sessions + extras > 0 }
    }

    /* The sports named first, in his own order; the others follow by time. */
    static let builtOrder = Disciplines.five.map(\.id)

    public static func built(_ plan: [Workout], extras: [ExtraSummary], mapping: Mapping, today: String,
                             breakDays: Set<String>) -> Built {
        let from = since(plan)
        let doneSessions = plan.filter(isDone)
        let mine = trainingExtras(extras, since: from, today: today)
        let others = extras.filter { !$0.isTraining && $0.dayKey >= (from ?? "") && $0.dayKey <= today }.count
        var rows: [String: SportBuilt] = [:]
        for w in doneSessions {
            var row = rows[w.discipline.id] ?? SportBuilt(id: w.discipline.id, label: w.discipline.label)
            row.sessions += 1
            row.seconds += seconds(w, mapping)
            let km = Stats.actualsOf(w, mapping).km
            if km.isFinite, km > 0 { row.km += km }
            rows[w.discipline.id] = row
        }
        for x in mine {
            var row = rows[x.activity] ?? SportBuilt(id: x.activity, label: Extras.activity(x.activity).label)
            row.seconds += x.seconds
            if let km = DoneTable.number(x.distance) { row.km += km }
            rows[x.activity] = row
        }
        let sorted = rows.values.filter { $0.seconds > 0 || $0.km > 0 || $0.sessions > 0 }.sorted { a, b in
            let ia = builtOrder.firstIndex(of: a.id) ?? Int.max, ib = builtOrder.firstIndex(of: b.id) ?? Int.max
            if ia != ib { return ia < ib }
            return a.seconds != b.seconds ? a.seconds > b.seconds : a.id < b.id
        }
        return Built(since: from, sessions: doneSessions.count, extras: mine.count, otherExtras: others,
                     planSeconds: doneSessions.reduce(0) { $0 + seconds($1, mapping) },
                     extraSeconds: mine.reduce(0) { $0 + $1.seconds },
                     inBreak: doneSessions.filter { breakDays.contains($0.dayKey) }.count, sports: sorted)
    }

    /* "run 137 km" where a distance was logged, else the time: "strength 14h 20m". */
    public static func sportWords(_ s: SportBuilt) -> String {
        s.label.lowercased() + " " + (s.km > 0 ? kmText(s.km) : time(s.seconds))
    }

    /* "96 sessions · 89h 47m · run 137 km · bike 211 km · swim 16 km" */
    public static func builtLine(_ b: Built) -> String {
        (["\(b.sessions) session\(b.sessions == 1 ? "" : "s")", time(b.seconds)] + b.sports.map(sportWords))
            .joined(separator: " \u{00B7} ")
    }

    /* "Done 96 · +18 extras that count as training, 12h 48m, included"; nil without such extras. */
    public static func builtExtrasLine(_ b: Built) -> String? {
        guard b.extras > 0 else { return nil }
        return "Done \(b.sessions) \u{00B7} +\(b.extras) extra\(b.extras == 1 ? "" : "s") that count\(b.extras == 1 ? "s" : "") as training, "
            + time(b.extraSeconds) + ", included"
    }

    // MARK: - How the long ones grew (D3)

    public struct GrewMonth: Identifiable, Equatable {
        public var id: String { month }
        public let month: String          // "2026-11"
        public let key: String, dayKey: String
        public let seconds: Double
        /* Break days in that month: the view draws such a month grey. */
        public let breakDays: Int
    }

    public struct Grew: Identifiable, Equatable {
        public var id: String { kind.rawValue }
        public let kind: PersonalBests.Kind   // ride, run or swim
        public let months: [GrewMonth]
    }

    /*
     * The longest done session of each month, by time, for run, ride and swim:
     * only months with a done session of that sport, the newest `last` of them,
     * and only a sport with two months or more (one month is no growth yet).
     */
    public static func grew(_ plan: [Workout], _ mapping: Mapping, today: String, breakDays: Set<String>, last: Int = 6) -> [Grew] {
        var out: [Grew] = []
        for (kind, sport) in [(PersonalBests.Kind.swim, "swim"), (.ride, "bike"), (.run, "run")] {
            var best: [String: (w: Workout, s: Double)] = [:]
            let mine = plan.filter { isDone($0) && $0.discipline.id == sport && $0.dayKey <= today }
                .sorted { $0.dayKey != $1.dayKey ? $0.dayKey < $1.dayKey : $0.key < $1.key }
            for w in mine {
                let s = seconds(w, mapping), m = PlanOverview.month(of: w.dayKey)
                if s > (best[m]?.s ?? 0) { best[m] = (w, s) }
            }
            let months = best.keys.sorted().suffix(last).compactMap { m -> GrewMonth? in
                guard let b = best[m] else { return nil }
                let ill = breakDays.filter { $0.hasPrefix(m) }.count
                return GrewMonth(month: m, key: b.w.key, dayKey: b.w.dayKey, seconds: b.s, breakDays: ill)
            }
            if months.count >= 2 { out.append(Grew(kind: kind, months: months)) }
        }
        return out
    }

    /* "Sep 55m · Oct 1h 03m · Nov 3h 11m" */
    public static func grewLine(_ g: Grew) -> String {
        g.months.map { ProgressNav.monthShort($0.month) + " " + time($0.seconds) }.joined(separator: " \u{00B7} ")
    }

    // MARK: - Weeks trained (D1: no row to break, no 90 % line)

    public enum WeekKind: String, Equatable { case trained, away, open }

    public struct WeekMark: Identifiable, Equatable {
        public var id: String { start }
        public let start: String
        public let kind: WeekKind
        public let isNow: Bool
    }

    /* A break week: four or more of its seven days lie in a break. */
    public static func isBreakWeek(_ start: String, breakDays: Set<String>) -> Bool {
        guard !breakDays.isEmpty else { return false }
        return (0..<7).filter { breakDays.contains(PlanView.addDays(start, $0)) }.count >= 4
    }

    /* The Mondays of the weeks with at least one session done or one training extra. */
    public static func trainedWeeks(_ plan: [Workout], extras: [ExtraSummary]) -> Set<String> {
        var out = Set(plan.filter(isDone).map { PlanView.weekStart($0.dayKey) })
        for x in extras where x.isTraining && !x.dayKey.isEmpty { out.insert(PlanView.weekStart(x.dayKey)) }
        return out
    }

    /* Every week from the plan's first to this one, oldest first. */
    public static func allWeekMarks(_ plan: [Workout], extras: [ExtraSummary], today: String, breakDays: Set<String>) -> [WeekMark] {
        guard let first = since(plan).map(PlanView.weekStart) else { return [] }
        let now = PlanView.weekStart(today)
        guard first <= now else { return [] }
        let trained = trainedWeeks(plan, extras: extras)
        var out: [WeekMark] = []
        var week = first
        while week <= now, out.count < 600 {
            // Trained first: a break entered later never takes back a week he trained in.
            let kind: WeekKind = trained.contains(week) ? .trained : (isBreakWeek(week, breakDays: breakDays) ? .away : .open)
            out.append(WeekMark(start: week, kind: kind, isNow: week == now))
            week = PlanView.addDays(week, 7)
        }
        return out
    }

    /* The squares: the last `count` of them. */
    public static func weekMarks(_ plan: [Workout], extras: [ExtraSummary], today: String, breakDays: Set<String>,
                                 count: Int = 12) -> [WeekMark] {
        Array(allWeekMarks(plan, extras: extras, today: today, breakDays: breakDays).suffix(count))
    }

    public struct WeekTally: Equatable {
        public let trained: Int, away: Int
    }

    /* Over the whole plan so far. Weeks trained only grows: neither time nor a break entered later lowers it. */
    public static func weekTally(_ plan: [Workout], extras: [ExtraSummary], today: String, breakDays: Set<String>) -> WeekTally {
        let all = allWeekMarks(plan, extras: extras, today: today, breakDays: breakDays)
        return WeekTally(trained: all.filter { $0.kind == .trained }.count, away: all.filter { $0.kind == .away }.count)
    }

    /* How days or weeks in breaks of these kinds are called: "ill", "away", or "on a break" when they differ. */
    public static func awayWord(_ kinds: [BreakKind]) -> String {
        let set = Set(kinds)
        if set == [.ill] { return "ill" }
        if set == [.travel] { return "away" }
        return "on a break"
    }

    /* "12 weeks trained · 3 weeks ill" */
    public static func weekWords(_ t: WeekTally, away: String) -> String {
        var line = "\(t.trained) week\(t.trained == 1 ? "" : "s") trained"
        if t.away > 0 { line += " \u{00B7} \(t.away) week\(t.away == 1 ? "" : "s") \(away)" }
        return line
    }

    // MARK: - a month (D4: "December · 6 sessions · 3h 47m · 22 days ill", no per cent)

    public struct Month: Equatable {
        public let month: String
        /* Today lies in it: the month is still running, and the card says "so far". */
        public let running: Bool
        /* Sessions done; sessions planned so far, the break left out. */
        public let sessionsDone: Int, sessionsPlanned: Int
        public let doneSeconds: Double, plannedSeconds: Double
        /* Extras that count as training, beside the plan's figures. */
        public let extras: Int
        public let extraSeconds: Double
        /* Days with a session or a training extra done. */
        public let daysTrained: Int
        /* Break days in the month, up to today. */
        public let breakDays: Int
    }

    /*
     * The sessions a month counts: those in the month, the break left out, and —
     * while the month still runs — only what was due before today or is already
     * done. The month's tiles and its hours per sport are both counted from these.
     */
    public static func monthPlan(_ plan: [Workout], month: String, today: String, breakDays: Set<String>) -> [Workout] {
        let from = PlanOverview.firstDay(month), to = PlanOverview.lastDay(month)
        return counted(plan, breakDays: breakDays)
            .filter { isSession($0) && $0.dayKey >= from && $0.dayKey <= to && ($0.dayKey < today || isDone($0)) }
    }

    public static func month(_ plan: [Workout], extras: [ExtraSummary], mapping: Mapping, month: String, today: String,
                             breakDays: Set<String>) -> Month {
        let from = PlanOverview.firstDay(month), to = PlanOverview.lastDay(month)
        let due = monthPlan(plan, month: month, today: today, breakDays: breakDays)
        let doneOnes = due.filter(isDone)
        let mine = extras.filter { $0.isTraining && $0.dayKey >= from && $0.dayKey <= min(to, today) }
        let days = Set(doneOnes.map(\.dayKey)).union(mine.map(\.dayKey))
        return Month(month: month, running: today >= from && today <= to, sessionsDone: doneOnes.count, sessionsPlanned: due.count,
                     doneSeconds: doneOnes.reduce(0) { $0 + seconds($1, mapping) },
                     plannedSeconds: due.reduce(0) { $0 + (Plan.plannedSeconds($1, mapping) ?? 0) },
                     extras: mine.count, extraSeconds: mine.reduce(0) { $0 + $1.seconds },
                     daysTrained: days.count,
                     breakDays: breakDays.filter { $0 >= from && $0 <= to }.count)
    }

    /* "22 days ill"; nil without break days. */
    public static func breakDaysWords(_ days: Int, away: String) -> String? {
        days > 0 ? "\(days) day\(days == 1 ? "" : "s") \(away)" : nil
    }

    /* "December so far · 6 sessions · 3h 47m · +1 extra 1h 02m · 22 days ill" — facts only, no per cent. */
    public static func monthLine(_ m: Month, away: String) -> String {
        var parts = [ProgressNav.monthName(m.month) + (m.running ? " so far" : ""),
                     "\(m.sessionsDone) session\(m.sessionsDone == 1 ? "" : "s")", time(m.doneSeconds)]
        if m.extras > 0 { parts.append("+\(m.extras) extra\(m.extras == 1 ? "" : "s") " + time(m.extraSeconds)) }
        if let ill = breakDaysWords(m.breakDays, away: away) { parts.append(ill) }
        return parts.joined(separator: " \u{00B7} ")
    }

    // MARK: - a stretch of days on the Plan page (F6: no per cent, the break left out and said)

    public struct Stretch: Equatable {
        /* Due by today, the break left out, and how many of those were done. */
        public let done: Int, due: Int
        /* Done on a day still to come. */
        public let ahead: Int
        public let doneSeconds: Double
        /* Break days in the stretch, up to today. */
        public let breakDays: Int
    }

    public static func stretch(_ plan: [Workout], _ mapping: Mapping, from: String, to: String, today: String,
                               breakDays: Set<String>) -> Stretch {
        let own = counted(plan, breakDays: breakDays)
        let f = PlanOverview.followed(own, from: from, to: to, today: today)
        let doneOnes = own.filter { isDone($0) && $0.dayKey >= from && $0.dayKey <= to }
        return Stretch(done: f.done, due: f.due, ahead: PlanOverview.doneAhead(own, from: from, to: to, today: today),
                       doneSeconds: doneOnes.reduce(0) { $0 + seconds($1, mapping) },
                       breakDays: breakDays.filter { $0 >= from && $0 <= to }.count)
    }

    // MARK: - twelve finished weeks (no per cent; break weeks grey)

    public struct TwelveWeek: Identifiable, Equatable {
        public var id: String { start }
        public let start: String
        public let planned: Double, actual: Double
        public let away: Bool
    }

    public struct Twelve: Equatable {
        public let weeks: [TwelveWeek]
        /* Everything done in those weeks, break weeks included: what was done counts. */
        public let actual: Double
        public var away: Int { weeks.filter(\.away).count }
    }

    /* Only weeks that hold something, and break weeks (so the gap is seen and named). */
    public static func twelve(_ plan: [Workout], _ mapping: Mapping, today: String, breakDays: Set<String>) -> Twelve {
        let load = Stats.load(Stats.loadRows(counted(plan, breakDays: breakDays), mapping),
                              weekStarts: Stats.completedWeekStarts(12, today: today), endExclusive: PlanView.weekStart(today))
        let first = since(plan).map(PlanView.weekStart) ?? ""
        let weeks = load.weeks.compactMap { w -> TwelveWeek? in
            let away = isBreakWeek(w.start, breakDays: breakDays)
            guard w.planned > 0 || w.actual > 0 || (away && w.start >= first && !first.isEmpty) else { return nil }
            return TwelveWeek(start: w.start, planned: away ? 0 : w.planned, actual: w.actual, away: away)
        }
        return Twelve(weeks: weeks, actual: weeks.reduce(0) { $0 + $1.actual })
    }

    // MARK: - Load (D5: one figure per name)

    /*
     * "Load" is ONE thing in the app: minutes × how hard (1–10), everything he
     * did. This week's figure — the tile at the top of Progress, the Load card
     * and the Plan page's numbers all show this.
     */
    public static func loadThisWeek(_ items: [Load.Item], today: String) -> Double {
        let monday = PlanView.weekStart(today), next = PlanView.addDays(monday, 7)
        return items.filter { $0.dayKey >= monday && $0.dayKey < next }.reduce(0) { $0 + $1.points }
    }

    // MARK: - Is it working? (D5: like with like, named dates, no verdict in red)

    /* Sessions needed in each half before a sport is answered. */
    public static let trendPerHalf = 6
    /* A ride slower than this is no road ride (a trainer, a stop-and-go spin): its kilometres say nothing. */
    public static let slowestRoadRide = 12.0

    /* A ride on a trainer: the words say so. */
    public static func isIndoor(_ w: Workout) -> Bool {
        let hay = (w.title + " " + w.disciplineRaw + " " + w.planned.description).lowercased()
        return ["indoor", "trainer", "turbo", "zwift", "rollers", "spinning"].contains { hay.contains($0) }
    }

    /* Easy: his own effort 1 to 5; without one, a plan that asked for Z1 or Z2 or said easy or recovery. */
    public static func isEasy(_ w: Workout, rpe: Double) -> Bool {
        if rpe >= 1 { return rpe <= 5 }
        let zone = w.planned.intensity
        if let i = Effort.intensity(zone: zone) { return i <= 0.70 + 0.0001 }
        let words = zone.lowercased()
        return words.contains("easy") || words.contains("recovery")
    }

    /*
     * The sessions "Is it working?" may compare: done, outside a break, easy,
     * carrying a distance, a time and a pulse; for the bike, a road ride.
     */
    public static func trendRows(_ plan: [Workout], _ mapping: Mapping, breakDays: Set<String>) -> [Stats.Actuals] {
        plan.filter { isDone($0) && !breakDays.contains($0.dayKey) }.compactMap { w -> Stats.Actuals? in
            let a = Stats.actualsOf(w, mapping)
            guard Stats.usable(a), isEasy(w, rpe: a.rpe) else { return nil }
            if a.sport == "bike" {
                if isIndoor(w) || a.km / (a.minutes / 60) < slowestRoadRide { return nil }
            }
            return a
        }
    }

    /*
     * Per sport: the first half of those sessions against the second half, by
     * count. A sport with fewer than twice `trendPerHalf` waits and says how
     * many it has. A sport with nothing done at all is left out.
     */
    public static func trends(_ plan: [Workout], _ mapping: Mapping, breakDays: Set<String>) -> [Stats.Trend] {
        let rows = trendRows(plan, mapping, breakDays: breakDays)
        let need = trendPerHalf * 2
        var out: [Stats.Trend] = []
        for sport in Stats.trendSports {
            guard plan.contains(where: { isDone($0) && $0.discipline.id == sport }) else { continue }
            let used = rows.filter { $0.sport == sport }.enumerated()
                .sorted { a, b in a.element.dayKey != b.element.dayKey ? a.element.dayKey < b.element.dayKey : a.offset < b.offset }
                .map(\.element)
            guard used.count >= need else {
                out.append(Stats.Trend(sport: sport, enough: false, have: used.count, need: need, usable: used.count, easyOnly: true,
                                       sessions: used.count, then: nil, now: nil, change: 0, speedChange: 0, hrChange: 0, verdict: "level"))
                continue
            }
            let middle = used.count / 2
            let then = Stats.half(Array(used.prefix(middle))), now = Stats.half(Array(used.suffix(middle)))
            let change = then.perBeat > 0 ? (now.perBeat - then.perBeat) / then.perBeat : 0
            out.append(Stats.Trend(sport: sport, enough: true, have: used.count, need: need, usable: used.count, easyOnly: true,
                                   sessions: used.count, then: then, now: now, change: change,
                                   speedChange: then.speed > 0 ? (now.speed - then.speed) / then.speed : 0,
                                   hrChange: then.hr > 0 ? (now.hr - then.hr) / then.hr : 0, verdict: Stats.verdict(change)))
        }
        return out
    }

    /* The one word for a sport's answer: no per cent, nothing judged. */
    public static func trendWord(_ verdict: String) -> String {
        switch verdict {
        case "better": return "Better"
        case "down": return "A little lower"
        default: return "Steady"
        }
    }

    // MARK: - words

    /* The one way the app writes a length of time: "66h 08m", "45m", "0m". */
    public static func time(_ seconds: Double) -> String {
        seconds < 60 ? "0m" : formatDuration((seconds / 60).rounded() * 60)
    }

    /* "137 km" from ten kilometres up, "9.4 km" below. */
    public static func kmText(_ km: Double) -> String {
        km >= 10 ? "\(SafeNumbers264.whole(km)) km" : jsNumberString((km * 10).rounded() / 10) + " km"
    }
}

/*
 * The break days, worked out once per change of the break list (or of the day) and reused: every card, row and
 * square asks for them, several times each.
 */
public struct BreakDayCache {
    private var list: [TrainingBreak] = []
    private var today = ""
    private var days = Set<String>()
    /* How often they were really worked out (for the data test). */
    public private(set) var rounds = 0

    public init() {}

    public mutating func days(_ list: [TrainingBreak], today: String) -> Set<String> {
        if rounds > 0, today == self.today, list == self.list { return days }
        self.list = list
        self.today = today
        days = Breaks253.breakDays(list, today: today)
        rounds += 1
        return days
    }
}
