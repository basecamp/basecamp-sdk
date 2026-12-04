import XCTest

@testable import ConformanceSupport

/// Both halves of the zero-request exemption. Only the exempting direction
/// runs against a committed fixture (the request_options refusal cases).
final class ZeroRequestExemptionTests: XCTestCase {
    func testZeroRequestsPlusAnExpectedErrorIsExempt() {
        XCTAssertTrue(zeroRequestExemptionApplies([("requestCount", 0), ("errorCode", nil)]))
        XCTAssertTrue(zeroRequestExemptionApplies([("errorRaised", nil), ("requestCount", 0)]))
    }

    func testZeroRequestsAssertingSuccessIsNotExempt() {
        // The branch under test: a zero-request case asserting success must
        // still fail on its unused queued responses.
        XCTAssertFalse(zeroRequestExemptionApplies([("requestCount", 0), ("noError", nil)]))
        XCTAssertFalse(zeroRequestExemptionApplies([("requestCount", 0)]))
    }

    func testAnErrorWithoutPinningZeroRequestsIsNotExempt() {
        XCTAssertFalse(zeroRequestExemptionApplies([("requestCount", 1), ("errorCode", nil)]))
        XCTAssertFalse(zeroRequestExemptionApplies([("errorCode", nil)]))
    }
}
