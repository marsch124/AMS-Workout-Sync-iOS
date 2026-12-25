import Foundation

/*
 * 2.57 (his ask, 25 December 2026): the sport is called bike, never ride. The app's own texts are written so.
 * Names already in the plan ("Long ride: steady") are kept as they are stored, because the rules, the other
 * devices and the plan's file know them by those words; only what is shown on screen says bike.
 */
public enum BikeWord {
    private static let pairs: [(NSRegularExpression, String)] = [
        ("\\bride (of|for)\\b", "bike session $1"), ("\\brides\\b", "bike sessions"), ("\\bRides\\b", "Bike sessions"),
        ("\\bride\\b", "bike"), ("\\bRide\\b", "Bike"), ("\\briding\\b", "biking"), ("\\bRiding\\b", "Biking")
    ].map { (try! NSRegularExpression(pattern: $0.0), $0.1) }

    public static func shown(_ text: String) -> String {
        guard text.range(of: "rid", options: .caseInsensitive) != nil else { return text }
        var out = text
        for (find, word) in pairs {
            out = find.stringByReplacingMatches(in: out, range: NSRange(out.startIndex..., in: out), withTemplate: word)
        }
        return out
    }
}

public extension String {
    /* The words as they are shown: bike, never ride. Never for anything saved, sent or compared. */
    var bikeWords: String { BikeWord.shown(self) }
}
