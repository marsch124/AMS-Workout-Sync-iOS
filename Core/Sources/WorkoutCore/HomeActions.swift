import Foundation

/*
 * 2.24: the Home Screen actions — press and hold the app's icon. Built from the same TodayNote the app writes for
 * Deck Mate and PARAGON, so they say exactly what that note says and use its links (and the "done" guard). The app
 * turns these into UIApplicationShortcutItems whenever it writes the note.
 */
public struct HomeAction: Equatable {
    /* The shortcut's type: "today", "done", "sessions", "body". */
    public var kind: String
    public var title: String
    public var subtitle: String?
    /* An image in the app's asset catalog (template): qa-<sport>, qa-today, qa-check, qa-plan, qa-body. */
    public var icon: String
    public var url: String
}

public enum HomeActions {
    /* The sports that have a mark of their own in the menu; any other sport takes the Today mark. */
    public static let sportIcons: Set<String> = ["swim", "bike", "run", "strength", "mobility"]

    /* The session the menu talks about: the first still to do, else the first that is not rest, else rest. */
    public static func pick(_ sessions: [TodayNote.Session]) -> TodayNote.Session? {
        sessions.first { $0.state == "todo" } ?? sessions.first { $0.state != "rest" } ?? sessions.first
    }

    public static func items(note: TodayNote) -> [HomeAction] {
        var out: [HomeAction] = []
        let s = pick(note.sessions)
        if let s, s.state != "rest" {
            let word = s.sportWord.lowercased()
            let sub: String
            switch s.state {
            case "done": sub = "Done"
            case "missed": sub = "Missed"
            default: sub = [s.length, s.title.bikeWords].filter { !$0.isEmpty }.joined(separator: " · ")
            }
            out.append(HomeAction(kind: "today", title: "Today's \(word)", subtitle: sub.isEmpty ? nil : sub,
                                  icon: sportIcons.contains(s.sport) ? "qa-\(s.sport)" : "qa-today", url: s.open))
            if s.canDone, let done = s.done {
                out.append(HomeAction(kind: "done", title: "Mark \(word) done",
                                      subtitle: s.length.isEmpty ? "As planned" : "\(s.length), as planned",
                                      icon: "qa-check", url: done))
            }
        } else {
            out.append(HomeAction(kind: "today", title: "Today", subtitle: s == nil ? "Nothing planned" : "Rest day",
                                  icon: "qa-today", url: s?.open ?? "amsworkoutsync://today"))
        }
        out.append(HomeAction(kind: "sessions", title: "Sessions", subtitle: note.tomorrow.map { "Tomorrow: \($0)" },
                              icon: "qa-plan", url: "amsworkoutsync://sessions"))
        out.append(HomeAction(kind: "body", title: "Body", subtitle: "Body Battery and sleep from Garmin",
                              icon: "qa-body", url: "amsworkoutsync://body"))
        return out
    }
}
