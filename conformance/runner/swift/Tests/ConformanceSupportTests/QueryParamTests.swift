import XCTest

@testable import ConformanceSupport

/// requestQueryParam's failing branches, which no committed fixture can reach.
final class QueryParamTests: XCTestCase {
    private let query = "q=hello+world&ids%5B%5D=1&ids%5B%5D=2&blank="

    func testDecodesFormValues() {
        XCTAssertEqual(queryValues(query, name: "q"), ["hello world"])
        XCTAssertEqual(queryValues(query, name: "ids[]"), ["1", "2"])
        XCTAssertEqual(queryValues(query, name: "blank"), [""])
        XCTAssertEqual(queryValues(nil, name: "q"), [])
    }

    func testFirstValue() {
        XCTAssertNil(queryParamFailure(name: "q", actual: ["hello"], expected: .first("hello")))
        XCTAssertNotNil(queryParamFailure(name: "q", actual: ["hello"], expected: .first("bye")))
        XCTAssertNil(queryParamFailure(name: "ids[]", actual: ["1", "2"], expected: .first("1")))
    }

    func testAllValuesInOrder() {
        XCTAssertNil(queryParamFailure(name: "ids[]", actual: ["1", "2"], expected: .all(["1", "2"])))
        XCTAssertNotNil(queryParamFailure(name: "ids[]", actual: ["1", "2"], expected: .all(["2", "1"])))
        XCTAssertNotNil(queryParamFailure(name: "ids[]", actual: ["1", "2"], expected: .all(["1"])))
    }

    func testPresentButEmptyIsPresent() {
        XCTAssertNil(queryParamFailure(name: "blank", actual: [""], expected: .first("")))
    }

    func testMissingFails() {
        XCTAssertNotNil(queryParamFailure(name: "absent", actual: [], expected: .first("")))
        XCTAssertNotNil(queryParamFailure(name: "absent", actual: [], expected: .all([])))
    }
}
