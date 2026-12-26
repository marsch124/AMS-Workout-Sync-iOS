import XCTest
@testable import WorkoutCore

/* 2.59: Tri Glossary's terms all came across, and the search finds them. */
final class Glossary259Tests: XCTestCase {
    func testEveryTermOfTheWebAppIsHere() {
        XCTAssertEqual(Glossary.terms.count, 450)
        XCTAssertEqual(Glossary.categories.count, 13)
        XCTAssertEqual(Set(Glossary.terms.map(\.term)).count, 450, "a term is there twice")
        XCTAssertEqual(Glossary.categories.map(Glossary.count(in:)).reduce(0, +), 450, "a term has a category that is not listed")
        let counts = ["General": 10, "Racing": 57, "Swim": 48, "Bike": 57, "Run": 41, "Training": 26, "Physiology": 16,
                      "Gear": 39, "Nutrition": 8, "Strength": 41, "Workout": 29, "Ultra": 40, "Longevity": 38]
        for (c, n) in counts { XCTAssertEqual(Glossary.count(in: c), n, c) }
        // The web app's second list is here too, and its example lines.
        XCTAssertNotNil(Glossary.terms.first { $0.term == "Taper Madness" })
        XCTAssertNotNil(Glossary.terms.first { $0.term == "Aero Helmet" })
        XCTAssertEqual(Glossary.terms.filter { $0.example != nil }.count, 9)
        XCTAssertEqual(Glossary.terms.first { $0.term == "Kona" }?.example, "Used like: \"He finally qualified for Kona.\"")
        XCTAssertEqual(Glossary.terms.first { $0.term == "DNF" }?.copyText, "DNF (Did Not Finish)\nYou started the race but did not complete it.")
        XCTAssertTrue(Glossary.terms.allSatisfy { !$0.term.isEmpty && !$0.def.isEmpty && $0.full != "" })
        XCTAssertEqual(Glossary.terms.first { $0.term == "DNF" }?.full, "Did Not Finish")
    }

    func testSearch() {
        // The name first, then terms that only mention it.
        let brick = Glossary.find("brick")
        XCTAssertEqual(brick.first?.term, "Brick")
        XCTAssertGreaterThan(brick.count, 1)
        // What an abbreviation stands for is searched too; capitals do not matter.
        XCTAssertTrue(Glossary.find("did not FINISH").contains { $0.term == "DNF" })
        // Every word must fit.
        XCTAssertTrue(Glossary.find("brick zzzz").isEmpty)
        // A category alone, and a search inside it.
        XCTAssertEqual(Glossary.find("", category: "Swim").count, 48)
        // An example line is searched; line breaks and many repeated words do no harm.
        XCTAssertTrue(Glossary.find("ironman austria").contains { $0.term == "IM" })
        XCTAssertEqual(Glossary.find("did\nnot\u{A0}finish").first?.term, "DNF")
        XCTAssertFalse(Glossary.find(String(repeating: "a ", count: 100_000)).isEmpty)
        // A typed hyphen finds the long dash of the text; the same search always gives the same answer.
        XCTAssertTrue(Glossary.find("run-bike-run").contains { $0.term == "Duathlon" })
        let many = "a b c d e f g h i j k l zzzz"
        XCTAssertEqual(Glossary.find(many), Glossary.find(many))
        XCTAssertTrue(Glossary.find("kona", category: "Swim").isEmpty)
        XCTAssertFalse(Glossary.find("kona", category: "Racing").isEmpty)
        // Nothing typed, spaces only, a very long search: no crash, sensible answers.
        XCTAssertEqual(Glossary.find("   ").count, 450)
        XCTAssertTrue(Glossary.find(String(repeating: "x", count: 5000)).isEmpty)
        XCTAssertEqual(Glossary.find("", in: []).count, 0)
        // A to Z.
        let names = Glossary.terms.map { Glossary.plain($0.term) }
        XCTAssertEqual(names, names.sorted())
    }

    func testCountWords() {
        XCTAssertEqual(Glossary.countWords(shown: 450, of: 450), "450 terms")
        XCTAssertEqual(Glossary.countWords(shown: 12, of: 450), "12 of 450 terms")
        XCTAssertEqual(Glossary.countWords(shown: 0, of: 450), "No term fits")
    }
}
