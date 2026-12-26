import Foundation

/*
 * The note on Today when shoes or a bike in use passed the limit he set (2.30,
 * his pick of idea 1). "Remind me later" keeps the kilometres the button named
 * (shelf key `gearlimit/<id>`); the note comes back there.
 */
public enum GearLimitNote {
    public static let later: Double = 100

    public static func key(_ id: String) -> String { "gearlimit/" + id }

    /* The items to remind about, with their kilometres, in the order given. */
    public static func due(_ items: [GearItem], _ sessions: [GearSession], remindAt: (String) -> Double?) -> [(GearItem, Double)] {
        items.compactMap { item in
            guard item.inUse, let limit = item.limitKm else { return nil }
            let km = item.count(sessions).km
            guard km > limit else { return nil }
            if let r = remindAt(item.id), km < r { return nil }
            return (item, km)
        }
    }

    /* "Remind me at 800 km": the next hundred above where it stands now. */
    public static func remindAt(_ km: Double) -> Double { ((km + later) / 100).rounded(.down) * 100 }

    /* The task PARAGON gets (2.32): "Buy new running shoes (Blue runners passed 700 km)". */
    public static func paragonTask(_ item: GearItem, limit: String) -> String {
        let what: String
        switch item.kind {
        case .shoes: what = "Buy new running shoes"
        case .bike: what = "Look the bike over"
        case .other: what = "Look at \(item.name) again"
        }
        return "\(what) (\(item.name) passed \(limit) km)"
    }

    public static func line(_ item: GearItem, km: Double) -> String {
        let what: String
        switch item.kind {
        case .shoes: what = "Time to think about a new pair."
        case .bike: what = "Time to look the bike over."
        case .other: what = "Time to look at it again."
        }
        return "Now at \(SafeNumbers264.whole(km)) km. " + what
    }
}

/*
 * A new pair of shoes (2.32, his pick 3): its first three runs should be short
 * and easy. A pair counts as new when it came with under 50 km and has fewer
 * than three runs; the note names which run today would be.
 */
public enum GearBreakIn {
    public static let runs = 3
    public static let newBelowKm: Double = 50

    public static func key(_ id: String, day: String) -> String { "gearbreakin/\(id)/\(day)" }

    /* Which break-in run today's would be (1…3), or nil when the pair is not new. */
    public static func nextRun(_ item: GearItem, _ sessions: [GearSession]) -> Int? {
        guard item.kind == .shoes, item.inUse, item.startKm < newBelowKm else { return nil }
        let done = item.count(sessions).sessions
        return done < runs ? done + 1 : nil
    }

    public static func line(_ n: Int) -> String {
        "Keep today's run short and easy while they settle in: this is run \(n) of \(runs)."
    }
}
