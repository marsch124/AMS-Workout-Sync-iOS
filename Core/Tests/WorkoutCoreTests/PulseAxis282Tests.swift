import XCTest
@testable import WorkoutCore

final class PulseAxis282Tests: XCTestCase {
    func testSpeedAlwaysHasOneDecimal() {
        XCTAssertEqual(SpeedWords.kmh(8 / 3.6), "8.0")
        XCTAssertEqual(SpeedWords.kmh(9.04 / 3.6), "9.0")
        XCTAssertEqual(SpeedWords.kmh(7.76 / 3.6), "7.8")
    }

    func testStopsAreLeftOutAndSlicesFollowTheTime() {
        XCTAssertEqual(PulseTime.clock([100, 101, 105, 705, 706, 700]), [0, 1, 5, 6, 7, 7])
        // Dense at the start, sparse at the end: the halves are halves of the time, not of the list.
        XCTAssertEqual(PulseTime.sliced([(0, 100), (1, 100), (2, 100), (10, 140)], total: 10, to: 2), [100, 140])
        // An empty slice lies between its neighbours.
        XCTAssertEqual(PulseTime.sliced([(0, 100), (1, 100), (10, 140)], total: 10, to: 3), [100, 120, 140])
        // No beat at the start and the end: nothing is made up there.
        XCTAssertEqual(PulseTime.sliced([(4, 120), (5, 120), (5, 120), (5, 120)], total: 12, to: 4), [0, 120, 0, 0])
        // A pool watch writes seldom: 40 seconds apart is no stop.
        XCTAssertEqual(PulseTime.clock((0..<60).map { $0 * 40 }).last, 2360)
        XCTAssertEqual(PulseTime.sliced([], total: 10, to: 3), [])
    }

    func testRoundNumbersOnBothAxes() {
        XCTAssertEqual(PulseAxis.minutes(30.2), [0, 10, 20, 30])
        XCTAssertEqual(PulseAxis.minutes(0.5), [])
        XCTAssertEqual(PulseAxis.minutes(.infinity), [])
        for t in stride(from: 1.0, to: 3000, by: 7.3) { XCTAssertTrue((2...5).contains(PulseAxis.minutes(t).count), "\(t)") }
        XCTAssertEqual([0, 10, 20, 30].map { PulseAxis.word($0, in: [0, 10, 20, 30]) }, ["0", "10", "20", "30 min"])
        XCTAssertEqual([0, 60, 120].map { PulseAxis.word($0, in: [0, 60, 120]) }, ["0", "1 h", "2 h"])
        XCTAssertEqual(PulseAxis.beats(PulseAxis.range([85, 142])), [100, 120, 140])
        for lo in 40...200 { for hi in lo...min(lo + 120, 230) {
            XCTAssertTrue((2...6).contains(PulseAxis.beats(PulseAxis.range([lo, hi])).count), "\(lo) \(hi)")
        } }
    }

    /* A file kept before 2.82 still opens, and says that its time is not known. */
    func testAnOlderKeptFileStillOpens() throws {
        let r = try JSONDecoder().decode(GarminRecording.self, from: Data(#"{"track":[],"pulse":[120,130],"laps":[]}"#.utf8))
        XCTAssertEqual(r.pulse, [120, 130])
        XCTAssertNil(r.pulseSeconds)
    }

    func testTheFilesOwnTimeIsRead() {
        func le32(_ u: UInt32) -> [UInt8] { [UInt8(u & 255), UInt8(u >> 8 & 255), UInt8(u >> 16 & 255), UInt8(u >> 24)] }
        var body: [UInt8] = [0x40, 0, 0, 20, 0, 2, 253, 4, 0x86, 3, 1, 0x02]
        for (t, hr) in [(0, 100), (10, 120), (20, 140)] { body += [0x00] + le32(1_100_000_000 + UInt32(t)) + [UInt8(hr)] }
        let file: [UInt8] = [14, 0x20, 0, 0] + le32(UInt32(body.count)) + [0x2E, 0x46, 0x49, 0x54, 0, 0] + body + [0, 0]
        let r = GarminFit.parse(Data(file))
        XCTAssertEqual(r.pulseSeconds, 20)
        XCTAssertEqual(r.pulse, [100, 120, 140])
    }
}
