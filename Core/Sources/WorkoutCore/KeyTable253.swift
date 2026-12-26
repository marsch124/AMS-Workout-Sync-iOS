import Foundation

/*
 * 2.53 (his pick, 24 Dec 2026: "A Key button on each page"). The Key is DATA: one table —
 * page → the marks and colours that page really draws → ONE meaning each, in a few plain words.
 *
 * A mark has its meaning in ONE place (`KeyMark.meaning`), so the same mark can never be given two
 * meanings on two pages; KeyTable253Tests checks the rest (every page has rows, no meaning said twice,
 * every meaning short). The app draws each mark with the very view the page uses (KeySheet253.swift
 * switches over every case, so a mark without a drawing does not compile).
 *
 * Only marks that carry no word of their own are listed: a pill that says "Missed" or "Garmin" explains
 * itself. This is not the guide's "Signs in this app" (paused until 31 Dec) and does not replace it.
 */

/* A page that has a Key button. */
public enum KeyPage: String, CaseIterable, Sendable {
    case today, sessionsList, sessionsWeek, sessionsMonth, sessionsYear, session, progress, body

    /* The words of the sheet's heading: "Key · Today". */
    public var title: String {
        switch self {
        case .today: return "Today"
        case .sessionsList: return "Sessions \u{00B7} List"
        case .sessionsWeek: return "Sessions \u{00B7} Week"
        case .sessionsMonth: return "Sessions \u{00B7} Month"
        case .sessionsYear: return "Sessions \u{00B7} Year"
        case .session: return "A session"
        case .progress: return "Progress"
        case .body: return "Body"
        }
    }
}

/* A mark or colour that means something. Its meaning is written once, here. */
public enum KeyMark: String, CaseIterable, Sendable {
    case done, toDo, missed, onBreak, restDay, extra, today, raceDay, sportColours
    case fromApp, pen, zonePill, watchHeart, mainStar, phaseColours
    case extraTime, weather, dayPart, notWell, resting, attention   // 2.56: the way back's pink mark left with the way back; coral = sick
    case bodyYesterday, bodyBand, bodyLoadDot

    /* What stands beside the drawing: the mark's name, a word or two. */
    public var name: String {
        switch self {
        case .done: return "Full colour, green tick"
        case .toDo: return "Pale"
        case .missed: return "Hatched, grey frame"
        case .onBreak: return "Plain grey"
        case .restDay: return "Thin grey line or empty square"
        case .extra: return "Dotted outline, paler tick"
        case .today: return "Green day on pale green"
        case .raceDay: return "Race colour"
        case .sportColours: return "The colours"
        case .fromApp: return "Green pill with an arrow"
        case .pen: return "Round grey pen"
        case .zonePill: return "Coloured pill with \u{203A}"
        case .watchHeart: return "Small heart on a button"
        case .mainStar: return "\u{2605}"
        case .phaseColours: return "Blue to warm red"
        case .extraTime: return "Amber line"
        case .weather: return "Thermometer, wind, drop, sun"
        case .notWell: return "Coral button, thermometer"
        case .dayPart: return "Cup, sun, lamp"
        case .resting: return "Coral card"
        case .attention: return "Orange circle with !"
        case .bodyYesterday: return "Thin dark line"
        case .bodyBand: return "Shaded band"
        case .bodyLoadDot: return "Dot on the load bar"
        }
    }

    /*
     * The same, as `page` draws it: a page that draws a mark its own way says so. Green round a card is Done only;
     * today is the green day on pale green, and in the Year, whose squares carry no day, a dark outline.
     */
    public func name(on page: KeyPage) -> String {
        switch (self, page) {
        case (.done, .sessionsList): return "Green frame, green tick"
        case (.done, .session): return "Green tick"
        case (.done, .sessionsYear): return "Full colour"
        case (.missed, .sessionsList): return "Grey frame"
        case (.onBreak, .sessionsList): return "Pale grey frame"
        case (.restDay, .sessionsYear): return "Empty square"
        case (.restDay, _): return "Thin grey line"
        case (.extra, .sessionsList): return "Paler tick"
        case (.today, .sessionsYear): return "Dark outline"
        default: return name
        }
    }

    /* Its ONE meaning. */
    public var meaning: String {
        switch self {
        case .done: return "Done."
        case .toDo: return "To do, today or later."
        case .missed: return "Missed. It is gone; nothing to make up."
        case .onBreak: return "A break: ill or away. Not counted."
        case .restDay: return "Rest day."
        case .extra: return "Extra workout, outside the plan."
        case .today: return "Today."
        case .raceDay: return "Race day."
        case .sportColours: return "Each sport has its own colour."
        case .fromApp: return "Marked done by itself, from the app it names."
        case .pen: return "Change what it stands beside: the workout, or what you logged."
        case .zonePill: return "The zone. Tap it for what it means for you."
        case .watchHeart: return "Your watch has numbers for this session."
        case .mainStar: return "A main session of the week."
        case .phaseColours: return "The phase: cool at the start, warm near the race."
        case .extraTime: return "Time of this week\u{2019}s extra workouts."
        case .weather: return "Weather for today\u{2019}s workout: air, wind, rain, sunset or sunrise."
        case .notWell: return "Not well: tap it to set your sick days."
        case .dayPart: return "When you will train tomorrow: morning, midday or evening."
        case .resting: return "Sick: training is paused. Nothing counts as missed."
        case .attention: return "Have a look: something wants your attention."
        case .bodyYesterday: return "Yesterday\u{2019}s curve."
        case .bodyBand: return "Your normal range."
        case .bodyLoadDot: return "Your load now; the darker part is steady."
        }
    }
}

public enum KeyTable253 {
    /* What each page really draws, in the order the eye meets it. */
    public static func marks(on page: KeyPage) -> [KeyMark] {
        switch page {
        case .today:
            return [.done, .toDo, .missed, .onBreak, .extra, .restDay, .today, .sportColours,
                    .fromApp, .weather, .dayPart, .extraTime, .phaseColours, .notWell, .resting, .attention]
        case .sessionsList:
            return [.done, .missed, .onBreak, .extra, .sportColours, .fromApp, .pen]
        case .sessionsWeek:
            return [.done, .toDo, .missed, .onBreak, .extra, .today, .sportColours]
        case .sessionsMonth:
            return [.done, .toDo, .missed, .onBreak, .extra, .today, .sportColours]
        case .sessionsYear:
            return [.done, .toDo, .missed, .onBreak, .restDay, .raceDay, .today, .sportColours, .phaseColours]
        case .session:
            // Missed is said in words there, so it needs no line.
            return [.done, .sportColours, .zonePill, .watchHeart, .fromApp, .pen]
        case .progress:
            return [.sportColours, .phaseColours, .mainStar]
        case .body:
            return [.sportColours, .bodyYesterday, .bodyBand, .bodyLoadDot]
        }
    }

    /* The most words a meaning may have: a Key is read at a glance. */
    public static let mostWords = 12
}
