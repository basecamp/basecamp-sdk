import Basecamp
import ConformanceSupport
import Foundation

/// Default account ID for conformance tests. Not private: the path invariant
/// in the evaluator needs it to reconstruct the account-scoped URL the SDK
/// builds from an account-relative fixture path.
let testAccountID = "999"

/// Operations whose dispatch arm passes `configOverrides.maxItems` into the
/// SDK. Kept beside the backstop that enforces it so the two cannot drift:
/// widening one without the other is caught the first time a fixture asks.
private let operationsHonoringMaxItems: Set<String> = ["ListProjects"]

/// Same contract for `configOverrides.page`, which is a stronger claim: a
/// fixture setting it asserts a SINGLE request, so an unthreaded page would
/// let the SDK walk the whole collection while the fixture believed it had
/// pinned one page.
private let operationsHonoringPage: Set<String> = [
    "ListProjects", "ListProjectsPage", "GetPersonProgressPage", "SearchPage",
]

/// Same contract for `requestOptions` (SPEC §13): only these arms pass
/// `tc.sdkRequestOptions` to the SDK. Any other operation would run with the
/// empty default while the fixture believed it had attached headers and a
/// probe value.
private let operationsHonoringRequestOptions: Set<String> = [
    "ListProjects", "GetProject", "CreateProject", "TrashProject", "UpdateTodo", "EditTodo",
    // SPEC §13 "Idempotency Keys": a caller's key rides in the options.
    "CreateTodo", "UpdateProject",
    // SPEC §24 link siblings take per-call options like the operations they send.
    "GetBookmarkByLink", "BookmarkReadableByLink", "DeleteBookmarkByLink", "CreateBubbleUpByLink",
    "MarkReadableReadByLink", "UnsubscribeByLink", "CompleteTodoByLink",
    // The direct-upload pair and the §18 composite over them; a caller of the
    // generated PUT passes its own Content-MD5 this way.
    "AttachmentsUpload", "CreateDirectUpload", "UploadDirectUpload",
]

/// Temporary capability skips, keyed by exact test name.
///
/// It holds the `recordings_filing_wait.json` cases, of the Go-first filing
/// waits (SPEC Appendix F, Filing Waits), which a Swift port deletes; and
/// one `idempotency_key.json` case asking for the key on a network error,
/// which Swift's closed `BasecampError` cannot carry (SPEC §13 "Idempotency
/// Keys" names Swift's "none"), a standing platform exclusion rather than a
/// gap. Every other case in `conformance/tests` that this runner can reach, it runs.
/// It held the `recording_summary.json` cases while that Go-first composite
/// (SPEC Appendix F, Recording Summaries and Mention Helpers) had no Swift port;
/// the port landed and they went with it. Swift is three-gate (status, network
/// and idempotent-POST retry) and since #563 retries the authenticated download
/// hop too, so no other fixture asks for a capability the SDK lacks.
///
/// The one standing exclusion is architectural rather than a gap — the
/// `link-header` tag branch in the run loop, which no name-keyed entry can
/// express — and it does not live here.
///
/// Kept as a declared constant rather than deleted with its entries: it is the
/// seam `SWIFT_CONFORMANCE_NO_SKIPS` and `spec/zero-skip-roster.yml` both name,
/// and the next genuine capability gap is rostered by adding a line to it.
private let temporarySkips: [String: String] = [
    "RecordingsCopyAndWait starts the copy once and polls GetFiling until it completes":
        "Go-first composite (SPEC Appendix F, Filing Waits); not ported to this SDK yet.",
    "RecordingsMoveAndWait reports a filing Basecamp failed":
        "Go-first composite (SPEC Appendix F, Filing Waits); not ported to this SDK yet.",
    "RecordingsMoveAndWait polls nothing when Basecamp refuses the move":
        "Go-first composite (SPEC Appendix F, Filing Waits); not ported to this SDK yet.",
    "RecordingsCopyAndWait never resends a copy whose start answered 503":
        "Go-first composite (SPEC Appendix F, Filing Waits); not ported to this SDK yet.",
    "A lost response's error carries the key it sent":
        "closed enum: `BasecampError.network` has no member for the key, and adding one breaks every exhaustive switch (SPEC section 13, Idempotency Keys); a Swift caller passes its own key.",
]

/// The roster the run loop consults. `SWIFT_CONFORMANCE_NO_SKIPS=1` empties it,
/// so a temporary skip can be proven genuine before it is added and proven ready
/// to flip once the capability lands.
///
/// The value is compared exactly: an inherited empty or `=0` variable must not
/// quietly change what the suite covers.
private let swiftSkips: [String: String] =
    ProcessInfo.processInfo.environment["SWIFT_CONFORMANCE_NO_SKIPS"] == "1" ? [:] : temporarySkips

@main
struct Runner {
    static func main() async {
        // Child-process mode for the HTTPS-enforcement probe: constructing a
        // client with a non-HTTPS, non-localhost base URL must trap
        // (preconditionFailure), which only a subprocess can observe. Exit 0
        // means construction survived — the parent treats that as a failure.
        // Any arguments after the base URL are the case's developmentHttpHosts.
        if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--https-probe" {
            _ = BasecampClient(
                tokenProvider: StaticTokenProvider("conformance-test-token"),
                userAgent: "basecamp-conformance-runner/1.0",
                config: BasecampConfig(
                    baseURL: CommandLine.arguments[2],
                    developmentHTTPHosts: Set(CommandLine.arguments.dropFirst(3))),
                transport: ScriptedTransport(
                    responses: [], autoPaginates: false,
                    foreignOrigin: foreignOrigin(for: CommandLine.arguments[2]))
            )
            exit(0)
        }

        let testsDir = URL(fileURLWithPath: "../../tests", isDirectory: true)

        // Case census (#602) — see ConformanceSupport/CaseCensus.swift. Taken up
        // front, by its own walk, so a fixture tree this runner's directory
        // listing cannot see is reported before the run rather than inferred
        // from a short count afterwards.
        let expectedCases: Int
        do {
            expectedCases = try CaseCensus.nonLiveCaseCount(in: testsDir)
        } catch {
            FileHandle.standardError.write(
                Data("Error taking fixture census: \(error)\n".utf8))
            exit(1)
        }

        let files: [URL]
        do {
            files = try FileManager.default
                .contentsOfDirectory(at: testsDir, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "json" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            print("No test files found in \(testsDir.path): \(error)")
            exit(1)
        }
        // No early exit on an empty listing — unlike the catch above, which is a
        // genuine read failure. The census walks recursively and this listing
        // does not, so "the census found fixtures but this runner listed none"
        // is the nested-fixture under-count the census exists to reject. Exiting
        // here is non-zero either way, but it prints "No test files found" for a
        // tree that is full of them; falling through prints the count check's
        // diagnosis instead, which is the one that names what actually happened.
        if files.isEmpty {
            print("No test files found in \(testsDir.path)")
        }

        var passed = 0
        var failed = 0
        var skipped = 0
        // Recorded from the same branches that increment `skipped`, so the
        // manifest cannot claim a different set than the run took. All THREE
        // exclusion paths record: tag branch, named roster, runtime skip.
        var excluded: [ExecutionManifest.Exclusion] = []

        for file in files {
            // Live tests are TS-only (canonical wire-capturer); filter them out
            // so the offline Swift runner never sees unresolved ${...} fixtures.
            let testCases: [TestCase]
            do {
                let data = try Data(contentsOf: file)
                testCases = try JSONDecoder().decode([TestCase].self, from: data).filter(\.isMock)
            } catch {
                print("\n=== \(file.lastPathComponent) ===")
                print("  FAIL: could not decode fixture file: \(error)")
                failed += 1
                continue
            }
            if testCases.isEmpty { continue }
            print("\n=== \(file.lastPathComponent) ===")

            for tc in testCases {
                // The Swift SDK auto-paginates list operations (like TS and
                // Kotlin), so tests that assert requestCount=1 with Link
                // headers are not applicable.
                //
                // Page-read cases are the exception: a page sibling never
                // follows the link, so their count is exact for this SDK too.
                if tc.allTags.contains("link-header"), !tc.allTags.contains("page-read") {
                    skipped += 1
                    excluded.append(.init(
                        file: file.lastPathComponent, name: tc.name,
                        reason: "Swift SDK auto-paginates (follows Link headers by design)"))
                    print("  SKIP: \(tc.name)")
                    print("        Swift SDK auto-paginates (follows Link headers by design)")
                    continue
                }
                if let reason = swiftSkips[tc.name] {
                    skipped += 1
                    excluded.append(.init(file: file.lastPathComponent, name: tc.name, reason: reason))
                    print("  SKIP: \(tc.name)")
                    print("        \(reason)")
                    continue
                }

                let result = await runTest(tc)
                if result.skipped {
                    skipped += 1
                    excluded.append(.init(file: file.lastPathComponent, name: tc.name, reason: result.message))
                    print("  SKIP: \(tc.name)")
                    print("        \(result.message)")
                } else if result.passed {
                    passed += 1
                    print("  PASS: \(tc.name)")
                } else {
                    failed += 1
                    print("  FAIL: \(tc.name)")
                    print("        \(result.message)")
                }
            }
        }

        print("\n=== Summary ===")
        print("Passed: \(passed), Failed: \(failed), Skipped: \(skipped), "
            + "Total: \(passed + failed + skipped) "
            + "(fixtures declare \(expectedCases) non-live case(s))")

        let countFailure = CaseCensus.countFailure(
            ran: passed + failed + skipped, expected: expectedCases)
        if let countFailure {
            FileHandle.standardError.write(Data("\nFAIL: \(countFailure)\n".utf8))
        }

        // Written even when the run failed: a failing runner still has a
        // truthful exclusion set, and a missing manifest reads to the gate as
        // "this runner did not report", turning one failure into two.
        var manifestFailed = false
        do {
            try ExecutionManifest.write(
                runner: "swift", total: expectedCases, executed: passed + failed,
                excluded: excluded,
                to: URL(fileURLWithPath: "../../manifests", isDirectory: true))
        } catch {
            manifestFailed = true
            FileHandle.standardError.write(
                Data("\nFAIL: could not write execution manifest: \(error)\n".utf8))
        }

        exit(failed > 0 || countFailure != nil || manifestFailed ? 1 : 0)
    }

    static func runTest(_ tc: TestCase) async -> TestResult {
        // Defense-in-depth backstops for fixture shapes that would otherwise
        // produce a PASS while testing nothing. The AUTHORITATIVE enforcement
        // is `make conformance-fixtures-check` against conformance/schema.json,
        // which runs before the runners — but a runner that reports green on a
        // fixture it cannot honor is the failure mode this whole rock exists to
        // remove, so it fails loudly here too.

        // A case with no assertions runs an operation and verifies nothing.
        // An empty `assertions: []` is schema-legal, so the schema gate does
        // not catch it.
        if tc.allAssertions.isEmpty {
            return .fail("test case declares no assertions — it would pass without verifying anything")
        }

        // An EMPTY response queue is a deliberate declaration (the HTTPS
        // enforcement case makes no request at all); an ABSENT key is a
        // malformed fixture, and the two must not collapse.
        if !tc.declaresMockResponses {
            return .fail("mock test case is missing mockResponses (an empty queue must be stated explicitly)")
        }

        for (i, mock) in tc.responses.enumerated() {
            // The schema pins the literal `true`. `networkError: false`
            // alongside a status otherwise reads as a plain success and slips
            // past the exactly-one-of check below.
            if let flag = mock.networkError, !flag {
                return .fail("mockResponses[\(i)]: networkError must be the literal true when present, got false")
            }
            // Neither mode set would be served as `status ?? 200`, a false
            // positive; both active is ambiguous.
            if (mock.status != nil) == mock.isNetworkError {
                return .fail("mockResponses[\(i)] must set exactly one of status or networkError (got status=\(mock.status.map(String.init) ?? "nil"), networkError=\(mock.isNetworkError))")
            }
        }
        // Before dispatch, so an errorRaised case cannot take a resolver error
        // for the SDK's own (unresolvedHeaderToken).
        if let failure = unresolvedHeaderToken(tc.responses.map(\.allHeaders)) {
            return .fail("fixture error: \(failure)")
        }

        // maxItems reaches the SDK only through the per-operation options of
        // the arms that thread it. Any other operation would run UNBOUNDED
        // pagination while the fixture believed it had capped the walk, so the
        // request-count assertion would be measuring something else entirely.
        // Fail rather than silently ignore; add the operation to the dispatch
        // arm and to this roster together.
        if tc.configOverrides?.maxItems != nil, !operationsHonoringMaxItems.contains(tc.operation) {
            return .fail("configOverrides.maxItems is set but \(tc.operation)'s dispatch does not thread it through — it would paginate unbounded")
        }

        if tc.configOverrides?.page != nil, !operationsHonoringPage.contains(tc.operation) {
            return .fail("configOverrides.page is set but \(tc.operation)'s dispatch does not thread it through — it would paginate past the pinned page")
        }

        for call in [tc] + tc.priorCases
        where call.requestOptions != nil && !operationsHonoringRequestOptions.contains(call.operation) {
            return .fail("requestOptions is set but \(call.operation)'s dispatch does not thread it through — the call would run with empty options")
        }

        // Detect if the fixture uses Link next headers (SDK will auto-paginate).
        // This only relaxes the TRANSPORT, which answers an over-walk with a
        // terminal empty page instead of a 500. The count assertion stays exact,
        // so an SDK that fetches too many pages reports a clean
        // "Expected N requests, got N+1" rather than a decode error.
        let autoPaginates = tc.responses.contains { mock in
            mock.allHeaders.contains { key, value in
                key.lowercased() == "link" && value.contains("rel=\"next\"")
            }
        }

        let baseURL = tc.configOverrides?.baseUrl ?? "http://localhost:3000"
        // ScriptedTransport answers every request itself, whatever its host,
        // so a development host that does not resolve (nip.io) still reaches
        // the mock.
        let developmentHosts = tc.configOverrides?.developmentHttpHosts ?? []
        let transport = ScriptedTransport(
            responses: tc.responses, autoPaginates: autoPaginates,
            foreignOrigin: foreignOrigin(for: baseURL))

        var caughtError: BasecampError?
        // A SPEC §18 composite's own error identity, which no BasecampError case
        // can carry: "under no Campfire you can currently see" is neither an API
        // read failure nor incomplete discovery, and a fixture has to be able to
        // pin which one it got. Held apart from `caughtError` for the same
        // reason that one withholds a decoder rejection — a fixture pinning a
        // canonical HTTP code must never be satisfied by a semantic one.
        var semanticError: SemanticError?
        var httpStatus: Int?
        var dispatch = DispatchResult()

        // Set when the dispatch failed by ANY mechanism, including a decoder
        // rejection that never becomes a BasecampError. Only `errorRaised`
        // reads it; errorType, errorCode and errorMessage still read
        // caughtError, so a fixture pinning a canonical code cannot be
        // satisfied by a raw DecodingError.
        var dispatchFailed = false
        // SPEC §13 "Read-Your-Writes Tokens": a require read the server did
        // not confirm. Its own type in Swift (BasecampError is closed), so
        // held apart from caughtError; asserted as errorCode not_confirmed.
        var notConfirmed: NotConfirmedError?
        // SPEC §13 "Idempotency Keys": a refused keyed create, its own type
        // for the same reason; asserted as errorCode outcome_unknown.
        var outcomeUnknown: OutcomeUnknownError?
        // The requests each prior call made, in run order, and where the
        // case's own call began (SPEC §19 priorCalls).
        var priorSpans: [PriorSpan] = []
        // A fixture declaring errorRaised is asserting that the body is
        // DELIBERATELY malformed and that refusing it is the behaviour under
        // test (#576). That flips the usual reading of a decoder rejection
        // below: it is the point of the case, not an under-specified mock body
        // to repair.
        let expectsFailure = tc.allAssertions.contains { $0.type == "errorRaised" }

        if requiresHTTPSCrashProbe(baseURL, developmentHosts: developmentHosts) {
            // The SDK enforces HTTPS with preconditionFailure — a trap, not a
            // thrown error — so it can only be observed from outside the
            // process. The probe re-runs this binary in --https-probe mode and
            // expects the child to die; a surviving child means enforcement
            // did not fire.
            switch runHTTPSProbe(baseURL, developmentHosts: developmentHosts) {
            case .enforced:
                caughtError = .usage(message: "Base URL must use HTTPS: \(baseURL)", hint: nil)
                // The child died as required, so the dispatch DID fail — by a
                // trap rather than a throw. Recording only caughtError left
                // this the one failure path that did not flag itself, and an
                // errorRaised fixture with an http:// configOverrides.baseUrl
                // would have read it as a call that succeeded.
                dispatchFailed = true
            case .constructionSucceeded:
                return .fail("client construction with non-HTTPS base URL unexpectedly succeeded")
            case .probeFailure(let message):
                return .fail("HTTPS probe failed to run: \(message)")
            }
        } else {
            let client = BasecampClient(
                tokenProvider: StaticTokenProvider("conformance-test-token"),
                userAgent: "basecamp-conformance-runner/1.0",
                config: BasecampConfig(
                    baseURL: baseURL,
                    // Swift exposes no numeric cap by design (SPEC section 2
                    // validation step 4): its loop is driven by the per-operation
                    // retry.max ceiling, so the cap maps onto the on/off knob that
                    // IS its spelling of the same contract.
                    //
                    // The cutoff is > 1, not > 0, because the key is a TOTAL
                    // attempt count: 0 and 1 both mean exactly one attempt, and
                    // "one attempt" is what enableRetry: false spells here.
                    // Mapping 1 to enabled would hand this runner the
                    // per-operation ceiling of 2-3 attempts while the four
                    // numeric SDKs made exactly one. Matches shouldEnableRetry
                    // in the TypeScript runner.
                    enableRetry: (tc.configOverrides?.maxRetries).map { $0 > 1 } ?? true,
                    // SPEC §17's store, for a case that turns it on.
                    enableCache: tc.configOverrides?.cacheEnabled ?? false,
                    maxPages: tc.configOverrides?.maxPages ?? 10_000,
                    developmentHTTPHosts: Set(developmentHosts),
                    webOrigins: Set((tc.configOverrides?.webOrigins ?? []).map {
                        $0.replacingOccurrences(of: "{{foreignOrigin}}", with: foreignOrigin(for: baseURL))
                    })
                ),
                transport: transport
            )
            let account = client.forAccount(testAccountID)

            // SPEC §19 priorCalls: same client, in order, before the case's
            // own call. Their results are not asserted; one that fails is a
            // fixture error, not the SDK's verdict on the case.
            for prior in tc.priorCases {
                let start = transport.captured.count
                do {
                    _ = try await dispatchOperation(prior, account)
                } catch let error as RunnerError {
                    return .fail(error.description)
                } catch {
                    return .fail("fixture error: prior call \(prior.operation) failed: \(error)")
                }
                priorSpans.append(PriorSpan(call: prior, requests: start..<transport.captured.count))
            }

            do {
                dispatch = try await dispatchOperation(tc, account)
                httpStatus = transport.lastConsumedIndex.flatMap { tc.responses[$0].status }
            } catch let error as BasecampError {
                // Since #604 the SDK maps a body the model refuses into the
                // SPEC §6 malformed-2xx-body shape — a statusless `.api` —
                // rather than letting the `DecodingError` out raw. That arrives
                // here, not in the `DecodingError` branch below, so the #555
                // policy is re-applied at this seam: routing it onward would
                // both lose the loud "fix the fixture body" failure and let a
                // fixture pinning `errorCode: api_error` be satisfied by a
                // decoder rejection, which is exactly what `caughtError` is
                // withheld to prevent.
                //
                // The SDK is asked which shape this is rather than told: a
                // statusless `.api` is also what the pagination same-origin
                // guard throws, and `security.json` asserts on that refusal.
                // `decodeFailure` is set by the SDK's decode wrapper and by the
                // §18 composites restating that same failure, and by nothing
                // else — so this seam holds no copy of a message to drift from
                // (#750, replacing a `@_spi(Conformance)` substring test).
                if let decodeFailure = error.decodeFailure {
                    guard expectsFailure else {
                        return .fail("Mock body lacks required Swift model fields: \(decodeFailure)")
                    }
                    dispatchFailed = true
                } else {
                    caughtError = error
                    dispatchFailed = true
                    httpStatus = error.httpStatusCode
                }
            } catch let error as RecordingSummaryError {
                // Thrown before or instead of an HTTP failure by the Appendix F
                // composite. A constituent read that fails still throws its own
                // BasecampError and is caught above, which is what lets the
                // "returns a Campfire candidate's 403 as that read's error" case
                // assert `forbidden` rather than a composite identity.
                semanticError = SemanticError(
                    type: semanticErrorType(error), message: error.message, code: error.canonicalCode)
                dispatchFailed = true
            } catch let error as NotConfirmedError {
                notConfirmed = error
                dispatchFailed = true
                httpStatus = error.httpStatus
            } catch let error as OutcomeUnknownError {
                outcomeUnknown = error
                dispatchFailed = true
                httpStatus = error.httpStatus
            } catch let error as RunnerError {
                // A fixture the dispatch table cannot honor as written: an
                // unknown operation, or a parameter that would have been
                // coerced into a call against the wrong resource. Both are
                // fixture bugs to fix, not runner limitations to skip.
                return .fail(error.description)
            } catch let error as DecodingError {
                // Reached only by a decode the SDK's primitives do not own —
                // the wrapper-field decode a generated wrapped-list method runs
                // after the primitive returns. Everything the primitives decode
                // arrives above as a statusless `.api` (#604), and both paths
                // apply the same policy.
                //
                // A mock body that fails the model's required-field validation
                // is a fixture bug, not a runner limitation: fail loudly so it
                // gets fixed (canonical bodies live in spec/fixtures/) instead
                // of silently degrading coverage. Kotlin's #555 policy, adopted
                // from day one.
                //
                // Unless the fixture declares errorRaised: then the body is
                // deliberately malformed and Codable refusing it IS the
                // behaviour under test. That is how Swift satisfies the #576
                // kill cases — the decoder is its guard, where TypeScript,
                // Python and Ruby need a hand-written one.
                guard expectsFailure else {
                    return .fail("Mock body lacks required Swift model fields: \(describeDecodingError(error))")
                }
                dispatchFailed = true
            } catch {
                return .fail("Unexpected exception: \(type(of: error)): \(error)")
            }
        }

        return evaluateAssertions(
            tc,
            transport: transport,
            caughtError: caughtError,
            semanticError: semanticError,
            notConfirmed: notConfirmed,
            outcomeUnknown: outcomeUnknown,
            priorSpans: priorSpans,
            dispatchFailed: dispatchFailed,
            httpStatus: httpStatus,
            dispatch: dispatch
        )
    }
}

// MARK: - HTTPS enforcement probe

private enum HTTPSProbeOutcome {
    case enforced
    case constructionSucceeded
    case probeFailure(String)
}

/// Mirrors the SDK's cleartext carve-out (loopback, *.localhost per RFC 6761,
/// and the case's developmentHttpHosts matched exactly and case-insensitively
/// on the parsed host; HTTP(S)-only) just to ROUTE the test: carved-out URLs are safe to construct
/// in-process; everything else must go through the crash probe. The probe
/// itself exercises the SDK's real enforcement, so a routing mistake here
/// surfaces as a loud failure, never a silent pass.
///
/// The SDK traps on EVERY parsed non-HTTPS scheme outside the carve-out, not
/// just `http` — `BasecampClient` tests `scheme != "https"`. Routing only
/// `http` through the probe meant a fixture with, say, `ftp://` or
/// `ws://localhost` would trap in-process and take the entire conformance run
/// down with it, losing every result after it.
private func requiresHTTPSCrashProbe(_ baseURL: String, developmentHosts: [String]) -> Bool {
    // An unparseable URL never reaches the scheme check in the SDK either: the
    // guard is `if let url = URL(string:)`, so construction survives.
    guard let url = URL(string: baseURL) else { return false }
    let scheme = url.scheme?.lowercased()
    if scheme == "https" { return false }
    // The carve-out is HTTP(S)-only, matching the SDK's isLocalhost.
    guard scheme == "http" else { return true }
    guard var host = url.host?.lowercased() else { return true }
    if host.hasPrefix("["), host.hasSuffix("]") {
        host = String(host.dropFirst().dropLast())
    }
    let isLocal = host == "localhost" || host == "127.0.0.1" || host == "::1"
        || host.hasSuffix(".localhost")
    let isListed = developmentHosts.contains { $0.lowercased() == host }
    return !(isLocal || isListed)
}

private func runHTTPSProbe(_ baseURL: String, developmentHosts: [String]) -> HTTPSProbeOutcome {
    let probe = Process()
    probe.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    probe.arguments = ["--https-probe", baseURL] + developmentHosts
    probe.standardError = Pipe()  // suppress the expected crash banner
    probe.standardOutput = Pipe()
    do {
        try probe.run()
        probe.waitUntilExit()
    } catch {
        return .probeFailure("\(error)")
    }
    let crashed = probe.terminationReason == .uncaughtSignal || probe.terminationStatus != 0
    return crashed ? .enforced : .constructionSucceeded
}

// MARK: - Decoding-error rendering

/// Renders a DecodingError with the missing key and coding path, which is the
/// actionable part when a fixture body under-specifies a model.
private func describeDecodingError(_ error: DecodingError) -> String {
    func renderPath(_ path: [any CodingKey]) -> String {
        path.map(\.stringValue).joined(separator: ".")
    }
    switch error {
    case .keyNotFound(let key, let context):
        return "missing key \"\(key.stringValue)\" at \(renderPath(context.codingPath))"
    case .typeMismatch(let type, let context):
        return "type mismatch (expected \(type)) at \(renderPath(context.codingPath)): \(context.debugDescription)"
    case .valueNotFound(let type, let context):
        return "null for non-optional \(type) at \(renderPath(context.codingPath))"
    case .dataCorrupted(let context):
        return "corrupted data at \(renderPath(context.codingPath)): \(context.debugDescription)"
    @unknown default:
        return "\(error)"
    }
}
