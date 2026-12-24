import Basecamp
import ConformanceSupport
import Foundation

/// Outcome of a single conformance test.
struct TestResult {
    let passed: Bool
    let message: String
    var skipped: Bool = false

    static func fail(_ message: String) -> TestResult {
        TestResult(passed: false, message: message)
    }
}

/// SDK-observed values captured from a dispatched operation.
struct DispatchResult {
    /// X-Total-Count as parsed by the SDK into ListResult.meta.totalCount.
    var totalCount: Int? = nil
    /// True when the SDK truncated results (maxPages/maxItems cap hit).
    var truncated: Bool? = nil
    /// The deserialized SDK response re-serialized to JSON (responseBody assertions).
    var resultJSON: JSON? = nil
    /// Set by the page-read arms only, from the LAST page of the chain. Its
    /// presence is what lets `responseMeta` tell a page whose `next` is
    /// genuinely null from an operation that produced no page at all.
    var page: PageMeta? = nil
}

/// What a page-read case observes of the last `Page` it read (SPEC section 8,
/// Single-Page Reads).
struct PageMeta {
    let itemCount: Int
    let hasNext: Bool
    /// The continuation with the mock server's origin written as `{origin}`.
    let next: String?
    /// `X-Total-Count`, nil when absent (unlike ListMeta's 0).
    let totalCount: Int?
    /// The wrapper person's id, for the wrapped sibling.
    var personId: Int? = nil
}

/// Maps a BasecampError onto the conformance error-code vocabulary shared by
/// every runner (auth_required, not_found, ...).
func conformanceCode(_ error: BasecampError) -> String {
    switch error {
    case .auth: "auth_required"
    case .forbidden: "forbidden"
    case .notFound: "not_found"
    case .rateLimit: "rate_limit"
    case .validation, .peopleConfirmationRequired: "validation"
    case .api, .contentVersionConflict: "api_error"
    case .network: "network"
    case .usage: "usage"
    case .ambiguous: "ambiguous"
    case .limitExceeded: "limit_exceeded"
    case .cacheMiss: "cache_miss"
    }
}

/// The hops a multi-request composite is allowed to make, for the operations
/// whose hops address DIFFERENT resources and so cannot all be described by the
/// fixture's single `path` field.
///
/// This is not an exemption. A later hop with no indexed `requestPath` assertion
/// is checked here instead of against the fixture path: it must be one of the
/// shapes the composite is defined to make, AND it must carry the ids the
/// fixture named. A dispatch that read the wrong project, listed Campfires it
/// had no business listing, or looked for some other line still fails — which is
/// what the implicit invariant is for, and what a blanket `continue` would have
/// thrown away for the two cases that assert only a request count and an error
/// type.
///
/// Returns nil when the operation makes no such hops, which is every operation
/// but these two; the read-modify-write composites GET and PUT one resource and
/// stay under the fixture-path rule.
private func compositeHopIsOnContract(
    _ tc: TestCase, path: String, accountID: String
) -> Bool? {
    // Answer "not my business" BEFORE anything else: every other operation is
    // governed by the fixture-path rule, and a `false` here would put a download
    // hop, a pagination follow or a redirect under a contract written for two
    // composites.
    switch tc.operation {
    case "RecordingsSummarize", "CommentsCreateWithMentions": break
    default: return nil
    }

    let segments = path.split(separator: "/").map(String.init)
    guard segments.first == accountID else { return false }
    let hop = Array(segments.dropFirst())

    func id(_ key: String) -> String? {
        tc.pathParams?[key].flatMap { $0.intValue.map(String.init) ?? $0.stringValue }
    }

    switch tc.operation {
    case "RecordingsSummarize":
        // The bucket's own Campfire (its project, or its Ping, read at
        // /circles, when it is not one), the account-wide Campfire listing, and
        // a line read under one candidate Campfire — the discovery, in the only
        // shapes it has.
        if hop.count == 2, hop[0] == "projects" || hop[0] == "circles" {
            return id("bucketId").map { hop[1] == "\($0).json" } ?? false
        }
        if hop == ["chats.json"] { return true }
        if hop.count == 4, hop[0] == "chats", hop[2] == "lines", Int(hop[1]) != nil {
            return id("recordingId").map { hop[3] == "\($0).json" } ?? false
        }
        return false
    case "CommentsCreateWithMentions":
        // One read per mentioned person, then the comment write.
        if hop.count == 2, hop[0] == "people" {
            let mentioned = tc.requestBody?["mentions"]?.arrayValue?
                .compactMap { $0.intValue.map(String.init) } ?? []
            return mentioned.contains { hop[1] == "\($0).json" }
        }
        if hop.count == 3, hop[0] == "recordings", hop[2] == "comments.json" {
            return hop[1] == id("recordingId")
        }
        return false
    default:
        // Unreachable: the switch at the top already returned for these.
        return nil
    }
}

/// A §18 composite's own error identity, in the vocabulary the fixtures use.
///
/// The composites' failures are not HTTP failures: "this chat line is under no
/// Campfire you can currently see" is neither a read that failed nor discovery
/// that could not finish, and the message text cannot carry that distinction in
/// a way a fixture can assert. Every runner names them the same way — see the Go
/// runner's `semanticErrorType` — and each SDK maps its own error kinds onto the
/// shared names.
struct SemanticError {
    let type: String
    let message: String
    /// The canonical SPEC §6 code the SDK classifies this verdict under. Taken
    /// from the SDK rather than from a table here, so a fixture pinning the
    /// code pins what a consumer of the SDK would read.
    let code: String
}

/// Maps the Swift SDK's composite error onto that shared vocabulary.
func semanticErrorType(_ error: RecordingSummaryError) -> String {
    switch error {
    case .recordingUnresolved: "recording_unresolved"
    case .campfireDiscoveryIncomplete: "campfire_discovery_incomplete"
    case .noRecordingType: "no_recording_type"
    case .unknownRecordingType: "unknown_recording_type"
    case .bucketMismatch: "bucket_mismatch"
    }
}

/// The vocabulary `semanticErrorType` can produce. Same contract as
/// `knownErrorTypes` below: a name missing here can never be asserted, so the
/// guard meant to catch a typo'd identity would forbid a real one instead.
private let knownSemanticErrorTypes: Set<String> = [
    "recording_unresolved", "campfire_discovery_incomplete", "no_recording_type",
    "unknown_recording_type", "bucket_mismatch",
    "filing_refused", "filing_may_have_started", "filing_failed", "filing_unsettled",
]

/// The vocabulary `conformanceCode` can produce. It must stay in sync with that
/// mapping: a member missing here can never be asserted, so the guard meant to
/// catch a typo'd error type silently forbids a real one instead.
private let knownErrorTypes: Set<String> = [
    "not_found", "auth_required", "forbidden", "rate_limit",
    "validation", "api_error", "usage", "network", "ambiguous", "limit_exceeded",
    "cache_miss",
    // SPEC §13 "Read-Your-Writes Tokens": Swift's NotConfirmedError.
    "not_confirmed",
]

/// The requests one of a case's prior calls made (SPEC §19 priorCalls): held
/// to that call's own method and path by the implicit invariants, where the
/// case's own requests are held to the case's.
struct PriorSpan {
    let call: TestCase
    let requests: Range<Int>
}

/// Compares an expected fixture value against an actual JSON value,
/// preserving 64-bit integer precision. Nil means equal.
private func compareJSON(_ label: String, _ expected: JSON?, _ actual: JSON, side: AssertedSide) -> String? {
    guard let expected else { return "\(label): assertion has no expected value" }
    if let expInt = expected.intValue, let actInt = actual.intValue {
        return expInt == actInt ? nil : "Expected \(label) = \(expInt), got \(actInt)"
    }
    // On the response side two RFC 3339 date-times compare as instants
    // (ConformanceSupport/Instants.swift), as in the Go, Rust and TypeScript
    // runners: the SDK writes every instant in UTC with milliseconds, whatever
    // offset the fixture spelled it in. A request is compared as sent.
    if case .string(let e) = expected, case .string(let a) = actual, let same = sameRFC3339Instant(e, a, side: side) {
        return same ? nil : "Expected \(label) = \(expected.display) (as an instant), got \(actual.display)"
    }
    return expected == actual ? nil : "Expected \(label) = \(expected.display), got \(actual.display)"
}

/// Compares an expected fixture value against a loosely-typed actual value
/// (error fields, response meta). Nil means equal.
private func compareValue(_ label: String, _ expected: JSON?, _ actual: Any?) -> String? {
    guard let expected else { return "\(label): assertion has no expected value" }
    switch expected {
    case .null:
        // An explicit `expected: null` asserts the observed field is absent.
        // Falling through to the string fallback compared nil against the
        // literal "null" and always failed.
        if let actual { return "Expected \(label) = null, got \(actual)" }
    case .bool(let b):
        if (actual as? Bool) != b { return "Expected \(label) = \(b), got \(String(describing: actual))" }
    case .int(let i):
        let actualInt: Int64? = switch actual {
        case let n as Int: Int64(n)
        case let n as Int64: n
        default: nil
        }
        if actualInt != i { return "Expected \(label) = \(i), got \(String(describing: actual))" }
    case .string(let s):
        let actualString = actual.map { "\($0)" }
        if actualString != s { return "Expected \(label) = \"\(s)\", got \(String(describing: actual))" }
    default:
        let actualString = actual.map { "\($0)" }
        if actualString != expected.display { return "Expected \(label) = \(expected.display), got \(String(describing: actual))" }
    }
    return nil
}

/// Evaluates every assertion in the fixture against the recorded transport
/// traffic and dispatch outcome. Direct port of the Kotlin evaluator.
func evaluateAssertions(
    _ tc: TestCase,
    transport: ScriptedTransport,
    caughtError: BasecampError?,
    // No default either: a composite failure that reached no call site would
    // read as "the call succeeded", which is the same fail-open shape the
    // comment below rejects for `dispatchFailed`.
    semanticError: SemanticError?,
    notConfirmed: NotConfirmedError?,
    // SPEC §13 "Idempotency Keys": a keyed create's refusal whose outcome is
    // unknown. Its own type in Swift (BasecampError is closed), so held apart
    // from caughtError like notConfirmed; asserted as errorCode outcome_unknown.
    outcomeUnknown: OutcomeUnknownError?,
    priorSpans: [PriorSpan],
    // No default. The one call site is required to say whether the dispatch
    // failed, because a defaulted `false` fails CLOSED: a future call site that
    // omitted it would report "the call succeeded" on a call that did not, and
    // every errorRaised fixture would go red for a reason nowhere near the bug.
    dispatchFailed: Bool,
    httpStatus: Int?,
    dispatch: DispatchResult
) -> TestResult {
    let captured = transport.captured
    let requestCount = captured.count

    // A fixture that queues responses is testing a wire operation, so one must
    // have happened. Every invariant below is guarded on having captured a
    // request, so an operation short-circuited before the transport would slip
    // through all of them and pass on a bare noError assertion — the runner
    // reporting green on a call it never watched.
    //
    // An EMPTY queue is the deliberate no-request case: the HTTPS-enforcement
    // fixture makes no call at all, and says so with requestCount 0.
    //
    // So is a queue paired with an explicit `requestCount: 0` AND an expected
    // error: the refusal cases of request_options.json (SPEC §13) and the
    // page-read continuation refusals of pagination.json (SPEC §8) queue a
    // success as bait, so an SDK that failed to refuse would answer from it, and
    // pin that nothing was sent. See zeroRequestExemptionApplies
    // (ConformanceSupport/ZeroRequestExemption.swift): a zero pin on a case
    // asserting success is not exempt.
    let pinsZeroRequests = zeroRequestExemptionApplies(
        tc.allAssertions.map { (type: $0.type, expectedInt: $0.expected?.intValue.map { Int($0) }) })
    if !tc.responses.isEmpty, captured.isEmpty, !pinsZeroRequests {
        return .fail("fixture queues \(tc.responses.count) mock response(s) but the operation made no request — it never reached the transport")
    }

    // The implicit invariants below defer to an explicit assertion, but only
    // for the exact request that assertion names. "Any assertion of this type
    // exists" is too coarse: the EditTodo edit-clear fixture pins requestPath
    // at index 1 only, so a coarse exemption left the composite's leading GET
    // unchecked — a regression there would keep the method, body, count and
    // index-1 path assertions all green.
    func explicitAssertionCovers(_ type: String, request index: Int) -> Bool {
        tc.allAssertions.contains {
            $0.type == type && resolveRequestIndex($0.requestIndex, requestCount) == index
        }
    }

    // Implicit method invariant: the scripted transport answers any verb, so a
    // wrong-verb request (e.g. a PUT regressing to POST) would consume a queued
    // response silently.
    //
    // EVERY hop, like the path invariant below. Retries repeat the verb, a
    // redirect followed after a GET stays a GET, and the read-modify-write
    // composites — the one place a later hop legitimately differs — pin their
    // hops with indexed requestMethod assertions already. Checking only the
    // first left the download flows able to POST their signed final hop and
    // still satisfy path, authorization, count and noError.
    // A prior call's requests (SPEC §19 priorCalls) are held to that call's
    // own method and path; the case's own begin where the last one ended.
    let ownStart = priorSpans.last?.requests.upperBound ?? 0
    func priorCall(_ index: Int) -> TestCase? {
        priorSpans.first { $0.requests.contains(index) }?.call
    }
    let fixtureMethod = tc.fixtureMethod.uppercased()
    for (i, request) in captured.enumerated() {
        let method = priorCall(i)?.fixtureMethod.uppercased() ?? fixtureMethod
        if method.isEmpty { continue }
        if explicitAssertionCovers("requestMethod", request: i) { continue }
        // SPEC §13 "Probe on ambiguity": a keyed create's lost response may
        // send one GetMyProfile. A case that pins that hop's path with
        // requestPath has named it, and a probe is always a GET.
        if explicitAssertionCovers("requestPath", request: i), request.method == "GET",
            request.path.hasSuffix("/my/profile.json") { continue }
        if request.method != method {
            return .fail("Expected request \(i) to use method \(method), got \(request.method)")
        }
    }
    for span in priorSpans where !span.call.fixturePath.isEmpty {
        let params = (span.call.pathParams ?? [:]).compactMapValues {
            $0.stringValue ?? $0.intValue.map(String.init)
        }
        switch renderFixturePath(span.call.fixturePath, params) {
        case .unsubstituted(let name):
            return .fail("prior call path \"\(span.call.fixturePath)\" has no pathParams entry for \"\(name)\"")
        case .rendered(let expected):
            // A prior call's path names its API-origin request; a hop to the
            // foreign origin (download hop 2) is the one its redirect named,
            // pinned by the case's foreignRequestCount instead.
            for i in span.requests
            where !explicitAssertionCovers("requestPath", request: i) && !transport.isForeign(captured[i]) {
                if !requestPathMatches(captured[i].path, fixturePath: expected, accountID: testAccountID) {
                    let want = expectedRequestPath(expected, accountID: testAccountID)
                    return .fail("Expected prior call request \(i) at path \(want), got \(captured[i].path)")
                }
            }
        }
    }

    // Requests that follow a rel="next" link are governed by the LINK
    // invariant below instead: they go where the previous response SAID to go,
    // which the fixtures state root-relative, so they legitimately arrive
    // unscoped. Each hop is pinned by exactly one rule — the most specific one
    // that applies — rather than by two rules that disagree.
    let linkFollowers: Set<Int> = Set(
        tc.responses.enumerated().compactMap { i, mock in
            mock.allHeaders.contains { $0.key.lowercased() == "link" && nextLinkTarget($0.value) != nil }
                ? i + 1 : nil
        }
    )

    // Implicit PATH invariant, for the same reason: the transport answers any
    // URL, so an operation aimed at the wrong endpoint consumes the queued
    // responses and passes its retry, status, auth and pagination assertions
    // against a resource the fixture never named. Checking the verb alone left
    // that open.
    //
    // EVERY hop, not just the first. Retries and pagination stay on the
    // fixture's path, and so do the read-modify-write composites — a card or
    // todo edit GETs and PUTs the same resource, so a regression in either
    // hop alone is exactly what this catches. The hops that legitimately go
    // elsewhere are the download redirect and delegation flows, and those say
    // so with their own indexed requestPath assertions rather than being
    // waved through by a rule in here.
    if !tc.fixturePath.isEmpty, !captured.isEmpty {
        let params = (tc.pathParams ?? [:]).compactMapValues {
            $0.stringValue ?? $0.intValue.map(String.init)
        }
        switch renderFixturePath(tc.fixturePath, params) {
        case .unsubstituted(let name):
            return .fail("fixture path \"\(tc.fixturePath)\" has no pathParams entry for \"\(name)\"")
        case .rendered(let expected):
            for (i, request) in captured.enumerated() where i >= ownStart {
                if linkFollowers.contains(i) { continue }
                if explicitAssertionCovers("requestPath", request: i) { continue }
                // A composite whose hops address DIFFERENT resources has no one
                // path for the fixture's `path` field to name, so that field
                // names the first hop and the rest are held to the composite's
                // own contract instead — same strictness, different rule. The
                // read-modify-write composites are untouched: they GET and PUT
                // the same resource, so every hop of theirs is still checked
                // against the fixture path, which is the regression the
                // invariant was written for.
                if i > ownStart, let onContract = compositeHopIsOnContract(
                    tc, path: request.path, accountID: testAccountID)
                {
                    if onContract { continue }
                    return .fail(
                        "Expected request \(i) to be one of \(tc.operation)'s hops against the resources the fixture named, got \(request.path)")
                }
                if !requestPathMatches(request.path, fixturePath: expected, accountID: testAccountID) {
                    let want = expectedRequestPath(expected, accountID: testAccountID)
                    return .fail("Expected request \(i) at path \(want), got \(request.path)")
                }
            }
        }
    }

    // Implicit LINK invariant: a response that advertises rel="next" says
    // exactly which URL to fetch, so the following request must be that URL —
    // query string included. The path check above cannot see the query, and
    // the transport answers any URL from the same queue, so pagination that
    // refetched page 1 was handed page 2's body and reported three requests,
    // three pages, all green.
    //
    // Only constrains a hop that actually happened: a walk stopped by a cap,
    // or a link the SDK is meant to refuse (cross-origin, protocol downgrade),
    // simply has no following request to check.
    for (i, mock) in tc.responses.enumerated() where i + 1 < captured.count {
        guard let link = mock.allHeaders.first(where: { $0.key.lowercased() == "link" })?.value,
              let target = nextLinkTarget(link)
        else { continue }
        let follower = captured[i + 1]
        // Resolve against the request that carried the link, so a relative
        // target is compared the way the SDK had to resolve it.
        let resolved = URL(string: target, relativeTo: follower.request.url)
        let wanted = resolved.map { url -> String in
            guard let query = url.query, !query.isEmpty else { return url.path }
            return "\(url.path)?\(query)"
        } ?? target
        if follower.pathAndQuery != wanted {
            return .fail("Response \(i) advertised rel=\"next\" \(target), so request \(i + 1) must fetch \(wanted), got \(follower.pathAndQuery)")
        }
    }

    for assertion in tc.allAssertions {
        switch assertion.type {
        case "requestCount":
            guard let expected = assertion.expected?.intValue.map(Int.init) else {
                return .fail("requestCount assertion missing expected value")
            }
            // Exact, including the auto-paginating fixtures. A lower bound
            // makes the cap assertions vacuous in the direction that matters:
            // "Pagination stops at maxPages safety cap" and "maxItems caps
            // results across pages" both queue THREE pages and expect TWO
            // requests, so `>=` passes an SDK that ignored the cap and walked
            // every page. The first-page-only fixture, the one case where the
            // count genuinely does not apply to an auto-paginating SDK, is
            // excluded by its own `link-header` tag before it reaches here.
            //
            // Swift excludes the whole CASE where Go, Python, Ruby and
            // TypeScript exclude only this ASSERTION (#573). Deliberate, not
            // drift: `httpStatus` is the status of the last mock response the
            // SDK consumed, and an auto-paginating SDK walks past the end of a
            // one-response queue, so the fixture's `statusCode: 200` cannot be
            // satisfied. Narrowing this arm was tried and reverted — `make
            // conformance-swift` then reports `Expected status code 200, but
            // got no response` and exits 2. Do not "align" it with the other
            // four without widening the status model first.
            if requestCount != expected {
                return .fail("Expected \(expected) requests, got \(requestCount)")
            }

        case "statusCode", "responseStatus":
            guard let expected = assertion.expected?.intValue.map(Int.init) else {
                return .fail("\(assertion.type) assertion missing expected value")
            }
            guard let actual = httpStatus else {
                return .fail("Expected status code \(expected), but got no response")
            }
            if actual != expected {
                return .fail("Expected status code \(expected), got \(actual)")
            }

        case "responseBody":
            let fieldPath = assertion.fieldPath
            guard let result = dispatch.resultJSON else {
                return .fail("responseBody.\(fieldPath): no result captured from operation")
            }
            guard let actual = result.navigate(fieldPath) else {
                return .fail("responseBody.\(fieldPath): field not found in result")
            }
            if let failure = compareJSON("responseBody.\(fieldPath)", assertion.expected, actual, side: .response) {
                return .fail(failure)
            }

        case "noError":
            if let caughtError {
                return .fail("Expected no error, got: \(caughtError.message)")
            }
            if let semanticError {
                return .fail("Expected no error, got: \(semanticError.message)")
            }
            if let notConfirmed {
                return .fail("Expected no error, got: \(notConfirmed.description)")
            }
            if let outcomeUnknown {
                return .fail("Expected no error, got: \(outcomeUnknown.description)")
            }

        // The inverse of noError, and deliberately code-agnostic. See
        // errorRaisedFailure (ConformanceSupport/ErrorRaised.swift) for the
        // contract and for why the branch lives there rather than inline: no
        // committed fixture can reach its failing side, so it is unit-tested
        // instead.
        //
        // Read from BOTH signals: every path that records caughtError also sets
        // dispatchFailed, and the union keeps that true by construction rather
        // than by call-site discipline.
        case "errorRaised":
            if let message = errorRaisedFailure(
                dispatchFailed: dispatchFailed || caughtError != nil || notConfirmed != nil || outcomeUnknown != nil)
            {
                return .fail(message)
            }

        case "requestPath":
            guard let expected = assertion.expected?.stringValue else {
                return .fail("requestPath assertion missing expected value")
            }
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("requestPath[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            if captured[idx].path != expected {
                return .fail("Expected request path \"\(expected)\" at index \(assertion.requestIndex), got \"\(captured[idx].path)\"")
            }

        case "requestQueryParam":
            let name = assertion.fieldPath
            let expected: ExpectedQueryValue
            switch assertion.expected {
            case .array(let items)?: expected = .all(items.map(\.queryText))
            case let value?: expected = .first(value.queryText)
            case nil: return .fail("requestQueryParam assertion missing expected value")
            }
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("requestQueryParam[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            let url = captured[idx].request.url
            let query = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.percentEncodedQuery }
            if let message = queryParamFailure(name: name, actual: queryValues(query, name: name), expected: expected) {
                return .fail("\(message) at index \(assertion.requestIndex)")
            }

        case "requestMethod":
            guard let expected = assertion.expected?.stringValue?.uppercased() else {
                return .fail("requestMethod assertion missing expected value")
            }
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("requestMethod[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            if captured[idx].method != expected {
                return .fail("Expected request method \(expected) at index \(assertion.requestIndex), got \(captured[idx].method)")
            }

        case "requestBody":
            // `path` names one key; empty, `expected` is the WHOLE body,
            // compared exactly, so a key the SDK added fails rather than
            // slipping past.
            let key = assertion.fieldPath
            let label = key.isEmpty
                ? "requestBody[\(assertion.requestIndex)]"
                : "requestBody.\(key)[\(assertion.requestIndex)]"
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("\(label): no request recorded at that index (\(requestCount) requests)")
            }
            guard let body = captured[idx].bodyJSON else {
                return .fail("\(label): request has no JSON body")
            }
            let actual: JSON
            if key.isEmpty {
                actual = body
            } else {
                guard let navigated = body.navigate(key) else {
                    return .fail("\(label): key not present in request body")
                }
                actual = navigated
            }
            if let failure = compareJSON(label, assertion.expected, actual, side: .request) {
                return .fail(failure)
            }

        case "requestBodyRaw":
            // The raw bytes of a non-JSON body (an upload), compared exactly.
            // expected is UTF-8 text, or base64 with encoding "base64".
            let label = "requestBodyRaw[\(assertion.requestIndex)]"
            guard let expected = assertion.expected?.stringValue else {
                return .fail("requestBodyRaw assertion missing expected value")
            }
            let expectedBytes: Data
            switch assertion.encoding ?? "utf8" {
            case "utf8": expectedBytes = Data(expected.utf8)
            case "base64":
                guard let decoded = Data(base64Encoded: expected) else {
                    return .fail("\(label): expected is not valid base64")
                }
                expectedBytes = decoded
            case let other: return .fail("\(label): unknown encoding \(other)")
            }
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("\(label): no request recorded at that index (\(requestCount) requests)")
            }
            let actual = captured[idx].request.httpBody ?? Data()
            if actual != expectedBytes {
                return .fail("\(label): expected \(expectedBytes.count) bytes, got \(actual.count) differing bytes")
            }

        case "requestHeaderValue":
            let headerName = assertion.fieldPath
            guard let expected = assertion.expected?.stringValue else {
                return .fail("requestHeaderValue assertion missing expected value")
            }
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("requestHeaderValue \(headerName)[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            // Foundation joins a repeated header with commas; the schema keeps
            // commas out of expected, so a repeat fails here (SPEC §19).
            let actual = captured[idx].header(headerName)
            if actual != expected {
                return .fail("Expected request header \(headerName)=\"\(expected)\" on request index \(idx), got \"\(actual ?? "nil")\"")
            }

        case "requestBodyAbsent":
            let key = assertion.fieldPath
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("requestBodyAbsent.\(key)[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            if let body = captured[idx].bodyJSON, body.navigate(key) != nil {
                return .fail("requestBodyAbsent.\(key)[\(assertion.requestIndex)]: key unexpectedly present in request body")
            }

        case "delayBetweenRequests":
            // Delegated to ConformanceSupport so the bounds branches are
            // unit-testable. This evaluator used to measure gap 0 and ignore
            // the assertion's index, and skipped the check entirely on a
            // single-request run — the #563/#568 false-green, which downloads
            // fixtures (index 0 AND index 1) walk straight into.
            if let failure = checkDelayGaps(
                captured.map(\.monotonicMs),
                minDelayMs: assertion.minDelayMs,
                index: assertion.gapIndex
            ) {
                return .fail(failure)
            }

        case "headerValue":
            let headerName = assertion.fieldPath
            guard let expected = assertion.expected?.stringValue else {
                return .fail("headerValue assertion missing expected value")
            }
            if headerName.lowercased() == "x-total-count" {
                let actual = dispatch.totalCount.map(String.init)
                if actual != expected {
                    return .fail("SDK meta.totalCount: expected \(expected), got \(actual ?? "nil")")
                }
            } else {
                guard let first = tc.responses.first else {
                    return .fail("Expected response header \(headerName)=\(expected), but no mock responses defined")
                }
                let actual = first.allHeaders[headerName]
                if actual != expected {
                    return .fail("Expected response header \(headerName)=\(expected), got \(actual ?? "nil")")
                }
            }

        case "errorType", "errorCode":
            guard let expected = assertion.expected?.stringValue else {
                return .fail("\(assertion.type) assertion missing expected value")
            }
            // A composite identity answers `errorType` with its own name, and
            // `errorCode` with the canonical §6 code the SDK CLASSIFIES it
            // under (`RecordingSummaryError.canonicalCode`). The two stay
            // different questions: `canonicalCode` only ever returns a member
            // of the closed taxonomy, so a fixture still cannot satisfy a
            // canonical code with a semantic name.
            if let semanticError, assertion.type == "errorCode" {
                let actual = semanticError.code
                // The claim that `canonicalCode` only ever returns a member of
                // the closed taxonomy is CHECKED here rather than trusted: a
                // composite that minted a name of its own would otherwise
                // satisfy this assertion against a fixture that named the same
                // invented string, which is the confusion the split between
                // errorType and errorCode exists to prevent.
                guard knownErrorTypes.contains(actual) else {
                    return .fail(
                        "SDK classified \"\(semanticError.type)\" as \"\(actual)\", "
                            + "which is outside SPEC §6's closed taxonomy")
                }
                if actual != expected {
                    return .fail("Expected error code \"\(expected)\", got \"\(actual)\"")
                }
                break
            }
            if let semanticError, assertion.type == "errorType" {
                guard knownSemanticErrorTypes.contains(expected)
                    || knownErrorTypes.contains(expected)
                else {
                    return .fail("Unknown conformance error type \"\(expected)\"")
                }
                if semanticError.type != expected {
                    return .fail(
                        "Expected error type \"\(expected)\", got \"\(semanticError.type)\" (\(semanticError.message))")
                }
                break
            }
            if notConfirmed != nil {
                if expected != "not_confirmed" {
                    return .fail("Expected error code \"\(expected)\", got \"not_confirmed\"")
                }
                break
            }
            if let outcomeUnknown {
                if expected != outcomeUnknown.code {
                    return .fail("Expected error code \"\(expected)\", got \"\(outcomeUnknown.code)\"")
                }
                break
            }
            guard let caughtError else {
                return .fail("Expected error \(assertion.type == "errorType" ? "type" : "code") \"\(expected)\", but got no error")
            }
            if assertion.type == "errorType", !knownErrorTypes.contains(expected) {
                return .fail("Unknown conformance error type \"\(expected)\"")
            }
            let actual = conformanceCode(caughtError)
            if actual != expected {
                return .fail("Expected error code \"\(expected)\", got \"\(actual)\"")
            }

        case "errorMessage":
            guard let expected = assertion.expected?.stringValue else {
                return .fail("errorMessage assertion missing expected value")
            }
            guard let actual = caughtError?.message ?? semanticError?.message ?? notConfirmed?.description
                ?? outcomeUnknown?.message
            else {
                return .fail("Expected error message containing \"\(expected)\", but got no error")
            }
            if !actual.contains(expected) {
                return .fail("Expected error message containing \"\(expected)\", got \"\(actual)\"")
            }

        case "errorField":
            let fieldPath = assertion.fieldPath
            if let outcomeUnknown {
                let actual: Any? = switch fieldPath {
                case "idempotencyKey": outcomeUnknown.idempotencyKey
                case "httpStatus": outcomeUnknown.httpStatus
                case "retryable": outcomeUnknown.isRetryable
                case "code": outcomeUnknown.code
                case "message": outcomeUnknown.message
                case "requestId": outcomeUnknown.requestId
                case "hint": outcomeUnknown.hint
                default: nil
                }
                if actual == nil, !["requestId"].contains(fieldPath) {
                    return .fail("Unknown error field on OutcomeUnknownError: \(fieldPath)")
                }
                if let failure = compareValue("error.\(fieldPath)", assertion.expected, actual) {
                    return .fail(failure)
                }
                break
            }
            guard let caughtError else {
                // Deliberately not answered from `semanticError`: every field
                // below is an HTTP-shaped property a composite identity does not
                // have, and inventing one would be worse than saying so.
                if semanticError != nil {
                    return .fail(
                        "Expected error field \(fieldPath), but the failure was a composite identity with no HTTP shape")
                }
                return .fail("Expected error field \(fieldPath), but got no error")
            }
            let actual: Any? = switch fieldPath {
            case "httpStatus": caughtError.httpStatusCode
            case "retryable": caughtError.isRetryable
            case "code": conformanceCode(caughtError)
            case "message": caughtError.message
            case "requestId": caughtError.requestId
            case "hint": caughtError.hint
            case "retryAfter": caughtError.retryAfterSeconds
            case "confirmationPeople.0.id": caughtError.confirmationPeople?.first?.id
            // SPEC §13: Swift's closed BasecampError carries no key, so
            // `idempotencyKey` is always absent on it.
            case "idempotencyKey": nil
            case "contentVersion":
                if case .contentVersionConflict(_, let version, _, _, _) = caughtError { version } else { nil as String? }
            default: nil
            }
            if actual == nil, !["httpStatus", "retryable", "code", "message", "requestId", "hint", "retryAfter", "confirmationPeople.0.id", "idempotencyKey", "contentVersion"].contains(fieldPath) {
                return .fail("Unknown error field: \(fieldPath)")
            }
            if let failure = compareValue("error.\(fieldPath)", assertion.expected, actual) {
                return .fail(failure)
            }

        case "headerInjected":
            let headerName = assertion.fieldPath
            guard let expected = assertion.expected?.stringValue else {
                return .fail("headerInjected assertion missing expected value")
            }
            // Index-aware like headerPresent/headerAbsent and the other
            // runners: reading captured.first regardless would validate the
            // initial attempt when the fixture named a retry or a second hop.
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("headerInjected \(headerName)[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            let actual = captured[idx].header(headerName)
            // Content-Type may include charset (e.g., "application/json; charset=utf-8")
            let matches: Bool = if headerName.lowercased() == "content-type" {
                actual?.lowercased().hasPrefix(expected.lowercased()) ?? false
            } else {
                actual == expected
            }
            if !matches {
                return .fail("Expected header \(headerName)=\"\(expected)\" on request index \(idx), got \"\(actual ?? "nil")\"")
            }

        case "headerPresent":
            let headerName = assertion.fieldPath
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("headerPresent \(headerName)[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            let actual = captured[idx].header(headerName)
            if actual == nil || actual?.isEmpty == true {
                return .fail("Expected header \(headerName) present on request index \(idx), but it was empty or missing")
            }

        case "requestHeaderSame":
            if let message = requestHeaderSameFailure(
                name: assertion.fieldPath, values: captured.map { $0.header(assertion.fieldPath) },
                index: assertion.requestIndex, otherIndex: assertion.otherIndex,
                expected: assertion.expected?.boolValue)
            {
                return .fail(message)
            }

        case "headerAbsent":
            let headerName = assertion.fieldPath
            guard let idx = resolveRequestIndex(assertion.requestIndex, requestCount) else {
                return .fail("headerAbsent \(headerName)[\(assertion.requestIndex)]: no request recorded at that index (\(requestCount) requests)")
            }
            // A present-but-empty header must fail an absence assertion, same
            // as the Go runner's Values check.
            if let actual = captured[idx].header(headerName) {
                return .fail("Expected header \(headerName) absent on request index \(idx), got \"\(actual)\"")
            }

        case "requestQueryAbsent":
            if let message = checkRequestQueryAbsent(
                captured.map(\.rawQuery), name: assertion.fieldPath, index: assertion.requestIndex)
            {
                return .fail(message)
            }

        case "foreignRequestCount":
            let expected: ExpectedCount = switch assertion.expected {
            case nil, .null?: .absent
            case let value?: value.intValue.flatMap { Int(exactly: $0) }.map { .integer($0) } ?? .notInteger(value.display)
            }
            if let message = checkForeignRequestCount(
                transport.foreignRequestCount, expected: expected, max: assertion.maxValue)
            {
                return .fail(message)
            }

        case "requestScheme":
            if assertion.expected?.stringValue == "https", caughtError == nil {
                return .fail("Expected HTTPS enforcement error, but request succeeded over HTTP")
            }

        // A page read must also raise on the cross-origin next link (SPEC §8
        // "Single-Page Reads", step 5). See urlOriginFailure
        // (ConformanceSupport/URLOrigin.swift). Raised reads every failure
        // signal, the same union errorRaised reads plus a composite identity.
        case "urlOrigin":
            if let message = urlOriginFailure(
                tags: tc.allTags, expected: assertion.expected?.stringValue, requestCount: requestCount,
                raised: dispatchFailed || caughtError != nil || semanticError != nil || notConfirmed != nil
                    || outcomeUnknown != nil)
            {
                return .fail(message)
            }

        case "responseMeta":
            let fieldPath = assertion.fieldPath
            let actual: Any?
            if let page = dispatch.page {
                // A page read: every key reads the last Page, so an explicit
                // null (next, totalCount) is a value the page reported, never
                // a field the arm left unset.
                switch fieldPath {
                case "itemCount": actual = page.itemCount
                case "hasNext": actual = page.hasNext
                case "next": actual = page.next
                case "totalCount": actual = page.totalCount
                case "personId":
                    guard let personId = page.personId else {
                        return .fail("responseMeta.personId: \(tc.operation) reports no wrapper person")
                    }
                    actual = personId
                default:
                    return .fail("Unknown page response meta field: \(fieldPath)")
                }
            } else {
                actual = switch fieldPath {
                case "totalCount": dispatch.totalCount
                case "truncated": dispatch.truncated
                default: nil
                }
                if !["totalCount", "truncated"].contains(fieldPath) {
                    return .fail("Unknown response meta field: \(fieldPath)")
                }
            }
            if let failure = compareValue("meta.\(fieldPath)", assertion.expected, actual) {
                return .fail(failure)
            }

        default:
            return .fail("Unknown assertion type: \(assertion.type)")
        }
    }

    return TestResult(passed: true, message: "All assertions passed")
}
