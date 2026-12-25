import Foundation

/*
 * Reading an .xlsx: shared strings, styles (so a date is told from the number
 * 45000), and a sheet's cells.
 *
 * A port of js/xlsx.js in the web app, deliberately close to it line for line.
 * Where the two could differ — how a number becomes text, which styles count
 * as dates — they must not, because the plan built from these cells is
 * compared against the web app's by tools/parity.sh, and any drift here shows
 * up there as a session read differently.
 */

let builtinDateFormats: Set<Int> = [14, 15, 16, 17, 18, 19, 20, 21, 22, 45, 46, 47]
let days1904Offset = 1462.0

// MARK: - references

public func colToIndex(_ letters: String) -> Int {
    var n = 0
    for scalar in letters.uppercased().unicodeScalars {
        n = n * 26 + Int(scalar.value) - 64
    }
    return n
}

public func indexToCol(_ index: Int) -> String {
    var s = ""
    var n = index
    while n > 0 {
        let rem = (n - 1) % 26
        s = String(UnicodeScalar(UInt8(65 + rem))) + s
        n = (n - 1) / 26
    }
    return s
}

func parseRef(_ ref: String) -> (col: Int, row: Int)? {
    var letters = ""
    var digits = ""
    for ch in ref.trimmingCharacters(in: .whitespaces) {
        if ch.isLetter, digits.isEmpty, ch.isASCII { letters.append(ch) }
        else if ch.isNumber, ch.isASCII, !letters.isEmpty { digits.append(ch) }
        else { return nil }
    }
    guard !letters.isEmpty, let row = Int(digits) else { return nil }
    return (colToIndex(letters), row)
}

// MARK: - regex helpers

final class Pattern {
    let regex: NSRegularExpression
    init(_ pattern: String, _ options: NSRegularExpression.Options = []) {
        regex = try! NSRegularExpression(pattern: pattern, options: options)
    }

    func matches(_ text: String) -> [[String?]] {
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { m in
            (0..<m.numberOfRanges).map { i in
                let r = m.range(at: i)
                return r.location == NSNotFound ? nil : ns.substring(with: r)
            }
        }
    }

    func first(_ text: String) -> [String?]? {
        let ns = text as NSString
        guard let m = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? nil : ns.substring(with: r)
        }
    }

    func test(_ text: String) -> Bool {
        regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
    }

    func replace(_ text: String, with template: String) -> String {
        regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length),
                                       withTemplate: template)
    }
}

// MARK: - xml helpers

private let hexEntity = Pattern("&#x([0-9a-fA-F]+);")
private let decEntity = Pattern("&#(\\d+);")

func unescapeXml(_ text: String) -> String {
    guard text.contains("&") else { return text }
    var s = text
        .replacingOccurrences(of: "&lt;", with: "<")
        .replacingOccurrences(of: "&gt;", with: ">")
        .replacingOccurrences(of: "&quot;", with: "\"")
        .replacingOccurrences(of: "&apos;", with: "'")
    for (pattern, radix) in [(hexEntity, 16), (decEntity, 10)] {
        let ns = s as NSString
        var out = ""
        var last = 0
        for m in pattern.regex.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let digits = ns.substring(with: m.range(at: 1))
            if let code = UInt32(digits, radix: radix), let scalar = UnicodeScalar(code) {
                out.unicodeScalars.append(scalar)
            }
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        s = out
    }
    return s.replacingOccurrences(of: "&amp;", with: "&")
}

func attr(_ attrs: String, _ name: String) -> String? {
    let escaped = NSRegularExpression.escapedPattern(for: name)
    return Pattern("\\s" + escaped + "=\"([^\"]*)\"").first(" " + attrs)?[1]
}

private let textRun = Pattern("<t(?:\\s[^>]*)?>([\\s\\S]*?)</t>|<t\\s*/>")

/* Concatenate every <t> in a fragment — rich text is split across runs. */
func joinText(_ fragment: String) -> String {
    textRun.matches(fragment).map { unescapeXml($0[1] ?? "") }.joined()
}

/*
 * How a number becomes text, the way JavaScript's String(number) does it —
 * "40", not "40.0". Swift's own description already gives the shortest
 * round-tripping digits, which is what JavaScript prints too; only the
 * trailing ".0" and the exponent style differ.
 */
public func jsNumberString(_ n: Double) -> String {
    if n.isNaN { return "NaN" }
    if n == 0 { return "0" }
    if n.isInfinite { return n < 0 ? "-Infinity" : "Infinity" }
    if n < 0 { return "-" + jsNumberString(-n) }

    // Swift's description is the shortest digit string that round-trips, the
    // same digits ECMAScript's Number::toString chooses; only the layout
    // differs. Take the digits and the exponent out of it, then lay them out
    // the way the spec does.
    let d = n.description.lowercased()
    var mantissa = d
    var exp = 0
    if let e = d.firstIndex(of: "e") {
        mantissa = String(d[d.startIndex..<e])
        exp = Int(d[d.index(after: e)...]) ?? 0
    }
    var intPart = mantissa
    var fracPart = ""
    if let dot = mantissa.firstIndex(of: ".") {
        intPart = String(mantissa[mantissa.startIndex..<dot])
        fracPart = String(mantissa[mantissa.index(after: dot)...])
    }
    var digits = intPart + fracPart
    var point = intPart.count + exp             // decimal point position within digits
    while digits.hasPrefix("0") && digits.count > 1 { digits.removeFirst(); point -= 1 }
    while digits.hasSuffix("0") && digits.count > 1 { digits.removeLast() }

    let k = digits.count
    let e10 = point                             // value = 0.digits × 10^e10  →  spec's n
    if k <= e10 && e10 <= 21 {
        return digits + String(repeating: "0", count: e10 - k)
    }
    if 0 < e10 && e10 <= 21 {
        let i = digits.index(digits.startIndex, offsetBy: e10)
        return String(digits[..<i]) + "." + String(digits[i...])
    }
    if -6 < e10 && e10 <= 0 {
        return "0." + String(repeating: "0", count: -e10) + digits
    }
    let shown = e10 - 1
    let sign = shown < 0 ? "-" : "+"
    let head = String(digits.prefix(1))
    let tail = String(digits.dropFirst())
    return head + (tail.isEmpty ? "" : "." + tail) + "e" + sign + String(abs(shown))
}

// MARK: - dates

private let quoted = Pattern("\"[^\"]*\"")
private let bracketed = Pattern("\\[[^\\]]*\\]")
private let backslashed = Pattern("\\\\.")
private let dateTokens = Pattern("[ymdhs]", [.caseInsensitive])

func isDateFormatCode(_ code: String?) -> Bool {
    guard let code, !code.isEmpty else { return false }
    let stripped = backslashed.replace(bracketed.replace(quoted.replace(code, with: ""), with: ""), with: "")
    return dateTokens.test(stripped)
}

public let utc: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}()

func serialToDate(_ serial: Double, _ date1904: Bool) -> Date {
    let n = date1904 ? serial + days1904Offset : serial
    let ms = ((n - 25569) * 86_400_000).rounded()
    return Date(timeIntervalSince1970: ms / 1000)
}

/* A date-only key (YYYY-MM-DD) read in UTC, so a workbook opened in one
   timezone never slides a workout onto the day before. */
public func dayKey(_ date: Date?) -> String? {
    guard let date else { return nil }
    if let quick = QuickDay.key(date) { return quick }
    let c = utc.dateComponents([.year, .month, .day], from: date)
    guard let y = c.year, let m = c.month, let d = c.day else { return nil }
    return String(format: "%04d-%02d-%02d", y, m, d)
}

/*
 * 2.55 (his "the scrolling is a bit lagging", 25 Dec 2026): the same answers without a pattern search and
 * the calendar. A season holds hundreds of sessions and a page asks for the week of each, so the slow way
 * cost tens of milliseconds a time. Only a plain "2026-12-25" from 1600 to 9999 is taken here; anything else
 * goes the old way below, so what is accepted and refused has not changed (tested against it).
 */
enum QuickDay {
    /* Days since 1 Jan 1970; nil when the key is not plain, `.some(nil)` when it is plain but no real day. */
    static func days(_ key: String) -> Int?? {
        var n = (0, 0, 0), i = 0
        for b in key.utf8 {
            if i == 4 || i == 7 { guard b == 45 else { return nil } }
            else {
                guard b >= 48, b <= 57, i < 10 else { return nil }
                let v = Int(b) - 48
                if i < 4 { n.0 = n.0 * 10 + v } else if i < 7 { n.1 = n.1 * 10 + v } else { n.2 = n.2 * 10 + v }
            }
            i += 1
        }
        guard i == 10, n.0 >= 1600 else { return nil }
        guard (1...12).contains(n.1), n.2 >= 1, n.2 <= length(n.0, n.1) else { return .some(nil) }
        return .some(number(n.0, n.1, n.2))
    }

    static func length(_ y: Int, _ m: Int) -> Int {
        switch m {
        case 2: return (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    static func number(_ year: Int, _ m: Int, _ d: Int) -> Int {
        let y = m <= 2 ? year - 1 : year
        let era = y / 400, yoe = y - era * 400
        let doy = (153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1
        return era * 146_097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719_468
    }

    static func key(_ date: Date) -> String? {
        let s = (date.timeIntervalSince1970 / 86400).rounded(.down)
        guard s >= -135_000, s <= 2_932_000 else { return nil }   // about 1600 to 9997
        return key(Int(s))
    }

    static func key(_ days: Int) -> String? {
        guard days >= -135_000, days <= 2_932_000 else { return nil }
        let z = days + 719_468
        let era = z / 146_097, doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100), mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1, m = mp < 10 ? mp + 3 : mp - 9
        let y = yoe + era * 400 + (m <= 2 ? 1 : 0)
        func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
        return "\(y)-\(two(m))-\(two(d))"
    }
}

public func parseDayKey(_ key: String?) -> Date? {
    if let key, let quick = QuickDay.days(key) { return quick.map { Date(timeIntervalSince1970: Double($0) * 86400) } }
    return parseDayKeySlowly(key)
}

func parseDayKeySlowly(_ key: String?) -> Date? {
    guard let key, let m = Pattern("^(\\d{4})-(\\d{2})-(\\d{2})$").first(key.trimmingCharacters(in: .whitespaces)),
          let y = Int(m[1]!), let mo = Int(m[2]!), let d = Int(m[3]!) else { return nil }
    // A month of 13 or a 31st of February used to roll quietly into the next
    // month — a garbled date in his Extras sheet would have placed the row on a
    // day nobody wrote down. It is refused instead (2026-09-30).
    guard (1...12).contains(mo), (1...31).contains(d),
          let date = utc.date(from: DateComponents(year: y, month: mo, day: d)),
          utc.component(.year, from: date) == y,
          utc.component(.month, from: date) == mo,
          utc.component(.day, from: date) == d else { return nil }
    return date
}

// MARK: - cells and sheets

public struct Cell {
    public let row: Int
    public let col: Int
    public let styleIndex: Int
    public let hasFormula: Bool
    public let formula: String
    public let type: String
    public var text: String
    public var number: Double?
    public var date: Date?
}

public final class Sheet {
    public let name: String
    public let rows: [Int: [Int: Cell]]
    public let maxRow: Int
    public let maxCol: Int

    init(name: String, rows: [Int: [Int: Cell]], maxRow: Int, maxCol: Int) {
        self.name = name
        self.rows = rows
        self.maxRow = maxRow
        self.maxCol = maxCol
    }

    public func cell(_ row: Int, _ col: Int) -> Cell? { rows[row]?[col] }

    public func textAt(_ row: Int, _ col: Int) -> String {
        (cell(row, col)?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public struct SheetMeta {
    public let name: String
    public let path: String
    public let hidden: Bool
}

// MARK: - workbook

public final class Workbook {
    public enum WorkbookError: Error, LocalizedError {
        case notAWorkbook, noSheets, noSheet(String), noRels
        public var errorDescription: String? {
            switch self {
            case .notAWorkbook: return "This file is not a workbook — xl/workbook.xml is missing."
            case .noRels: return "This workbook has no relationships part, so a sheet cannot be added."
            case .noSheets: return "This workbook has no readable sheets."
            case .noSheet(let name): return "No sheet named \"\(name)\" in this workbook."
            }
        }
    }

    public let archive: Archive
    public internal(set) var sheets: [SheetMeta] = []
    public private(set) var sharedStrings: [String] = []
    public private(set) var dateStyles: Set<Int> = []
    public private(set) var date1904 = false
    var cache: [String: Sheet] = [:]
    public internal(set) var dirtySheets = Set<String>()
    public internal(set) var formulaDropped = false

    public init(data: Data) throws {
        archive = try Archive(data: data)
        try loadWorkbook()
        try loadSharedStrings()
        try loadStyles()
    }

    private func loadWorkbook() throws {
        guard let xml = try archive.text("xl/workbook.xml") else { throw WorkbookError.notAWorkbook }
        date1904 = Pattern("date1904=\"(1|true)\"").test(xml)

        let relsXml = try archive.text("xl/_rels/workbook.xml.rels") ?? ""
        var rels: [String: String] = [:]
        for m in Pattern("<Relationship\\s([^>]*)/?>").matches(relsXml) {
            let attrs = m[1] ?? ""
            guard let id = attr(attrs, "Id"), var target = attr(attrs, "Target") else { continue }
            if target.hasPrefix("/xl/") { target.removeFirst(4) }
            if target.hasPrefix("./") { target.removeFirst(2) }
            rels[id] = target.hasPrefix("xl/") ? target : "xl/" + target
        }

        for m in Pattern("<sheet\\s([^>]*)/?>").matches(xml) {
            let attrs = m[1] ?? ""
            let name = unescapeXml(attr(attrs, "name") ?? "")
            let rid = attr(attrs, "r:id") ?? attr(attrs, "relationshipId")
            let state = attr(attrs, "state")
            if !name.isEmpty, let rid, let path = rels[rid] {
                sheets.append(SheetMeta(name: name, path: path, hidden: state == "hidden" || state == "veryHidden"))
            }
        }
        if sheets.isEmpty { throw WorkbookError.noSheets }
    }

    private func loadSharedStrings() throws {
        guard let xml = try archive.text("xl/sharedStrings.xml") else { return }
        for m in Pattern("<si>([\\s\\S]*?)</si>|<si\\s*/>").matches(xml) {
            sharedStrings.append(m[1].map(joinText) ?? "")
        }
    }

    private func loadStyles() throws {
        guard let xml = try archive.text("xl/styles.xml") else { return }

        var custom: [Int: String] = [:]
        for m in Pattern("<numFmt\\s([^>]*)/?>").matches(xml) {
            let attrs = m[1] ?? ""
            if let id = Int(attr(attrs, "numFmtId") ?? "") {
                custom[id] = unescapeXml(attr(attrs, "formatCode") ?? "")
            }
        }

        // Only <cellXfs> maps a cell's s="" index; <cellStyleXfs> is a
        // different table and must not be counted.
        guard let start = xml.range(of: "<cellXfs") else { return }
        let end = xml.range(of: "</cellXfs>", range: start.upperBound..<xml.endIndex)
        let block = String(xml[start.lowerBound..<(end?.lowerBound ?? xml.endIndex)])

        var index = 0
        for m in Pattern("<xf\\s([^>]*?)/?>").matches(block) {
            let numFmtId = Int(attr(m[1] ?? "", "numFmtId") ?? "0") ?? 0
            if builtinDateFormats.contains(numFmtId) || isDateFormatCode(custom[numFmtId]) {
                dateStyles.insert(index)
            }
            index += 1
        }
    }

    public var sheetNames: [String] { sheets.map(\.name) }

    public func findSheet(_ name: String) -> SheetMeta? { sheets.first { $0.name == name } }

    public func readSheet(_ name: String) throws -> Sheet {
        if let cached = cache[name] { return cached }
        guard let meta = findSheet(name) else { throw WorkbookError.noSheet(name) }
        guard let xml = try archive.text(meta.path) else { throw WorkbookError.noSheet(name) }
        let sheet = parseSheet(name, xml)
        cache[name] = sheet
        return sheet
    }

    private static let cellOpen = Pattern("<c\\s([^>]*?)(/?)>")
    private static let formulaText = Pattern("<f(?:\\s[^>]*)?>([\\s\\S]*?)</f>")
    private static let valueText = Pattern("<v(?:\\s[^>]*)?>([\\s\\S]*?)</v>")

    func parseSheet(_ name: String, _ xml: String) -> Sheet {
        let ns = xml as NSString
        let bodyStart = ns.range(of: "<sheetData")
        guard bodyStart.location != NSNotFound else { return Sheet(name: name, rows: [:], maxRow: 0, maxCol: 0) }
        let bodyEndRange = ns.range(of: "</sheetData>")
        let bodyEnd = bodyEndRange.location == NSNotFound ? ns.length : bodyEndRange.location
        let body = ns.substring(with: NSRange(location: bodyStart.location, length: bodyEnd - bodyStart.location)) as NSString
        let bodyString = body as String

        var rows: [Int: [Int: Cell]] = [:]
        var maxRow = 0
        var maxCol = 0
        var searchFrom = 0

        while searchFrom < body.length,
              let m = Self.cellOpen.regex.firstMatch(in: bodyString,
                                                     range: NSRange(location: searchFrom, length: body.length - searchFrom)) {
            let attrs = body.substring(with: m.range(at: 1))
            let selfClosing = body.substring(with: m.range(at: 2)) == "/"
            var content = ""
            searchFrom = m.range.location + m.range.length
            if !selfClosing {
                let close = body.range(of: "</c>", range: NSRange(location: searchFrom, length: body.length - searchFrom))
                if close.location == NSNotFound { break }
                content = body.substring(with: NSRange(location: searchFrom, length: close.location - searchFrom))
                searchFrom = close.location + 4
            }

            guard let ref = attr(attrs, "r"), let pos = parseRef(ref) else { continue }
            let styleIndex = Int(attr(attrs, "s") ?? "-1") ?? -1
            let type = attr(attrs, "t") ?? "n"
            let hasFormula = content.contains("<f")
            let formula = hasFormula ? unescapeXml(Self.formulaText.first(content)?[1] ?? "") : ""
            let rawValue = unescapeXml(Self.valueText.first(content)?[1] ?? "")

            var cell = Cell(row: pos.row, col: pos.col, styleIndex: styleIndex, hasFormula: hasFormula,
                            formula: formula, type: type, text: "", number: nil, date: nil)

            switch type {
            case "s":
                if let idx = Int(rawValue), idx >= 0, idx < sharedStrings.count { cell.text = sharedStrings[idx] }
            case "inlineStr":
                cell.text = joinText(content)
            case "str", "e":
                cell.text = rawValue
            case "b":
                cell.text = rawValue == "1" ? "TRUE" : "FALSE"
            default:
                if !rawValue.isEmpty {
                    if let num = Double(rawValue.trimmingCharacters(in: .whitespaces)) {
                        cell.number = num
                        if dateStyles.contains(styleIndex) {
                            let date = serialToDate(num, date1904)
                            cell.date = date
                            cell.text = dayKey(date) ?? jsNumberString(num)
                        } else {
                            cell.text = jsNumberString(num)
                        }
                    } else {
                        cell.text = rawValue
                    }
                }
            }

            rows[cell.row, default: [:]][cell.col] = cell
            maxRow = max(maxRow, cell.row)
            maxCol = max(maxCol, cell.col)
        }

        return Sheet(name: name, rows: rows, maxRow: maxRow, maxCol: maxCol)
    }
}
