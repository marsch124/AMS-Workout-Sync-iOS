import Foundation

/*
 * Shoes and bikes (round 28, pick 37). Each item is one key on the shelf
 * (`gear/<id>`), so two devices editing two shoes both win. Kilometres are never
 * stored as a running total (a total added on two devices would be wrong): they
 * are the starting figure he typed plus the logged distance of every done session
 * of the kind's sport, on the days the item was in use. Pure; the app hands in the
 * sessions.
 */

public enum GearKind: String, Codable, CaseIterable, Sendable {
    case shoes, bike, other

    public var word: String {
        switch self {
        case .shoes: return "Running shoes"
        case .bike: return "Bike"
        case .other: return "Other"
        }
    }

    /* The plan's sport whose sessions count; Other counts nothing by itself. */
    public var sport: String? {
        switch self {
        case .shoes: return "run"
        case .bike: return "bike"
        case .other: return nil
        }
    }

    /* "14 runs" */
    public func sessionsWord(_ n: Int) -> String {
        switch self {
        case .shoes: return n == 1 ? "1 run" : "\(n) runs"
        case .bike: return n == 1 ? "1 ride" : "\(n) rides"
        case .other: return n == 1 ? "1 session" : "\(n) sessions"
        }
    }
}

/*
 * What a pair is for (2.31, his pick 2): two pairs can be in use side by side,
 * one for easy runs and one for fast runs. "Any" is the one pair for everything,
 * as before.
 */
public enum GearRole: String, Codable, CaseIterable, Sendable {
    case any, easy, fast

    public var word: String {
        switch self {
        case .any: return "Every run"
        case .easy: return "Easy runs"
        case .fast: return "Fast runs"
        }
    }

    /* Two roles that would both take the same run: putting one in use puts the other aside. */
    public func clashes(with other: GearRole) -> Bool { self == .any || other == .any || self == other }
}

/* A stretch of days it was the one in use: `from` counts, `until` (the day it was swapped out) does not. */
public struct GearPeriod: Codable, Equatable, Sendable {
    public var from: String
    public var until: String?

    public init(from: String, until: String? = nil) { self.from = from; self.until = until }

    public func contains(_ day: String) -> Bool { day >= from && (until.map { day < $0 } ?? true) }
}

/* One logged session, as the app reads it from the plan; `km` is nil or 0 when no distance was logged. */
public struct GearSession: Equatable, Sendable {
    public var day: String
    public var sport: String
    public var km: Double?
    /* The pair or bike it was done with: picked on the log (2.31), or filled in by GearAssign. Nil = the one in use that day. */
    public var gearId: String?
    /* Zone 3 or above in the plan: a fast session, for the fast pair. */
    public var hard: Bool

    public init(day: String, sport: String, km: Double?, gearId: String? = nil, hard: Bool = false) {
        self.day = day; self.sport = sport; self.km = km; self.gearId = gearId; self.hard = hard
    }
}

public struct GearCount: Equatable, Sendable {
    public var km: Double
    /* Done sessions of its sport while it was in use. */
    public var sessions: Int
    /* Of those, how many logged no distance and so counted nothing. */
    public var withoutDistance: Int
}

public struct GearItem: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var kind: GearKind
    public var periods: [GearPeriod]
    public var startKm: Double
    public var limitKm: Double?
    public var retired: Bool
    /* Kept when it was retired, so the figure never moves afterwards. */
    public var finalKm: Double?
    /* Its own page (2.29, his pick 3): all optional, typed on Change. The photo is a key of its own (`gearphoto/<id>`). */
    public var model: String = ""
    public var boughtOn: String?
    public var price: Double?
    public var size: String = ""
    public var note: String = ""
    public var role: GearRole = .any

    public init(id: String = UUID().uuidString, name: String, kind: GearKind, since: String? = nil,
                startKm: Double = 0, limitKm: Double? = nil) {
        self.id = id; self.name = name; self.kind = kind
        self.periods = since.map { [GearPeriod(from: $0)] } ?? []
        self.startKm = startKm; self.limitKm = limitKm
        self.retired = false; self.finalKm = nil
    }

    private enum Key: String, CodingKey { case id, name, kind, periods, startKm, limitKm, retired, finalKm, model, boughtOn, price, size, note, role }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        name = (try? c.decodeIfPresent(String.self, forKey: .name)) ?? ""
        kind = (try? c.decodeIfPresent(GearKind.self, forKey: .kind)) ?? .other
        periods = (try? c.decodeIfPresent([GearPeriod].self, forKey: .periods)) ?? []
        startKm = max(0, (try? c.decodeIfPresent(Double.self, forKey: .startKm)) ?? 0)
        if let l = try? c.decodeIfPresent(Double.self, forKey: .limitKm), l > 0 { limitKm = l } else { limitKm = nil }
        retired = (try? c.decodeIfPresent(Bool.self, forKey: .retired)) ?? false
        finalKm = try? c.decodeIfPresent(Double.self, forKey: .finalKm)
        model = (try? c.decodeIfPresent(String.self, forKey: .model)) ?? ""
        boughtOn = try? c.decodeIfPresent(String.self, forKey: .boughtOn)
        if let p = try? c.decodeIfPresent(Double.self, forKey: .price), p > 0 { price = p } else { price = nil }
        size = (try? c.decodeIfPresent(String.self, forKey: .size)) ?? ""
        note = (try? c.decodeIfPresent(String.self, forKey: .note)) ?? ""
        role = (try? c.decodeIfPresent(GearRole.self, forKey: .role)) ?? .any
    }

    /* The one in use now: not retired, and its last stretch is still open. */
    public var inUse: Bool { !retired && periods.last.map { $0.until == nil } ?? false }

    /* The day its current (or last) stretch began. */
    public var since: String? { periods.last?.from }

    /* Kilometres so far, and what was counted. A retired one shows the figure it was retired with. */
    public func count(_ sessions: [GearSession]) -> GearCount {
        var km = startKm, n = 0, without = 0
        if let sport = kind.sport {
            for s in sessions where s.sport == sport && (s.gearId.map { $0 == id } ?? periods.contains(where: { $0.contains(s.day) })) {
                n += 1
                if let d = s.km, d > 0 { km += d } else { without += 1 }
            }
        }
        if retired, let f = finalKm { km = f }
        return GearCount(km: km, sessions: n, withoutDistance: without)
    }

    /* "14 runs, 3 without a distance"; Other says what it counts. */
    public func countWords(_ c: GearCount) -> String {
        guard kind.sport != nil else { return "Counts only the kilometres you gave it" }
        if c.sessions == 0 { return "No \(kind == .shoes ? "runs" : "rides") logged yet" }
        return c.withoutDistance > 0 ? "\(kind.sessionsWord(c.sessions)), \(c.withoutDistance) without a distance"
                                      : kind.sessionsWord(c.sessions)
    }
}

public enum GearSet {
    /* Puts `id` in use from `day`; the one of the same kind that was in use is put aside that day. Returns the whole list. */
    public static func using(_ id: String, from day: String, in items: [GearItem]) -> [GearItem] {
        guard let target = items.first(where: { $0.id == id }), !target.retired, !target.inUse else { return items }
        return items.map { item in
            var i = item
            if i.id == id {
                i.periods.append(GearPeriod(from: day))
            } else if i.kind == target.kind, i.inUse, i.role.clashes(with: target.role) {
                i = closed(i, on: day)
            }
            return i
        }
    }

    /* Puts one aside from `day` (it stays in the list, in use by none). */
    public static func putAside(_ id: String, on day: String, in items: [GearItem]) -> [GearItem] {
        items.map { $0.id == id && $0.inUse ? closed($0, on: day) : $0 }
    }

    /* Retired: closed that day, its final figure kept. */
    public static func retired(_ id: String, on day: String, in items: [GearItem], sessions: [GearSession]) -> [GearItem] {
        items.map { item in
            guard item.id == id, !item.retired else { return item }
            var i = closed(item, on: day)
            i.finalKm = i.count(sessions).km
            i.retired = true
            return i
        }
    }

    /* A stretch that would hold no day at all (it began the day it ended) is dropped. */
    private static func closed(_ item: GearItem, on day: String) -> GearItem {
        var i = item
        guard var last = i.periods.last, last.until == nil else { return i }
        if last.from >= day { i.periods.removeLast() } else { last.until = day; i.periods[i.periods.count - 1] = last }
        return i
    }
}


/*
 * Which pair or bike a session was done with (2.31). The one he picked on the
 * log wins; otherwise the one in use that day; with two in use side by side,
 * the fast pair takes the fast sessions and the easy pair the rest.
 */
public enum GearAssign {
    public static func pick(day: String, sport: String, hard: Bool, items: [GearItem]) -> String? {
        let here = items.filter { $0.kind.sport == sport && $0.periods.contains(where: { $0.contains(day) }) }
            .sorted { $0.name.lowercased() < $1.name.lowercased() }
        guard here.count > 1 else { return here.first?.id }
        let wanted: GearRole = hard ? .fast : .easy
        return (here.first { $0.role == wanted } ?? here.first { $0.role == .any } ?? here.first)?.id
    }

    public static func fill(_ sessions: [GearSession], items: [GearItem]) -> [GearSession] {
        sessions.map { s in
            guard s.gearId == nil else { return s }
            var t = s
            t.gearId = pick(day: s.day, sport: s.sport, hard: s.hard, items: items)
            return t
        }
    }
}

/*
 * A niggle that began soon after a new pair or bike came into use (2.31, his
 * pick 6). A notebook line, not a diagnosis: the days between, nothing more.
 */
public struct GearNiggleLink: Equatable, Sendable {
    public var place: String
    public var itemId: String
    public var itemName: String
    public var days: Int
}

public enum GearNiggle {
    public static let window = 21

    public static func links(_ spots: [(place: String, since: String)], items: [GearItem]) -> [GearNiggleLink] {
        var out: [GearNiggleLink] = []
        for spot in spots {
            for item in items where item.kind.sport != nil {
                guard let began = item.periods.first?.from, began <= spot.since else { continue }
                var d = began, n = 0
                while d < spot.since, n <= window { n += 1; d = PlanView.addDays(d, 1) }
                if n <= window { out.append(GearNiggleLink(place: spot.place, itemId: item.id, itemName: item.name, days: n)) }
            }
        }
        return out
    }

    /* "Started 9 days after you began Blue runners." */
    public static func words(_ l: GearNiggleLink) -> String {
        let when = l.days == 0 ? "the day you began" : l.days == 1 ? "1 day after you began" : "\(l.days) days after you began"
        return "Started \(when) \(l.itemName)."
    }
}
