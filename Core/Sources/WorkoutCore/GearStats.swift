import Foundation

/*
 * The numbers on a shoe's or bike's own page (2.29, his pick 3). Counted from
 * the done sessions of its sport on the days it was in use, like its
 * kilometres; the starting kilometres he typed are in the total only.
 */
public struct GearStats: Equatable, Sendable {
    public var totalKm: Double
    public var sessions: Int
    /* Logged kilometres per session that logged a distance; nil when none did. */
    public var perSession: Double?
    public var longest: Double?
    /* Logged kilometres per week in use (at least one week); nil when never in use. */
    public var perWeek: Double?
    public var lastDay: String?
    /* The last six months, oldest first: ("2026-11", km). */
    public var months: [(String, Double)]
    /* Price over the kilometres so far; nil without a price or kilometres. */
    public var costPerKm: Double?
    /* Days it was in use, up to today. */
    public var daysInUse: Int = 0

    public static func == (a: GearStats, b: GearStats) -> Bool {
        a.totalKm == b.totalKm && a.sessions == b.sessions && a.perSession == b.perSession && a.longest == b.longest
            && a.perWeek == b.perWeek && a.lastDay == b.lastDay && a.costPerKm == b.costPerKm && a.daysInUse == b.daysInUse
            && a.months.map(\.0) == b.months.map(\.0) && a.months.map(\.1) == b.months.map(\.1)
    }

    public static func make(_ item: GearItem, _ sessions: [GearSession], today: String) -> GearStats {
        let count = item.count(sessions)
        let mine = item.kind.sport.map { sport in
            sessions.filter { s in s.sport == sport && (s.gearId.map { $0 == item.id } ?? item.periods.contains(where: { $0.contains(s.day) })) }
        } ?? []
        let distances = mine.compactMap { $0.km }.filter { $0 > 0 }
        let logged = distances.reduce(0, +)
        // Days in use, up to today (a retired one up to its last day).
        var days = 0
        for p in item.periods {
            let end = min(p.until ?? PlanView.addDays(today, 1), PlanView.addDays(today, 1))
            var d = p.from, n = 0
            while d < end, n < 4000 { n += 1; d = PlanView.addDays(d, 1) }
            days += n
        }
        let thisMonth = String(today.prefix(7))
        var months: [(String, Double)] = []
        var m = thisMonth
        for _ in 0..<6 {
            months.insert((m, mine.filter { $0.day.hasPrefix(m) }.compactMap { $0.km }.filter { $0 > 0 }.reduce(0, +)), at: 0)
            m = previousMonth(m)
        }
        return GearStats(
            totalKm: count.km,
            sessions: count.sessions,
            perSession: distances.isEmpty ? nil : logged / Double(distances.count),
            longest: distances.max(),
            perWeek: days == 0 ? nil : logged / max(1, Double(days) / 7),
            lastDay: mine.map(\.day).max(),
            months: months,
            costPerKm: (item.price ?? 0) > 0 && count.km > 0 ? item.price! / count.km : nil,
            daysInUse: days)
    }

    /* A retired pair's whole life in one line (2.31, his pick 5): "702 km · 58 runs · 14 months · 2.10 kr per km". */
    public func lifeLine(_ kind: GearKind) -> String {
        let months = Int((Double(daysInUse) / 30.44).rounded())
        let span = daysInUse < 45 ? "\(max(1, Int((Double(daysInUse) / 7).rounded()))) weeks" : months == 1 ? "1 month" : "\(months) months"
        var parts = ["\(SafeNumbers264.whole(totalKm)) km"]
        if kind.sport != nil { parts.append(kind.sessionsWord(sessions)) }
        if daysInUse > 0 { parts.append(span) }
        if let c = costPerKm { parts.append(String(format: "%.2f kr per km", c)) }
        return parts.joined(separator: " \u{00B7} ")
    }

    static func previousMonth(_ ym: String) -> String {
        let parts = ym.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return ym }
        let (y, mo) = parts[1] == 1 ? (parts[0] - 1, 12) : (parts[0], parts[1] - 1)
        return String(format: "%04d-%02d", y, mo)
    }

    /* "today", "yesterday", "3 days ago" — the last run on its page. */
    public static func ago(_ day: String, today: String) -> String {
        var d = day, n = 0
        while d < today, n < 4000 { n += 1; d = PlanView.addDays(d, 1) }
        switch n {
        case 0: return "today"
        case 1: return "yesterday"
        default: return "\(n) days ago"
        }
    }
}
