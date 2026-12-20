import XCTest

@testable import ConformanceSupport

/// `requestHeaderSame`: both requests carry the header, and their equality
/// is what `expected` says. Each case would pass against a helper that
/// skipped one of those checks, so each pins one.
final class RequestHeaderSameTests: XCTestCase {
    private let key = "Idempotency-Key"

    func testEqualValuesHoldWhenExpectedSame() {
        XCTAssertNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"b\"", "\"b\""], index: 1, otherIndex: 2, expected: true))
    }

    func testDifferentValuesFailWhenExpectedSame() {
        XCTAssertNotNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"b\""], index: 0, otherIndex: 1, expected: true))
    }

    func testDifferentValuesHoldWhenExpectedDifferent() {
        XCTAssertNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"b\""], index: 0, otherIndex: 1, expected: false))
    }

    func testEqualValuesFailWhenExpectedDifferent() {
        XCTAssertNotNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"a\""], index: 0, otherIndex: 1, expected: false))
    }

    func testARepeatedHeaderFailsEitherWay() {
        // Foundation joins a repeat with ", ": the same duplicate on both
        // requests must not pass as "the same key", nor a duplicate on one
        // side as "a new key".
        for expected in [true, false] {
            XCTAssertNotNil(requestHeaderSameFailure(
                name: key, values: ["\"a\", \"a\"", "\"a\", \"a\""], index: 0, otherIndex: 1, expected: expected))
            XCTAssertNotNil(requestHeaderSameFailure(
                name: key, values: ["\"a\", \"b\"", "\"c\""], index: 0, otherIndex: 1, expected: expected))
            XCTAssertNotNil(requestHeaderSameFailure(
                name: key, values: ["\"c\"", "\"a\", \"b\""], index: 0, otherIndex: 1, expected: expected))
        }
    }

    func testAMissingHeaderFailsEitherWay() {
        // Two absent headers are not "the same key", and an absent one is not
        // "a new key": a call that sent none must not pass either pin.
        for expected in [true, false] {
            XCTAssertNotNil(requestHeaderSameFailure(
                name: key, values: [nil, nil], index: 0, otherIndex: 1, expected: expected))
            XCTAssertNotNil(requestHeaderSameFailure(
                name: key, values: ["\"a\"", nil], index: 0, otherIndex: 1, expected: expected))
            XCTAssertNotNil(requestHeaderSameFailure(
                name: key, values: ["", "\"a\""], index: 0, otherIndex: 1, expected: expected))
        }
    }

    func testIndexesResolveAsEveryPerRequestIndexDoes() {
        XCTAssertNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"b\"", "\"b\""], index: -2, otherIndex: -1, expected: true))
        XCTAssertNotNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"a\""], index: 0, otherIndex: 2, expected: true))
    }

    func testMissingOtherIndexOrExpectedFails() {
        XCTAssertNotNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"a\""], index: 0, otherIndex: nil, expected: true))
        XCTAssertNotNil(requestHeaderSameFailure(
            name: key, values: ["\"a\"", "\"a\""], index: 0, otherIndex: 1, expected: nil))
    }
}
