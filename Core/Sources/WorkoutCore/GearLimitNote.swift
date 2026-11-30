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

    public static func line(_ item: GearItem, km: Double) -> String {
        let what: String
        switch item.kind {
        case .shoes: what = "Time to think about a new pair."
        case .bike: what = "Time to look the bike over."
        case .other: what = "Time to look at it again."
        }
        return "Now at \(Int(km.rounded())) km. " + what
    }
}
