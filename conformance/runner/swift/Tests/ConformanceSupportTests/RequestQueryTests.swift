import Foundation
import XCTest

@testable import ConformanceSupport

/// requestQueryAbsent and foreignRequestCount (SPEC §19,
/// conformance/schema.json). Every committed fixture that uses them is one a
/// compliant SDK passes, so the failing branches are pinned here or nowhere.
final class RequestQueryTests: XCTestCase {
    private let queries = ["", "page=2", "status=active&page="]

    func testAnAbsentParameterPasses() {
        XCTAssertNil(checkRequestQueryAbsent(queries, name: "page", index: 0))
        XCTAssertNil(checkRequestQueryAbsent(["pages=1&xpage=2"], name: "page", index: 0))
    }

    func testAPresentParameterFails() {
        XCTAssertNotNil(checkRequestQueryAbsent(queries, name: "page", index: 1))
    }

    func testAnEmptyValueIsPresent() {
        XCTAssertNotNil(checkRequestQueryAbsent(queries, name: "page", index: -1))
        XCTAssertNotNil(checkRequestQueryAbsent(["page"], name: "page", index: 0))
    }

    func testAPercentEncodedNameIsDecoded() {
        XCTAssertNotNil(checkRequestQueryAbsent(["pa%67e=1"], name: "page", index: 0))
    }

    func testAnIndexPastTheRecordedRequestsFails() {
        XCTAssertNotNil(checkRequestQueryAbsent(queries, name: "page", index: 3))
        XCTAssertNotNil(checkRequestQueryAbsent(queries, name: "page", index: -4))
        XCTAssertNotNil(checkRequestQueryAbsent([], name: "page", index: 0))
    }

    func testExactForeignCount() {
        XCTAssertNil(checkForeignRequestCount(0, expected: .integer(0), max: 0))
        XCTAssertNotNil(checkForeignRequestCount(1, expected: .integer(0), max: 0))
        // expected wins over max when both are set
        XCTAssertNotNil(checkForeignRequestCount(1, expected: .integer(0), max: 5))
    }

    func testMaxForeignCount() {
        XCTAssertNil(checkForeignRequestCount(0, expected: .absent, max: 1))
        XCTAssertNil(checkForeignRequestCount(1, expected: .absent, max: 1))
        XCTAssertNotNil(checkForeignRequestCount(2, expected: .absent, max: 1))
    }

    func testForeignRequestHeaderAbsentReadsEveryForeignRequestCaseInsensitively() {
        XCTAssertNil(checkForeignRequestHeaderAbsent([], name: "Authorization"))
        let foreign = [["Accept": "*/*"], ["x-api-key": ""]]
        XCTAssertNil(checkForeignRequestHeaderAbsent(foreign, name: "Authorization"))
        let message = checkForeignRequestHeaderAbsent(foreign, name: "X-Api-Key")
        XCTAssertEqual(message, "Expected no request to the foreign origin to carry X-Api-Key, but foreign request 1 did")
    }

    func testANonIntegerExpectedFails() {
        XCTAssertNotNil(checkForeignRequestCount(0, expected: .notInteger("\"0\""), max: 0))
    }

    // foreignRequestCount counts captured requests whose originKey equals the
    // foreign origin's, so the key must tell ports apart and fill default ones.
    func testOriginKeySeparatesPortsAndFillsDefaults() {
        let foreign = originKey(URL(string: "http://127.0.0.1:3001")!)
        XCTAssertEqual(foreign, originKey(URL(string: "http://127.0.0.1:3001/projects.json?page=2")!))
        XCTAssertEqual(foreign, originKey(URL(string: "HTTP://127.0.0.1:3001/x")!))
        XCTAssertNotEqual(foreign, originKey(URL(string: "http://127.0.0.1:3000/projects.json")!))
        XCTAssertNotEqual(foreign, originKey(URL(string: "https://127.0.0.1:3001/projects.json")!))
        XCTAssertEqual(originKey(URL(string: "https://example.com/a")!), originKey(URL(string: "https://example.com:443/b")!))
    }

    func testTheForeignOriginIsNeverTheAPIOrigin() {
        XCTAssertEqual("http://127.0.0.1:3001", foreignOrigin(for: "http://localhost:3000"))
        XCTAssertEqual("http://127.0.0.1:3002", foreignOrigin(for: "http://127.0.0.1:3001/"))
    }
}
