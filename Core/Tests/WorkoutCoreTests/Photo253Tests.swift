import XCTest
@testable import WorkoutCore

/*
 * 2.53: the order of a session's photographs, and the crop frame of "Adjust".
 * All figures invented.
 */
final class Photo253Tests: XCTestCase {

    private typealias R = PhotoRules253

    // MARK: - the order

    func testADraggedPhotoTakesTheTargetsPlaceAndTheRestKeepTheirOrder() {
        let ids = ["a", "b", "c", "d"]
        XCTAssertEqual(R.moved(ids, from: 0, to: 2), ["b", "c", "a", "d"], "forward")
        XCTAssertEqual(R.moved(ids, from: 3, to: 0), ["d", "a", "b", "c"], "backward")
        XCTAssertEqual(R.moved(ids, from: 1, to: 2), ["a", "c", "b", "d"], "one step")
        XCTAssertEqual(R.moved(ids, from: 0, to: 3), ["b", "c", "d", "a"], "to the end")
    }

    func testTheSamePlaceOrAPlaceNotInTheListChangesNothing() {
        let ids = ["a", "b", "c"]
        XCTAssertEqual(R.moved(ids, from: 1, to: 1), ids)
        XCTAssertEqual(R.moved(ids, from: -1, to: 1), ids)
        XCTAssertEqual(R.moved(ids, from: 1, to: 3), ids)
        XCTAssertEqual(R.moved(ids, from: 7, to: 0), ids)
        XCTAssertEqual(R.moved([], from: 0, to: 0), [])
    }

    private struct Shot { let id: String; let number: Int?; let added: Double }

    private func order(_ shots: [Shot]) -> [String] {
        R.inOrder(shots, number: { $0.number }, added: { Date(timeIntervalSince1970: $0.added) }).map(\.id)
    }

    /* A list nobody put in order reads as in 2.52: the order added. */
    func testPhotosWithoutANumberKeepTheOrderAdded() {
        XCTAssertEqual(order([Shot(id: "late", number: nil, added: 30), Shot(id: "early", number: nil, added: 10),
                              Shot(id: "mid", number: nil, added: 20)]), ["early", "mid", "late"])
    }

    /* Numbered ones first, by number; one added afterwards has no number and goes to the end. */
    func testNumberedPhotosComeFirstAndANewOneGoesToTheEnd() {
        XCTAssertEqual(order([Shot(id: "first-added", number: 2, added: 10), Shot(id: "second-added", number: 0, added: 20),
                              Shot(id: "third-added", number: 1, added: 30), Shot(id: "new", number: nil, added: 40)]),
                       ["second-added", "third-added", "first-added", "new"])
        // Even an old one without a number stands after the numbered ones: decided, and always the same way.
        XCTAssertEqual(order([Shot(id: "old", number: nil, added: 1), Shot(id: "placed", number: 0, added: 50)]), ["placed", "old"])
    }

    func testEqualNumbersFallBackOnTheTimeAddedAndEqualTimesKeepTheirOrder() {
        XCTAssertEqual(order([Shot(id: "b", number: 1, added: 20), Shot(id: "a", number: 1, added: 10)]), ["a", "b"])
        XCTAssertEqual(order([Shot(id: "x", number: nil, added: 5), Shot(id: "y", number: nil, added: 5)]), ["x", "y"])
    }

    // MARK: - the crop frame

    private func assertInside(_ c: R.Box, _ note: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThanOrEqual(c.x, 0, note, file: file, line: line)
        XCTAssertGreaterThanOrEqual(c.y, 0, note, file: file, line: line)
        XCTAssertLessThanOrEqual(c.x + c.width, 1 + 1e-9, note, file: file, line: line)
        XCTAssertLessThanOrEqual(c.y + c.height, 1 + 1e-9, note, file: file, line: line)
        XCTAssertGreaterThanOrEqual(c.width, R.smallest - 1e-9, note, file: file, line: line)
        XCTAssertGreaterThanOrEqual(c.height, R.smallest - 1e-9, note, file: file, line: line)
    }

    func testAClampedCropIsInsideThePictureAndAtLeastATenthOfIt() {
        XCTAssertEqual(R.clamped(.whole), .whole)
        let good = R.Box(x: 0.2, y: 0.3, width: 0.4, height: 0.5)
        XCTAssertEqual(R.clamped(good), good)
        for wild in [R.Box(x: -3, y: 2, width: 0, height: 9), R.Box(x: 0.95, y: 0.95, width: 0.5, height: 0.5),
                     R.Box(x: 0.5, y: 0.5, width: -1, height: 0.01), R.Box(x: 5, y: 5, width: 5, height: 5)] {
            assertInside(R.clamped(wild), "\(wild)")
        }
        XCTAssertEqual(R.clamped(R.Box(x: .nan, y: 0, width: 1, height: .infinity)), .whole)
        XCTAssertTrue(R.isWhole(.whole))
        XCTAssertFalse(R.isWhole(good))
    }

    func testACornerDragCanNeitherTurnTheFrameInsideOutNorLeaveThePicture() {
        let start = R.Box(x: 0.2, y: 0.2, width: 0.6, height: 0.6)
        // A plain drag: the top left corner in by a tenth; the bottom right corner has not moved.
        let plain = R.dragCorner(start, .topLeft, dx: 0.1, dy: 0.1)
        XCTAssertEqual(plain.x, 0.3, accuracy: 1e-9)
        XCTAssertEqual(plain.y, 0.3, accuracy: 1e-9)
        XCTAssertEqual(plain.x + plain.width, 0.8, accuracy: 1e-9)
        XCTAssertEqual(plain.y + plain.height, 0.8, accuracy: 1e-9)
        for corner in R.Corner.allCases {
            for (dx, dy) in [(5.0, 5.0), (-5.0, -5.0), (5.0, -5.0), (-5.0, 5.0), (0.05, -0.02), (0.0, 0.0)] {
                let c = R.dragCorner(start, corner, dx: dx, dy: dy)
                assertInside(c, "\(corner) \(dx) \(dy)")
                // The corner opposite stays where it was.
                switch corner {
                case .topLeft:
                    XCTAssertEqual(c.x + c.width, 0.8, accuracy: 1e-9); XCTAssertEqual(c.y + c.height, 0.8, accuracy: 1e-9)
                case .topRight:
                    XCTAssertEqual(c.x, 0.2, accuracy: 1e-9); XCTAssertEqual(c.y + c.height, 0.8, accuracy: 1e-9)
                case .bottomLeft:
                    XCTAssertEqual(c.x + c.width, 0.8, accuracy: 1e-9); XCTAssertEqual(c.y, 0.2, accuracy: 1e-9)
                case .bottomRight:
                    XCTAssertEqual(c.x, 0.2, accuracy: 1e-9); XCTAssertEqual(c.y, 0.2, accuracy: 1e-9)
                }
            }
        }
        // Pushed right through the corner opposite: it stops at the smallest size.
        let squeezed = R.dragCorner(start, .topLeft, dx: 5, dy: 5)
        XCTAssertEqual(squeezed.width, R.smallest, accuracy: 1e-9)
        XCTAssertEqual(squeezed.height, R.smallest, accuracy: 1e-9)
        XCTAssertEqual(R.dragCorner(start, .bottomRight, dx: .nan, dy: 1), start)
    }

    func testAFrameThatIsSlidKeepsItsSizeAndStopsAtTheEdges() {
        let start = R.Box(x: 0.2, y: 0.2, width: 0.5, height: 0.4)
        let a = R.slid(start, dx: 0.1, dy: -0.1)
        XCTAssertEqual(a.x, 0.3, accuracy: 1e-9); XCTAssertEqual(a.y, 0.1, accuracy: 1e-9)
        for (dx, dy) in [(9.0, 9.0), (-9.0, -9.0), (9.0, -9.0)] {
            let c = R.slid(start, dx: dx, dy: dy)
            assertInside(c)
            XCTAssertEqual(c.width, 0.5, accuracy: 1e-9); XCTAssertEqual(c.height, 0.4, accuracy: 1e-9)
        }
        XCTAssertEqual(R.slid(start, dx: 9, dy: 9).x, 0.5, accuracy: 1e-9)
        XCTAssertEqual(R.slid(.whole, dx: 0.3, dy: 0.3), .whole, "the whole picture has nowhere to go")
    }

    // MARK: - pixels and turns

    func testQuarterTurnsCountRoundAndAnOddNumberSwapsWidthAndHeight() {
        XCTAssertEqual([0, 1, 2, 3, 4, 5, -1, -2, -5].map(R.quarterTurns), [0, 1, 2, 3, 0, 1, 3, 2, 3])
        XCTAssertTrue(R.turnedSize(width: 1200, height: 900, quarterTurns: 0) == (1200, 900))
        XCTAssertTrue(R.turnedSize(width: 1200, height: 900, quarterTurns: 1) == (900, 1200))
        XCTAssertTrue(R.turnedSize(width: 1200, height: 900, quarterTurns: 2) == (1200, 900))
        XCTAssertTrue(R.turnedSize(width: 1200, height: 900, quarterTurns: -1) == (900, 1200))
    }

    func testThePixelsOfACropStayInsideTheImageAndAreNeverEmptyForAllFourTurns() {
        let crops = [R.Box.whole, R.Box(x: 0.25, y: 0.5, width: 0.5, height: 0.25), R.Box(x: 0.9, y: 0.9, width: 0.1, height: 0.1),
                     R.Box(x: 0.999, y: 0.999, width: 0.5, height: 0.5), R.Box(x: -1, y: -1, width: 0, height: 0),
                     R.Box(x: 0.333, y: 0.667, width: 0.2, height: 0.3)]
        for (w, h) in [(1200, 900), (900, 1600), (7, 3), (1, 1), (1, 40)] {
            for turns in 0..<4 {
                let size = R.turnedSize(width: w, height: h, quarterTurns: turns)
                for crop in crops {
                    let p = R.pixelRect(crop: crop, width: size.width, height: size.height)
                    let note = "\(w)x\(h) turn \(turns) \(crop)"
                    XCTAssertGreaterThanOrEqual(p.x, 0, note); XCTAssertGreaterThanOrEqual(p.y, 0, note)
                    XCTAssertGreaterThanOrEqual(p.width, 1, note); XCTAssertGreaterThanOrEqual(p.height, 1, note)
                    XCTAssertLessThanOrEqual(p.x + p.width, size.width, note)
                    XCTAssertLessThanOrEqual(p.y + p.height, size.height, note)
                }
            }
        }
        XCTAssertEqual(R.pixelRect(crop: .whole, width: 1200, height: 900), R.Pixels(x: 0, y: 0, width: 1200, height: 900))
        XCTAssertEqual(R.pixelRect(crop: R.Box(x: 0.25, y: 0.5, width: 0.5, height: 0.25), width: 1200, height: 900),
                       R.Pixels(x: 300, y: 450, width: 600, height: 225))
        XCTAssertEqual(R.pixelRect(crop: .whole, width: 0, height: 900), R.Pixels(x: 0, y: 0, width: 0, height: 0), "no picture, no pixels")
    }

    func testAPictureIsFittedWholeAndCentred() {
        let wide = R.fitted(width: 1200, height: 900, inWidth: 300, inHeight: 600)
        XCTAssertEqual(wide, R.Box(x: 0, y: 187.5, width: 300, height: 225))
        let tall = R.fitted(width: 900, height: 1200, inWidth: 600, inHeight: 300)
        XCTAssertEqual(tall, R.Box(x: 187.5, y: 0, width: 225, height: 300))
        XCTAssertEqual(R.fitted(width: 0, height: 900, inWidth: 300, inHeight: 300), R.Box(x: 0, y: 0, width: 0, height: 0))
        XCTAssertEqual(R.fitted(width: 10, height: 10, inWidth: -4, inHeight: 300).width, 0)
    }
}
