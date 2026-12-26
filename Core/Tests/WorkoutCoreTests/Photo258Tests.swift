import XCTest
@testable import WorkoutCore

/* 2.58: photos on all devices, photos of the workout, the sports of the week, the months. All figures invented. */
final class Photo258Tests: XCTestCase {
    private func photo(_ file: String, key: String = "w1", added: Int64 = 1, pictureAt: Int64 = 0, original: String? = nil) -> PhotoRecord258 {
        PhotoRecord258(place: .init(key: key, sport: "run", day: "2026-09-16", title: "Easy run", sheet: "", kind: "photo", named: true, at: 0),
                       picture: .init(file: file, original: original, type: "image/jpeg", width: 4, height: 3, bytes: 10, at: pictureAt),
                       order: .init(number: nil, at: 0), added: added)
    }
    private func doc(_ p: [String: PhotoRecord258]) -> PhotoDoc258 { var d = PhotoDoc258(); d.photos = p; return d }

    func testTwoDevicesEndWithTheSamePhotosWhicheverMeetsFirst() {
        let phone = doc(["a": photo("fa"), "b": photo("fb", key: "w2")]), pad = doc(["c": photo("fc")])
        let one = PhotoDoc258.join(local: phone, cloud: [pad], cloudFileThere: true)
        let two = PhotoDoc258.join(local: pad, cloud: [phone], cloudFileThere: true)
        XCTAssertEqual(one.doc, two.doc)
        XCTAssertEqual(Set(one.doc.live.keys), ["a", "b", "c"])
        XCTAssertTrue(one.changesCloud)
        XCTAssertFalse(PhotoDoc258.join(local: phone, cloud: [one.doc], cloudFileThere: true).changesCloud, "a second meeting writes nothing")
    }

    func testAnEmptyICloudNeverTakesAPhotoAway() {
        let j = PhotoDoc258.join(local: doc(["a": photo("fa")]), cloud: [], cloudFileThere: false)
        XCTAssertEqual(Set(j.doc.live.keys), ["a"]); XCTAssertTrue(j.changesCloud); XCTAssertEqual(j.doc.spare, [])
        let empty = PhotoDoc258.join(local: doc(["a": photo("fa")]), cloud: [PhotoDoc258()], cloudFileThere: true)
        XCTAssertEqual(Set(empty.doc.live.keys), ["a"])
    }

    func testARemovedPhotoStaysRemovedAndOnlyItsOwnPictureIsSpare() {
        var phone = doc(["a": photo("same"), "b": photo("same", key: "w2"), "c": photo("fc")])
        let pad = phone
        phone.remove(["a", "c"])
        let j = PhotoDoc258.join(local: pad, cloud: [phone], cloudFileThere: true).doc
        XCTAssertEqual(Set(j.live.keys), ["b"])
        XCTAssertEqual(j.spare, ["fc"], "the picture the other workout still shows must stay")
    }

    func testACropAndANewOrderOnTwoDevicesBothStand() {
        var pad = photo("f0"), phone = photo("f0")
        pad.picture = .init(file: "crop", original: "f0", type: "image/jpeg", width: 2, height: 2, bytes: 5, at: 50)
        phone.order = .init(number: 3, at: 60)
        let m = PhotoRecord258.merge(pad, phone)
        XCTAssertEqual(m, PhotoRecord258.merge(phone, pad))
        XCTAssertEqual(m.picture.file, "crop"); XCTAssertEqual(m.order.number, 3)
        XCTAssertEqual(doc(["a": m]).needed, ["crop", "f0"]); XCTAssertEqual(doc(["a": m]).spare, [])
    }

    func testTheSamePictureOnTheSameWorkoutIsThereOnce() {
        let j = PhotoDoc258.join(local: doc(["x": photo("same", added: 5)]), cloud: [doc(["y": photo("same", added: 2)])], cloudFileThere: true).doc
        XCTAssertEqual(Set(j.live.keys), ["y"]); XCTAssertEqual(j.spare, [])
    }

    func testTheListSurvivesTheFile() throws {
        let d = doc(["a": photo("fa", original: "fo")])
        XCTAssertEqual(try PhotoDoc258.decoded(d.encoded()), d)
        XCTAssertGreaterThan(PhotoDoc258.stamp(after: 9_999_999_999_999), 9_999_999_999_999, "a clock set back never makes an older stamp")
    }

    func testPhotosFromAQuarterOfAnHourAroundTheWorkout() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let w = PhotoWindow258.around(start: start, seconds: 3600)
        XCTAssertTrue(w.contains(start.addingTimeInterval(-899))); XCTAssertTrue(w.contains(start.addingTimeInterval(4499)))
        XCTAssertFalse(w.contains(start.addingTimeInterval(4501)))
        XCTAssertEqual(PhotoWindow258.around(start: start, seconds: .nan).upperBound, start.addingTimeInterval(900))
        XCTAssertTrue(PhotoWindow258.isThere(start.addingTimeInterval(0.6), among: [start]))
        XCTAssertFalse(PhotoWindow258.isThere(start.addingTimeInterval(0.6), among: [start.addingTimeInterval(0.4)]), "two shots of a burst")
        XCTAssertFalse(PhotoWindow258.isThere(start.addingTimeInterval(2), among: [start]))
    }

    /* 2.63: a sport has its colour once it was done this week. */
    func testASportHasItsColourOnceItWasDone() {
        XCTAssertEqual(WeekSports258.performed([]), [])
        XCTAssertEqual(WeekSports258.performed(["mobility", "run", "run"]), ["mobility", "run"])
        XCTAssertEqual(WeekSports258.performed(["brick"]), ["bike", "run"])
        XCTAssertEqual(WeekSports258.performed(["race", "yoga"]), ["swim", "bike", "run", "mobility"])
    }

    func testPhotosByMonthNewestFirstInHisOrderWithinADay() {
        let m = PhotoMonths258.grouped([("a", "2026-08-02"), ("b", "2026-09-16"), ("c", "2026-09-20"), ("d", "2026-09-16")]) { $0.1 }
        XCTAssertEqual(m.map(\.month), ["2026-09", "2026-08"]); XCTAssertEqual(m[0].items.map(\.0), ["c", "b", "d"])
    }
}
