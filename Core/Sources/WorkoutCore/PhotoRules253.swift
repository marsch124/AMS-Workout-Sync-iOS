import Foundation

/*
 * 2.53: the rules behind "change the order" and "adjust" of a session's
 * photographs. They live here, away from the screens, because they are
 * arithmetic: which picture comes first, where a dragged one lands, and which
 * pixels a crop frame means. A fault in any of them is silent on a screen
 * (a picture in the wrong place, a crop one pixel outside the image and so
 * no picture at all), so each is tested in Photo253Tests.
 *
 * Nothing here knows about a file, an image or a screen.
 */
public enum PhotoRules253 {

    // MARK: - the order

    /*
     * A photo dragged from one place onto another: it takes the target's
     * place and the rest keep their order. The same place, or a place that
     * is not in the list, changes nothing.
     */
    public static func moved(_ ids: [String], from: Int, to: Int) -> [String] {
        guard from != to, ids.indices.contains(from), ids.indices.contains(to) else { return ids }
        var out = ids
        let item = out.remove(at: from)
        out.insert(item, at: to)
        return out
    }

    /*
     * The order the pictures are shown in.
     *
     * A photo he has put in order carries a number; one he has not (every
     * photo from before 2.53, and every one added since he last saved an
     * order) carries none. Numbered ones come first, by their number; the
     * ones without a number follow, oldest first. So a list nobody has put in
     * order reads exactly as it did in 2.52 (the order added), and a new
     * photo always goes to the end. Equal numbers fall back on the time
     * added, and equal times keep the order they came in.
     */
    public static func inOrder<T>(_ items: [T], number: (T) -> Int?, added: (T) -> Date) -> [T] {
        items.enumerated().sorted { a, b in
            switch (number(a.element), number(b.element)) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                let ta = added(a.element), tb = added(b.element)
                return ta != tb ? ta < tb : a.offset < b.offset
            }
        }.map(\.element)
    }

    // MARK: - crop and turn

    /* A box of plain numbers: a crop frame as shares (0…1) of the turned picture, or a place on a screen. */
    public struct Box: Equatable, Sendable {
        public var x: Double, y: Double, width: Double, height: Double
        public init(x: Double, y: Double, width: Double, height: Double) {
            self.x = x; self.y = y; self.width = width; self.height = height
        }
        /* The whole picture. */
        public static let whole = Box(x: 0, y: 0, width: 1, height: 1)
    }

    public enum Corner: String, CaseIterable, Sendable { case topLeft, topRight, bottomLeft, bottomRight }

    /* Whole pixels inside an image. */
    public struct Pixels: Equatable, Sendable {
        public var x: Int, y: Int, width: Int, height: Int
        public init(x: Int, y: Int, width: Int, height: Int) { self.x = x; self.y = y; self.width = width; self.height = height }
    }

    /* A crop is never narrower or lower than a tenth of the picture. */
    public static let smallest = 0.1

    private static func held(_ v: Double, _ low: Double, _ high: Double) -> Double { min(max(v, low), max(low, high)) }

    /* Inside the picture, and at least a tenth of it each way. Numbers that are not numbers give the whole picture. */
    public static func clamped(_ c: Box) -> Box {
        guard c.x.isFinite, c.y.isFinite, c.width.isFinite, c.height.isFinite else { return .whole }
        let w = held(c.width, smallest, 1), h = held(c.height, smallest, 1)
        return Box(x: held(c.x, 0, 1 - w), y: held(c.y, 0, 1 - h), width: w, height: h)
    }

    /*
     * One corner dragged by a share of the picture. The corner opposite stays
     * where it is, so the frame can neither turn inside out nor leave the
     * picture, and it stops at the smallest size.
     */
    public static func dragCorner(_ crop: Box, _ corner: Corner, dx: Double, dy: Double) -> Box {
        let c = clamped(crop)
        guard dx.isFinite, dy.isFinite else { return c }
        var left = c.x, right = c.x + c.width, top = c.y, bottom = c.y + c.height
        switch corner {
        case .topLeft, .bottomLeft: left = held(left + dx, 0, right - smallest)
        case .topRight, .bottomRight: right = held(right + dx, left + smallest, 1)
        }
        switch corner {
        case .topLeft, .topRight: top = held(top + dy, 0, bottom - smallest)
        case .bottomLeft, .bottomRight: bottom = held(bottom + dy, top + smallest, 1)
        }
        return clamped(Box(x: left, y: top, width: right - left, height: bottom - top))
    }

    /* The whole frame slid by a share of the picture: it keeps its size and stops at the edges. */
    public static func slid(_ crop: Box, dx: Double, dy: Double) -> Box {
        let c = clamped(crop)
        guard dx.isFinite, dy.isFinite else { return c }
        return Box(x: held(c.x + dx, 0, 1 - c.width), y: held(c.y + dy, 0, 1 - c.height), width: c.width, height: c.height)
    }

    /* Nothing cut away (to a thousandth). */
    public static func isWhole(_ crop: Box) -> Bool {
        let c = clamped(crop)
        return c.x < 0.001 && c.y < 0.001 && c.width > 0.999 && c.height > 0.999
    }

    /* Quarter turns to the right, as 0, 1, 2 or 3 — whatever was counted, left turns included. */
    public static func quarterTurns(_ n: Int) -> Int { ((n % 4) + 4) % 4 }

    /* How wide and high a picture is once turned: an odd number of quarter turns swaps the two. */
    public static func turnedSize(width: Int, height: Int, quarterTurns n: Int) -> (width: Int, height: Int) {
        quarterTurns(n) % 2 == 1 ? (height, width) : (width, height)
    }

    /*
     * The pixels a crop frame means in a picture of this size (the size after
     * turning). Always inside the picture and, for a picture of at least one
     * pixel each way, at least one pixel wide and high.
     */
    public static func pixelRect(crop: Box, width: Int, height: Int) -> Pixels {
        guard width > 0, height > 0 else { return Pixels(x: 0, y: 0, width: 0, height: 0) }
        let c = clamped(crop)
        let x0 = min(max(Int((c.x * Double(width)).rounded()), 0), width - 1)
        let y0 = min(max(Int((c.y * Double(height)).rounded()), 0), height - 1)
        let x1 = min(max(Int(((c.x + c.width) * Double(width)).rounded()), x0 + 1), width)
        let y1 = min(max(Int(((c.y + c.height) * Double(height)).rounded()), y0 + 1), height)
        return Pixels(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /* Where a picture sits when it is fitted whole, centred, into a space. Nothing to fit gives an empty box. */
    public static func fitted(width: Double, height: Double, inWidth: Double, inHeight: Double) -> Box {
        guard width > 0, height > 0, inWidth > 0, inHeight > 0,
              width.isFinite, height.isFinite, inWidth.isFinite, inHeight.isFinite else {
            return Box(x: 0, y: 0, width: 0, height: 0)
        }
        let scale = min(inWidth / width, inHeight / height)
        let w = width * scale, h = height * scale
        return Box(x: (inWidth - w) / 2, y: (inHeight - h) / 2, width: w, height: h)
    }
}
