import Foundation

/*
 * 2.33 (his ask, 1 Dec 2026): "a view of all performed workouts, in an Excel-like
 * manner — a table with all comments, times, perceived effort, pulse and everything".
 * One row per done session and per extra, newest first. Empty values are "" here;
 * the page shows them as "–".
 * 2.34 (his ask, "add the normal Excel functionality"): sort by any column, search,
 * a sport filter, a totals row, and a real .xlsx file of what is shown.
 */
public enum DoneTable {
    public struct Row: Identifiable, Equatable {
        public let id: String
        public let dayKey: String
        public let sportId: String
        public let sport: String
        public let title: String
        public let planned: String
        public let time: String
        public let distance: String
        public let pulse: String
        public let effort: String
        public let from: String
        public let notes: String
        /* The session's key, or nil for an extra (then `extraId` is set). */
        public let sessionKey: String?
        public let extraId: String?
        /* 2.34: the same figures as numbers, for sorting, totals and the Excel file; nil when empty. */
        public var plannedMin: Double? = nil
        public var minutes: Double? = nil
        public var km: Double? = nil
        public var pulseValue: Double? = nil
        public var effortValue: Double? = nil
    }

    public enum Column: String, CaseIterable {
        case date = "Date", sport = "Sport", session = "Session", planned = "Planned", time = "Time"
        case distance = "Distance", pulse = "Pulse", effort = "Effort", from = "From", notes = "Notes"
        public var isNumber: Bool { [.planned, .time, .distance, .pulse, .effort].contains(self) }
    }

    /* The sport filter, like Excel's filter arrow on the Sport column. */
    public enum Sport: String, CaseIterable {
        case all = "All sports", swim = "Swim", bike = "Bike", run = "Run", strength = "Strength"
        case mobility = "Mobility", other = "Other", extras = "Extras"
        func holds(_ r: Row) -> Bool {
            let main = ["swim", "bike", "run", "strength", "mobility"]
            switch self {
            case .all: return true
            case .extras: return r.extraId != nil
            case .other: return r.extraId == nil && !main.contains(r.sportId)
            default: return r.extraId == nil && r.sportId == rawValue.lowercased()
            }
        }
    }

    /* "Workout Companion" / "Magic Morning" / "Garmin" for a log's `tickedFrom`; "" when logged by hand. */
    public static func fromWord(_ tickedFrom: String?) -> String {
        NeighbourRules.tickedLine(from: tickedFrom).map { String($0.dropFirst(NeighbourRules.markedFrom.count)) } ?? ""
    }

    static func number(_ typed: String) -> Double? {
        let n = Double(typed.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
        return n.flatMap { $0 > 0 ? $0 : nil }
    }

    /* An extra's distance as typed: a bare number reads as km, nothing or 0 stays empty. */
    static func km(_ typed: String) -> String {
        let t = typed.trimmingCharacters(in: .whitespaces)
        if Double(t.replacingOccurrences(of: ",", with: ".")) != nil { return number(t) != nil ? t + " km" : "" }
        return t
    }

    private static let dayWords: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "EEEE d MMMM yyyy"
        return f
    }()

    public static func rows(_ view: PlanView) -> [Row] {
        let mapping = view.mapping
        func text(_ v: Double, _ format: String) -> String { v > 0 ? String(format: format, v) : "" }
        func value(_ v: Double) -> Double? { v > 0 ? v : nil }
        var out: [Row] = view.plan.filter { $0.logged && !$0.missed }.map { w in
            let a = Stats.actualsOf(w, mapping)
            let notes = (w.pending.flatMap { $0.missed ? nil : $0.notes } ?? w.results["notes"]?.text ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let plannedSeconds = Plan.plannedSeconds(w, mapping) ?? 0
            return Row(id: "s:" + w.key, dayKey: w.dayKey, sportId: w.discipline.id, sport: w.discipline.label,
                       title: w.title, planned: plannedSeconds > 0 ? formatDuration(plannedSeconds) : "",
                       time: a.minutes > 0 ? formatDuration(a.minutes * 60) : "",
                       distance: text(a.km, "%.1f km"), pulse: text(a.hr, "%.0f"), effort: text(a.rpe, "%.0f"),
                       from: fromWord(NeighbourRules.tickedFrom(w)), notes: notes, sessionKey: w.key, extraId: nil,
                       plannedMin: value(plannedSeconds / 60), minutes: value(a.minutes), km: value(a.km),
                       pulseValue: value(a.hr), effortValue: value(a.rpe))
        }
        out += view.extras.map { x in
            Row(id: "x:" + x.id, dayKey: x.dayKey, sportId: x.activity, sport: "Extra · " + x.label,
                title: x.what.isEmpty ? x.label : x.what, planned: "",
                time: (x.minutes ?? 0) > 0 ? formatDuration(x.seconds) : "",
                distance: km(x.distance), pulse: x.avgHr, effort: x.effort, from: "",
                notes: x.notes.trimmingCharacters(in: .whitespacesAndNewlines), sessionKey: nil, extraId: x.id,
                plannedMin: nil, minutes: (x.minutes ?? 0) > 0 ? x.minutes : nil, km: number(x.distance),
                pulseValue: number(x.avgHr), effortValue: number(x.effort))
        }
        // Newest day first; within a day the plan's sessions before extras, as the list shows them.
        return out.enumerated().sorted { a, b in
            a.element.dayKey != b.element.dayKey ? a.element.dayKey > b.element.dayKey : a.offset < b.offset
        }.map(\.element)
    }

    // MARK: 2.34 — the spreadsheet tools

    /* Search and sport filter: a row stays when it holds every word of the search in some column. */
    public static func filter(_ rows: [Row], search: String, sport: Sport) -> [Row] {
        let words = search.lowercased().split(separator: " ").map(String.init)
        return rows.filter { r in
            guard sport.holds(r) else { return false }
            let day = parseDayKey(r.dayKey).map { dayWords.string(from: $0) } ?? ""
            let hay = [r.dayKey, day, r.sport, r.title, r.planned, r.time, r.distance,
                       r.pulse, r.effort, r.from, r.notes].joined(separator: " ").lowercased()
            return words.allSatisfy { hay.contains($0) }
        }
    }

    static func number(_ r: Row, _ c: Column) -> Double? {
        switch c {
        case .planned: return r.plannedMin
        case .time: return r.minutes
        case .distance: return r.km
        case .pulse: return r.pulseValue
        case .effort: return r.effortValue
        default: return nil
        }
    }

    static func words(_ r: Row, _ c: Column) -> String {
        switch c {
        case .date: return r.dayKey
        case .sport: return r.sport
        case .session: return r.title
        case .from: return r.from
        case .notes: return r.notes
        default: return ""
        }
    }

    /* Sort by one column; `ascending` false = highest / newest / Z first. Empty cells always last; ties keep their order. */
    public static func sort(_ rows: [Row], by c: Column, ascending: Bool) -> [Row] {
        rows.enumerated().sorted { a, b in
            if c.isNumber {
                switch (number(a.element, c), number(b.element, c)) {
                case let (x?, y?) where x != y: return ascending ? x < y : x > y
                case (nil, _?): return false
                case (_?, nil): return true
                default: return a.offset < b.offset
                }
            }
            let x = words(a.element, c), y = words(b.element, c)
            if x.isEmpty != y.isEmpty { return !x.isEmpty }
            let order = x.localizedCaseInsensitiveCompare(y)
            if order == .orderedSame { return a.offset < b.offset }
            return ascending ? order == .orderedAscending : order == .orderedDescending
        }.map(\.element)
    }

    /* "highest first" / "A to Z" / "newest first" — the words for a sort, for the line over the table. */
    public static func sortWords(_ c: Column, ascending: Bool) -> String {
        if c == .date { return ascending ? "oldest first" : "newest first" }
        if c.isNumber { return ascending ? "lowest first" : "highest first" }
        return ascending ? "A to Z" : "Z to A"
    }

    public struct Totals: Equatable {
        public let rows: Int
        public let plannedMin: Double, minutes: Double, km: Double
        public let pulse: Double?, effort: Double?
    }

    /* Sums of time and distance; pulse and effort are averages of the rows that have one. */
    public static func totals(_ rows: [Row]) -> Totals {
        func avg(_ values: [Double]) -> Double? { values.isEmpty ? nil : values.reduce(0, +) / Double(values.count) }
        return Totals(rows: rows.count,
                      plannedMin: rows.compactMap(\.plannedMin).reduce(0, +),
                      minutes: rows.compactMap(\.minutes).reduce(0, +),
                      km: rows.compactMap(\.km).reduce(0, +),
                      pulse: avg(rows.compactMap(\.pulseValue)), effort: avg(rows.compactMap(\.effortValue)))
    }

    /*
     * A real Excel workbook of the rows given, in that order: one sheet "Done sessions", bold
     * headings frozen at the top with Excel's own filter arrows, figures as numbers (minutes, km),
     * and a bold totals row of formulas, so it follows any change made in Excel.
     */
    public static func xlsx(_ rows: [Row]) -> Data {
        let heads = ["Date", "Sport", "Session", "Planned (min)", "Time (min)", "Distance (km)", "Pulse", "Effort", "From", "Notes"]
        func esc(_ s: String) -> String {
            let clean = String(String.UnicodeScalarView(s.unicodeScalars.filter { $0.value >= 0x20 || $0 == "\n" || $0 == "\t" }))
            return clean.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
        }
        func text(_ ref: String, _ s: String, bold: Bool = false) -> String {
            s.isEmpty ? "" : "<c r=\"\(ref)\" t=\"inlineStr\"\(bold ? " s=\"1\"" : "")><is><t xml:space=\"preserve\">\(esc(s))</t></is></c>"
        }
        func num(_ ref: String, _ v: Double?) -> String {
            guard let v else { return "" }
            return "<c r=\"\(ref)\"><v>\((v * 100).rounded() / 100)</v></c>"
        }
        // The value is stored beside the formula, so a preview that does not count (Quick Look, Files) still shows it.
        func formula(_ ref: String, _ f: String, _ v: Double?) -> String {
            "<c r=\"\(ref)\" s=\"1\"" + (v == nil ? " t=\"str\"" : "") + "><f>\(esc(f))</f><v>\(v.map { "\(($0 * 100).rounded() / 100)" } ?? "")</v></c>"
        }
        var sheet = "<row r=\"1\">" + heads.enumerated().map { text(makeRef($0.offset + 1, 1), $0.element, bold: true) }.joined() + "</row>"
        for (i, r) in rows.enumerated() {
            let n = i + 2
            sheet += "<row r=\"\(n)\">" + [
                text("A\(n)", r.dayKey), text("B\(n)", r.sport), text("C\(n)", r.title),
                num("D\(n)", r.plannedMin), num("E\(n)", r.minutes), num("F\(n)", r.km),
                num("G\(n)", r.pulseValue), num("H\(n)", r.effortValue), text("I\(n)", r.from), text("J\(n)", r.notes),
            ].joined() + "</row>"
        }
        if !rows.isEmpty {
            let last = rows.count + 1, t = rows.count + 2, sum = totals(rows)
            sheet += "<row r=\"\(t)\">" + text("A\(t)", "Total", bold: true) + text("B\(t)", "\(rows.count) rows", bold: true)
                + formula("D\(t)", "SUM(D2:D\(last))", sum.plannedMin) + formula("E\(t)", "SUM(E2:E\(last))", sum.minutes) + formula("F\(t)", "SUM(F2:F\(last))", sum.km)
                + formula("G\(t)", "IFERROR(ROUND(AVERAGE(G2:G\(last)),0),\"\")", sum.pulse.map { $0.rounded() })
                + formula("H\(t)", "IFERROR(ROUND(AVERAGE(H2:H\(last)),1),\"\")", sum.effort.map { ($0 * 10).rounded() / 10 }) + "</row>"
        }
        let widths = [12, 16, 40, 13, 11, 13, 8, 8, 18, 60]
        let cols = "<cols>" + widths.enumerated().map { "<col min=\"\($0.offset + 1)\" max=\"\($0.offset + 1)\" width=\"\($0.element)\" customWidth=\"1\"/>" }.joined() + "</cols>"
        let ns = "xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\""
        let head = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
        let rel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
        let files: [(String, String)] = [
            ("[Content_Types].xml", head + "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/><Override PartName=\"/xl/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml\"/></Types>"),
            ("_rels/.rels", head + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"\(rel)/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>"),
            ("xl/workbook.xml", head + "<workbook \(ns) xmlns:r=\"\(rel)\"><sheets><sheet name=\"Done sessions\" sheetId=\"1\" r:id=\"rId1\"/></sheets><definedNames><definedName name=\"_xlnm._FilterDatabase\" localSheetId=\"0\" hidden=\"1\">'Done sessions'!$A$1:$J$\(rows.count + 1)</definedName></definedNames></workbook>"),
            ("xl/_rels/workbook.xml.rels", head + "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"\(rel)/worksheet\" Target=\"worksheets/sheet1.xml\"/><Relationship Id=\"rId2\" Type=\"\(rel)/styles\" Target=\"styles.xml\"/></Relationships>"),
            ("xl/styles.xml", head + "<styleSheet \(ns)><fonts count=\"2\"><font><sz val=\"12\"/><name val=\"Calibri\"/></font><font><b/><sz val=\"12\"/><name val=\"Calibri\"/></font></fonts><fills count=\"2\"><fill><patternFill patternType=\"none\"/></fill><fill><patternFill patternType=\"gray125\"/></fill></fills><borders count=\"1\"><border/></borders><cellStyleXfs count=\"1\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\"/></cellStyleXfs><cellXfs count=\"2\"><xf numFmtId=\"0\" fontId=\"0\" fillId=\"0\" borderId=\"0\" xfId=\"0\"/><xf numFmtId=\"0\" fontId=\"1\" fillId=\"0\" borderId=\"0\" xfId=\"0\" applyFont=\"1\"/></cellXfs></styleSheet>"),
            ("xl/worksheets/sheet1.xml", head + "<worksheet \(ns)><sheetViews><sheetView workbookViewId=\"0\"><pane ySplit=\"1\" topLeftCell=\"A2\" activePane=\"bottomLeft\" state=\"frozen\"/></sheetView></sheetViews>\(cols)<sheetData>\(sheet)</sheetData><autoFilter ref=\"A1:J\(rows.count + 1)\"/></worksheet>"),
        ]
        return ZipBuilder.build(files.map { ($0.0, Data($0.1.utf8)) })
    }
}
