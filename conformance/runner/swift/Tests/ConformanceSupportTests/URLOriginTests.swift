import XCTest

@testable import ConformanceSupport

/// The urlOrigin "rejected" contract, including the page-read arm (SPEC §8
/// "Single-Page Reads", step 5): a sibling that returns the cross-origin next
/// link as its continuation makes exactly one request, so only the raised
/// check can tell it from one that refused the link.
final class URLOriginTests: XCTestCase {
    private let pageReadTags = ["pagination", "page-read", "security", "cross-origin"]
    private let walkTags = ["security", "ssrf", "cross-origin", "pagination"]
    private let pageReadMessage =
        "Expected the page read to raise on a cross-origin next link (SPEC §8 Single-Page Reads), but it returned without an error"

    func testPageReadWithoutAnErrorFails() {
        XCTAssertEqual(
            pageReadMessage,
            urlOriginFailure(tags: pageReadTags, expected: "rejected", requestCount: 1, raised: false))
    }

    func testPageReadWithAnErrorPasses() {
        XCTAssertNil(urlOriginFailure(tags: pageReadTags, expected: "rejected", requestCount: 1, raised: true))
    }

    func testWalkWithoutAnErrorStillPasses() {
        XCTAssertNil(urlOriginFailure(tags: walkTags, expected: "rejected", requestCount: 1, raised: false))
    }

    func testFollowedLinkFailsEitherWay() {
        for tags in [walkTags, pageReadTags] {
            XCTAssertEqual(
                "Expected cross-origin URL rejection (1 request), but 2 requests were made",
                urlOriginFailure(tags: tags, expected: "rejected", requestCount: 2, raised: true))
        }
    }
}
