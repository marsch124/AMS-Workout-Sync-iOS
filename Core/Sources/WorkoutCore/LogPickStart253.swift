import Foundation

/*
 * 2.53, fix round — a pick row that is empty stays empty until he sets it.
 *
 * Before: a tap on an empty row (pulse, distance, time) wrote a start figure
 * (130, 5 km …) into the box, and Save kept it — a number he never chose.
 * Now the wheels only STAND at the start figure. The box is written when he
 * turns a wheel or taps "Use 130"; closing the row any other way leaves it
 * empty, and the line above Save says so.
 *
 * Also here: an effort that is stored but is not 1 to 10 (typed in the Excel
 * days, or by another app) is shown as it is, so he can see it and clear it.
 *
 * Pure: the start figures, their words, the line above Save, the effort words.
 */
public extension LogPick {

    /* Where a row's wheels stand while its box is empty — as the box would hold it ("45", "5", "1000", "130"). Nil: no wheels. */
    static func start(_ id: String, sport: String, unit: String, plannedMinutes: Int?) -> String? {
        switch id {
        case "actualDuration": return String(plannedMinutes ?? 30)
        case "actualDistance": return unit == "m" ? "1000" : (sport == "bike" ? "20" : "5")
        case "avgHr": return String(pulseStart)
        default: return nil
        }
    }

    /* A box's value in the words its row shows: "45 min", "5 km", "130". Nil when the box is empty or cannot be read. */
    static func rowWords(_ id: String, _ text: String, unit: String) -> String? {
        switch id {
        case "actualDuration": return minutes(text).map(timeWords)
        case "actualDistance": return distanceWords(text, unit: unit)
        case "avgHr": return number(text).map { "\(Int($0.rounded()))" }
        default: return nil
        }
    }

    /* The words under the wheels of an open row whose box is still empty. `start` = the start figure in words. */
    static func unsetWords(start: String) -> String {
        "Not set yet. Turn the wheel, or tap Use \(start). Until then Save leaves this empty."
    }

    /*
     * The line above Save: exactly what Save will write. A row that stands open with its box still empty
     * (`unsetOpen`) is named as staying empty — the figure on its wheels is not written.
     * Nil when nothing changed and no such row is open.
     */
    static func savesLine(changes: [String: String], fields: [FormField], distanceUnit: String, unsetOpen: FormField?) -> String? {
        let line = summary(changes: changes, fields: fields, distanceUnit: distanceUnit)
        guard let unsetOpen, changes[unsetOpen.id] == nil else { return line }
        let stays = "\(unsetOpen.label.lowercased()) stays empty"
        return (line ?? "Saves: nothing yet") + " \u{00B7} " + stays
    }

    /*
     * The effort as its row shows it: "Firm · 6 of 10" — and a stored effort that is not 1 to 10 as it stands
     * ("12 · not 1 to 10"), so it can be seen and cleared. Nil only when the box is empty.
     */
    static func effortShown(_ text: String) -> String? {
        if let words = effortWords(text) { return words }
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? nil : "\(raw) \u{00B7} not 1 to 10"
    }
}
