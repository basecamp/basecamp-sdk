import XCTest

@testable import ConformanceSupport

/// responseBody string assertions compare RFC 3339 date-times as instants, as
/// the Go, Rust and TypeScript runners do (`recording_summary.json` pins
/// `updated_at` that way).
final class InstantsTests: XCTestCase {
    func testEqualInstantsInDifferentSpellingsAgree() {
        XCTAssertEqual(sameRFC3339Instant("2024-01-20T15:30:00.000-06:00", "2024-01-20T21:30:00.000Z"), true)
        XCTAssertEqual(sameRFC3339Instant("2024-01-20T15:30:00.000-06:00", "2024-01-20T21:30:00Z"), true)
        XCTAssertEqual(sameRFC3339Instant("2022-10-28T13:53:58.169+05:30", "2022-10-28t08:23:58.169000z"), true)
        XCTAssertEqual(sameRFC3339Instant("1969-12-31T23:59:59.999Z", "1970-01-01T00:00:00.000+00:01"), false)
        XCTAssertEqual(sameRFC3339Instant("0001-01-01T00:00:00Z", "0001-01-01T00:00:00.000Z"), true)
    }

    func testDifferentInstantsDisagree() {
        XCTAssertEqual(sameRFC3339Instant("2024-01-20T15:30:00.000-06:00", "2024-01-20T15:30:00.000Z"), false)
        XCTAssertEqual(sameRFC3339Instant("2024-01-20T21:30:00.0001Z", "2024-01-20T21:30:00.0009Z"), false)
        XCTAssertEqual(sameRFC3339Instant("2024-01-20T21:30:00.001Z", "2024-01-20T21:30:00Z"), false)
    }

    /// Anything that is not a date-time on both sides is not this rule's call.
    func testNonInstantsFallBackToStrings() {
        for (e, a) in [("2024-01-20", "2024-01-20"), ("2024-01-20T21:30:00Z", "x"), ("active", "active"),
                       ("2024-01-20T21:30:00", "2024-01-20T21:30:00Z"), ("2024-02-30T00:00:00Z", "2024-03-01T00:00:00Z"),
                       ("2024-01-20T21:30:00.1234567891Z", "2024-01-20T21:30:00.123456789Z"),
                       ("2024-01-20T21:30:00+0600", "2024-01-20T15:30:00Z")] {
            XCTAssertNil(sameRFC3339Instant(e, a), "\(e) vs \(a)")
        }
    }
}
