/// Assertion types that say the call is expected to fail.
public let errorExpectingAssertionTypes: Set<String> = ["errorCode", "errorType", "errorRaised", "errorMessage"]

/// Whether a case that queues mock responses may still make no request.
///
/// The runner fails a case that queues responses but captured none: the
/// operation never reached the transport, so nothing it asserts was watched.
/// The one exemption is a refusal case — request_options.json's owned-header
/// and unsafe-header cases (SPEC §13) — which queues a success as bait so an
/// SDK that failed to refuse would answer from it, and pins that nothing was
/// sent. That takes both halves: an explicit `requestCount: 0` AND an
/// assertion that the call fails. `requestCount: 0` alone would also exempt
/// a case asserting success, letting an operation that short-circuited before
/// the transport pass with its queued responses unused.
///
/// Here rather than inline for the reason the target exists: no committed
/// fixture reaches the refusing side, so it is unit-tested instead.
///
/// - Parameter assertions: each assertion's type and integer `expected`.
public func zeroRequestExemptionApplies(_ assertions: [(type: String, expectedInt: Int?)]) -> Bool {
    assertions.contains { $0.type == "requestCount" && $0.expectedInt == 0 }
        && assertions.contains { errorExpectingAssertionTypes.contains($0.type) }
}
