import SwiftUI
import WorkoutCore

/*
 * 2.55 (his ask, 25 Dec 2026: "We need today's workouts to be more accentuated").
 * How strongly today's session stands out on Today, while it is still to do.
 */
enum TodayLook255: Int {
    case plain, frame, full, fullFirst
    static var now: TodayLook255 {
        #if DEBUG
        if let n = ProcessInfo.processInfo.environment["AMSWS_TODAYLOOK"].flatMap({ Int($0) }) { return TodayLook255(rawValue: n) ?? .plain }
        #endif
        return .plain
    }
}

/* True inside a card filled with a sport's deep colour: words are white there, pills are pale. */
private struct OnSportFill255: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var onSportFill: Bool {
        get { self[OnSportFill255.self] }
        set { self[OnSportFill255.self] = newValue }
    }
}

extension Theme {
    /* A sport's deep colour: white words read on it by day and by night (4.5 to 1 or better). */
    static func sportDeep(_ id: String) -> Color {
        switch id {
        case "swim": return Color(hex: 0x2459C9)
        case "bike", "brick": return Color(hex: 0x856600)
        case "run": return Color(hex: 0x3B7A29)
        case "strength": return Color(hex: 0xB04E00)
        case "rowing": return Color(hex: 0x855738)
        case "mobility": return Color(hex: 0x6D3BE0)
        case "race": return Color(hex: 0xC92A2A)
        default: return Color(hex: 0x475569)
        }
    }
}
