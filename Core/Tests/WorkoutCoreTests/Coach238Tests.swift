import XCTest
@testable import WorkoutCore

final class Coach238Tests: XCTestCase {
    func testTurnsStartWithHimDropLocalAndKeepOrder() {
        let chat: [CoachMessage] = [
            .init(role: .coach, text: "stray"),
            .init(role: .you, text: "q1"), .init(role: .coach, text: "a1"),
            .init(role: .you, text: "sick?", local: true), .init(role: .coach, text: "doctor", local: true),
            .init(role: .you, text: "q2"),
        ]
        XCTAssertEqual(ClaudeCoach.turns(chat).map(\.text), ["q1", "a1", "q2"])
    }

    func testBodyCachesBackgroundAndReadsAnswer() throws {
        let body = ClaudeCoach.body(chat: [.init(role: .you, text: "hi")], background: "BG")
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        let system = try XCTUnwrap(root["system"] as? [[String: Any]])
        XCTAssertEqual(system.last?["text"] as? String, "BG")
        XCTAssertNotNil(system.last?["cache_control"])
        XCTAssertEqual(root["model"] as? String, "claude-opus-5-5")
        let reply = #"{"stop_reason":"end_turn","content":[{"type":"text","text":" Well done. "}]}"#
        XCTAssertEqual(ClaudeCoach.read(Data(reply.utf8)), "Well done.")
        XCTAssertNil(ClaudeCoach.read(Data(#"{"stop_reason":"refusal","content":[]}"#.utf8)))
    }

    func testMorningLineAndCap() {
        let m = CoachMorning(day: "2026-12-08", feel: "Tired", note: "legs heavy", sleepHours: 6.4, hrv: 48, bodyBattery: 61)
        XCTAssertEqual(m.line, "2026-12-08: felt Tired (legs heavy); sleep 6.4 h, HRV 48, Body Battery 61")
        XCTAssertEqual(ClaudeMeter.defaultCap, 12.0)
    }
}
