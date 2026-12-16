import Foundation

/* 2.51: Today's one Tomorrow line: "Strength 30m · Run 45m", or the rest day's name. */
public enum TomorrowWords251 {
    public static func summary(_ sessions: [(sport: String, seconds: Double?)], restTitle: String) -> String {
        if sessions.isEmpty { return restTitle.isEmpty ? "Rest day" : restTitle }
        return sessions.map { s in
            if let t = s.seconds, t > 0 { return "\(s.sport) \(WeekPace.duration(t))" }
            return s.sport
        }.joined(separator: " \u{00B7} ")
    }
}
