import XCTest

@testable import BasecampGenerator

/// The spec's descriptions reach the generated types as doc comments.
final class SpecDocCommentTests: XCTestCase {
    func testADescriptionBecomesADocCommentOnEveryLine() {
        let lines = specDocLines(["description": "one\n\nthree"], indent: "    ")
        XCTAssertEqual(lines, ["    /// one", "    ///", "    /// three"])
    }

    func testADeprecatedSchemaKeepsOnlyItsNotice() {
        XCTAssertEqual(specDocLines(["description": "Use the other one", "deprecated": true], indent: ""), [])
        XCTAssertEqual(specDocLines([:], indent: ""), [])
    }

    func testASummaryIsTheFirstLineOrTheSentenceThatWrapsPastIt() {
        XCTAssertEqual(summaryLine("Get a door by id\nA hidden one is a 404."), "Get a door by id")
        XCTAssertEqual(summaryLine("Get it (returns 204). Once.\nmore"), "Get it (returns 204). Once.")
        XCTAssertEqual(summaryLine("Bookmark a readable, by\nits sgid. Idempotent."), "Bookmark a readable, by its sgid.")
        XCTAssertEqual(summaryLine("The same report as\nGetUpcomingSchedule\n\nMore."), "The same report as GetUpcomingSchedule")
    }
}
