import XCTest

@testable import ConformanceSupport

/// The `{{httpdate+Ns}}` header token (SPEC §19, conformance/schema.json).
///
/// A static fixture has no clock, so the positive half of SPEC §6's HTTP-date
/// branch was unpinnable until this token (#780). These cases pin the
/// resolver's arithmetic against a frozen instant so the fixture's one-sided
/// timing floor rests on a deterministic contract.
final class HeaderTokensTests: XCTestCase {
    /// A quarter-second into 10:18:14 UTC, so floor and round-up differ.
    private let now = Date(timeIntervalSince1970: 1_623_233_894.25)
    private let foreignOrigin = "http://127.0.0.1:9"

    func testPlainValuesPassThrough() throws {
        for value in ["", "2", "Wed, 09 Jun 2021 10:18:14 GMT", "application/json", "{not a token}"] {
            XCTAssertEqual(try resolveHeaderValue(value, now: now, foreignOrigin: foreignOrigin), value)
        }
    }

    func testHttpdateResolvesToTheWholeSecondPastN() throws {
        XCTAssertEqual(try resolveHeaderValue("{{httpdate+2s}}", now: now, foreignOrigin: foreignOrigin), "Wed, 09 Jun 2021 10:18:17 GMT")
        XCTAssertEqual(try resolveHeaderValue("{{httpdate+0s}}", now: now, foreignOrigin: foreignOrigin), "Wed, 09 Jun 2021 10:18:15 GMT")
        XCTAssertEqual(try resolveHeaderValue("{{httpdate+10s}}", now: now, foreignOrigin: foreignOrigin), "Wed, 09 Jun 2021 10:18:25 GMT")
    }

    func testUnknownTokensAreErrorsNotLiterals() {
        for value in ["{{httpdate}}", "{{httpdate+2}}", "{{httpdate-2s}}", "{{now}}", "{{}}", "{{httpdate+1000000000s}}"] {
            XCTAssertThrowsError(try resolveHeaderValue(value, now: now, foreignOrigin: foreignOrigin), value) { error in
                XCTAssertTrue("\(error)".contains(value), "error for \(value) does not name the token: \(error)")
            }
        }
    }

    /// Served literally, a typo'd foreign origin in a Link resolves as a
    /// same-origin path, and a foreignRequestCount case passes without ever
    /// naming the foreign origin.
    func testUnknownTokensEmbeddedInAValueAreErrors() {
        for value in [
            "<{{foreignOrign}}/projects.json?page=3>; rel=\"next\"",
            "<{{foreignOrigin}/projects.json?page=3>; rel=\"next\"",
            "{{httpdate+2s}",
            "{{foreignOrigin}}/a/{{now}}",
            "x {{httpdate+2s}}",
            "{{httpdate+2s}} x",
            "</projects.json?page=3>; rel=\"next\" {{}}",
        ] {
            XCTAssertThrowsError(try resolveHeaderValue(value, now: now, foreignOrigin: foreignOrigin), value)
        }
    }

    func testForeignOriginIsSubstitutedInsideAValue() throws {
        XCTAssertEqual(
            try resolveHeaderValue("<{{foreignOrigin}}/projects.json?page=3>; rel=\"next\"", now: now, foreignOrigin: foreignOrigin),
            "<http://127.0.0.1:9/projects.json?page=3>; rel=\"next\"")
    }

    func testForeignOriginIsSubstitutedAsAWholeValue() throws {
        XCTAssertEqual(try resolveHeaderValue("{{foreignOrigin}}", now: now, foreignOrigin: foreignOrigin), "http://127.0.0.1:9")
        XCTAssertEqual(
            try resolveHeaderValue("{{foreignOrigin}}/a {{foreignOrigin}}/b", now: now, foreignOrigin: foreignOrigin),
            "http://127.0.0.1:9/a http://127.0.0.1:9/b")
    }

    func testTheUnknownTokenErrorNamesBothTokens() {
        XCTAssertThrowsError(try resolveHeaderValue("{{now}}", now: now, foreignOrigin: foreignOrigin)) { error in
            XCTAssertTrue("\(error)".contains("{{httpdate+Ns}} and {{foreignOrigin}}"), "\(error)")
        }
    }

    // Checked before dispatch: raised while serving, the resolver's error would
    // reach the SDK as a transport error and satisfy an errorRaised case.
    func testACaseUnresolvedHeaderTokenIsFoundBeforeDispatch() {
        let found = unresolvedHeaderToken([
            ["Link": "</projects.json?page=2>; rel=\"next\""],
            ["Link": "<{{foreignOrign}}/projects.json?page=2>; rel=\"next\""],
        ])
        XCTAssertTrue(found?.contains("mockResponses[1].headers.Link") ?? false, String(describing: found))
        XCTAssertNil(unresolvedHeaderToken([["Link": "<{{foreignOrigin}}/a>"], ["Retry-After": "{{httpdate+2s}}"]]))
    }
}
