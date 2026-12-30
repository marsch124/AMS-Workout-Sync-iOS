import Foundation

/*
 * 2.82 (his finds 30 Dec 2026): the numbers beside a done session's pulse line, and km/h always with one decimal.
 *
 * The line runs over the time the watch was recording. A stop (more than 30 seconds without a record,
 * or three times the watch's usual step when it writes seldom, as in a pool) counts as one second, so the
 * end of the line is about the length of the session and not the time on the clock.
 */
public enum PulseTime {
    public static let pause = 30

    /* Seconds since the first record, stops left out. Stamps that jump back stand still. */
    public static func clock(_ stamps: [Int]) -> [Double] {
        var out: [Double] = [], now = 0.0
        let steps = zip(stamps, stamps.dropFirst()).map { $1 - $0 }.filter { $0 > 0 }.sorted()
        let pause = max(Self.pause, 3 * (steps.isEmpty ? 0 : steps[steps.count / 2]))
        for (i, s) in stamps.enumerated() {
            if i > 0 {
                let step = s - stamps[i - 1]
                now += step > pause ? 1 : Double(max(step, 0))
            }
            out.append(now)
        }
        return out
    }

    /* At most n values, each the average of an equal slice of the time; a slice without a value lies on the line between its neighbours.
     * Before the first and after the last beat there is nothing to draw: 0. */
    public static func sliced(_ samples: [(at: Double, hr: Int)], total: Double, to n: Int) -> [Int] {
        guard total > 0, samples.count >= 2, n > 1 else { return samples.map(\.hr) }
        let count = min(n, samples.count)
        var sum = [Double](repeating: 0, count: count), held = [Int](repeating: 0, count: count)
        for s in samples {
            let i = min(count - 1, max(0, Int(s.at / total * Double(count))))
            sum[i] += Double(s.hr); held[i] += 1
        }
        let full = held.indices.filter { held[$0] > 0 }
        guard let first = full.first, let last = full.last else { return [] }
        func mean(_ i: Int) -> Double { sum[i] / Double(held[i]) }
        var out = [Double](repeating: 0, count: count)
        out[first] = mean(first); out[last] = mean(last)
        for (a, b) in zip(full, full.dropFirst()) {
            for i in a..<b { out[i] = mean(a) + (mean(b) - mean(a)) * Double(i - a) / Double(b - a) }
        }
        return out.map { Int($0.rounded()) }
    }
}

public enum PulseAxis {
    /* Minutes to print under the line: round numbers, five at most. */
    public static func minutes(_ total: Double) -> [Int] {
        guard total.isFinite, total >= 1, total < 100_000 else { return [] }
        let steps = [1, 2, 5, 10, 15, 20, 30, 60, 120, 180, 240, 360, 720, 1440]
        let step = steps.first { total / Double($0) < 5 } ?? Int(total / 4)
        return Array(stride(from: 0, through: Int(total), by: step))
    }

    /* "0", "10", "20 min"; from two hours on "1 h", "2 h", or "1:30 h". Only the last one of a short session carries "min". */
    public static func word(_ minute: Int, in all: [Int]) -> String {
        guard (all.last ?? 0) >= 120 else { return minute == all.last ? "\(minute) min" : "\(minute)" }
        if minute == 0 { return "0" }
        return minute % 60 == 0 ? "\(minute / 60) h" : "\(minute / 60):\(String(format: "%02d", minute % 60)) h"
    }

    /* The lowest and highest beat the drawing reaches: never less than 20 apart, so a calm pulse looks calm. */
    public static func range(_ values: [Int]) -> ClosedRange<Double> {
        guard let lo = values.min(), let hi = values.max() else { return 0...1 }
        let spare = max(0, 20 - Double(hi - lo)) / 2
        return Double(lo) - spare - 2 ... Double(hi) + spare + 2
    }

    /* Round beats inside that range: two to four. */
    public static func beats(_ range: ClosedRange<Double>) -> [Int] {
        for step in [50, 20, 10] {
            let first = Int((range.lowerBound / Double(step)).rounded(.up)) * step
            let all = Array(stride(from: first, through: Int(range.upperBound.rounded(.down)), by: step))
            if all.count >= 2 { return all }
        }
        return []
    }
}

/* Garmin's own speed as km/h, always with one decimal: 8.0, not 8. */
public enum SpeedWords {
    public static func kmh(_ mps: Double) -> String { String(format: "%.1f", mps * 3.6) }
}
