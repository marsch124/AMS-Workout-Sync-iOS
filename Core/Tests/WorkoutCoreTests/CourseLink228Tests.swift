import XCTest
@testable import WorkoutCore

/* 2.28: Settings opens the course at its one address, and the row says it leaves the app. */
final class CourseLink228Tests: XCTestCase {
    func testCourseLinkIsTheCoursePage() {
        XCTAssertEqual(CourseLink.url.host, "claude.ai")
        XCTAssertTrue(CourseLink.url.path.hasPrefix("/artifact/"))
        XCTAssertTrue(CourseLink.sub.contains("browser"))
    }
}
