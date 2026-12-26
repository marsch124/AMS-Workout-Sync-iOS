import Foundation

/*
 * 2.64: which events in the Training calendar are the app's own, by their heading: "Rest day", "Run 35",
 * "Bike 2h30min", or a sport alone with the app's notes. Anything else there is his and is never touched.
 */
public enum CalendarTitles264 {
    public static func isOurs(title: String, hasNotes: Bool) -> Bool {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if t == "Rest day" { return true }
        for label in Disciplines.all.map(\.label) {
            if t == label { return hasNotes }
            guard t.hasPrefix(label + " ") else { continue }
            let rest = t.dropFirst(label.count + 1)
            if rest.range(of: #"^([0-9]{1,2}|[0-9]{1,3}h([0-9]{1,2}min)?)$"#, options: .regularExpression) != nil { return true }
        }
        return false
    }
}
