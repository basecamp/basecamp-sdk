import BasecampSDKCore
import BasecampProjects
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The executor conformance suite (SPEC §13 "Request Executor", "Executor
/// conformance"): run it against your own `RequestExecutor` to check it
/// keeps the contract a `BasecampClient` relies on.
///
/// It needs no test framework and nothing from this repository: it starts a
/// loopback HTTP/1.1 server on 127.0.0.1, sends requests through the executor
/// (and through a client built on it, for the mapping cases), and returns a
/// report of each case.
///
/// ```swift
/// let report = await ExecutorConformance.run(MyExecutor())
/// XCTAssertTrue(report.passed, report.description)
/// ```
///
/// The executor must send requests to `http://127.0.0.1:<port>` as given (the
/// suite's URLs are on that origin) and may authenticate them however it
/// likes. Cases that answer 429 or 503 carry `Retry-After: 1`, so an executor
/// that retries those for idempotent requests takes a few seconds.
public enum ExecutorConformance {
    /// The cases, in the order they run.
    public static let caseNames = [
        "sends-as-given",
        "statuses-pass-through",
        "non-idempotent-once",
        "write-redirect-not-followed",
        "cache-miss",
        "revalidation",
        "error-keeps-stored",
        "redirected-read-whole",
        "streaming-body",
        "cancellation",
        "page-walk-tag",
        "page-walk-staging",
        "read-your-writes",
        "fresh-after-store",
        "late-304",
        "errors-pass-through",
    ]

    /// Runs every case against `executor` and reports each.
    public static func run(_ executor: any RequestExecutor) async -> ExecutorConformanceReport {
        await run(executor, state: ServerState())
    }

    /// Runs every case against `executor`, on a server whose changing answers
    /// `state` keeps, so a test can read what the server saw.
    static func run(_ executor: any RequestExecutor, state: ServerState) async -> ExecutorConformanceReport {
        let server: LoopbackServer
        do {
            server = try LoopbackServer(handler: { route($0, state) })
        } catch {
            return ExecutorConformanceReport(cases: [
                .init(name: "setup", failures: ["could not start the loopback server: \(error)"])
            ])
        }
        defer { server.stop() }
        let suite = Suite(server: server, executor: executor, state: state)
        var cases: [ExecutorConformanceReport.Case] = []
        cases.append(.init(name: "sends-as-given", failures: await suite.sendsAsGiven()))
        cases.append(.init(name: "statuses-pass-through", failures: await suite.statusesPassThrough()))
        cases.append(.init(name: "non-idempotent-once", failures: await suite.nonIdempotentOnce()))
        cases.append(.init(name: "write-redirect-not-followed", failures: await suite.writeRedirectNotFollowed()))
        cases.append(.init(name: "cache-miss", failures: await suite.cacheMiss()))
        cases.append(.init(name: "revalidation", failures: await suite.revalidation()))
        cases.append(.init(name: "error-keeps-stored", failures: await suite.errorKeepsStored()))
        cases.append(.init(name: "redirected-read-whole", failures: await suite.redirectedReadWhole()))
        cases.append(.init(name: "streaming-body", failures: await suite.streamingBody()))
        cases.append(.init(name: "cancellation", failures: await suite.cancellation()))
        cases.append(.init(name: "page-walk-tag", failures: await suite.pageWalkTag()))
        cases.append(.init(name: "page-walk-staging", failures: await suite.pageWalkStaging()))
        cases.append(.init(name: "read-your-writes", failures: await suite.readYourWrites()))
        cases.append(.init(name: "fresh-after-store", failures: await suite.freshAfterStore()))
        cases.append(.init(name: "late-304", failures: await suite.late304()))
        cases.append(.init(name: "errors-pass-through", failures: await suite.errorsPassThrough()))
        return ExecutorConformanceReport(cases: cases)
    }

    // MARK: - Server behaviour

    static let passThroughStatuses = [304, 401, 403, 404, 422, 429, 500, 503]
    static let streamLength = 1 << 20
    /// Far past `cancellationBound`, so an executor that ignores
    /// cancellation is still waiting when the bound expires; `stop()` ends
    /// the hold early.
    static let holdSeconds = 30.0

    /// How long a cancelled call may take to end.
    static let cancellationBound: Double = 2

    /// The stream body's bytes: position-dependent, so a reordered or
    /// dropped chunk does not compare equal.
    static func streamByte(_ index: Int) -> UInt8 {
        UInt8(truncatingIfNeeded: index &* 31 &+ (index >> 8) &+ (index >> 16))
    }

    static let streamPayload: Data = Data((0..<streamLength).map(streamByte))

    @Sendable static func route(_ request: LoopbackServer.Request, _ state: ServerState) -> LoopbackServer.Reply {
        // RFC 9111 §5.2.1.7: nothing is stored here, so only-if-cached is a 504.
        if let cacheControl = request.combined("Cache-Control"),
           cacheControl.lowercased().contains("only-if-cached") {
            return .respond(status: 504, headers: [], body: Data())
        }
        // fresh-after-store: 200 with the current version, its ETag and an
        // hour's freshness, carrying Freshness and Fresh-After only while the
        // suite says so (step 4); a bare 304 to a request carrying the
        // current ETag.
        if request.path == freshAfterStorePath {
            let version = state.freshAfterStoreVersion
            if request.header("Fresh-After") != nil { state.recordFreshAfterStoreValidator(request.header("If-None-Match")) }
            if request.header("If-None-Match") == freshAfterStoreETag(version) {
                return .respond(status: 304, headers: [("ETag", freshAfterStoreETag(version))], body: Data())
            }
            var headers = [
                ("Content-Type", "application/json"), ("ETag", freshAfterStoreETag(version)),
                ("Cache-Control", "private, max-age=3600"),
            ]
            if state.takeFreshAfterStoreClaims() {
                headers += [("Freshness", "fresh"), ("Fresh-After", freshAfterStoreToken)]
            }
            return .respond(status: 200, headers: headers, body: Data(#"{"version":\#(version)}"#.utf8))
        }
        // late-304: 200 with the current version and its ETag, 304 to a
        // request carrying that ETag, and, once armed, the request carrying
        // version 1's held, to be answered 304 when the suite releases it.
        if request.path == late304PlainPath || request.path == late304WalkPath {
            let validator = request.header("If-None-Match")
            let version = state.late304Version
            if validator == late304ETag(1), state.late304Holds(request.path) {
                return .hold(seconds: holdSeconds, status: 304, headers: [("ETag", late304ETag(1))], body: Data())
            }
            if validator == late304ETag(version) {
                return .respond(status: 304, headers: [("ETag", late304ETag(version))], body: Data())
            }
            return .respond(
                status: 200, headers: [("Content-Type", "application/json"), ("ETag", late304ETag(version))],
                body: Data(#"{"fetched":\#(version)}"#.utf8))
        }
        // page-walk-tag and page-walk-staging: /page-walk/changing/<name> is
        // a new version on every fetch; /page-walk/steady never changes and
        // answers its ETag with a 304; a changing one the suite marks gone
        // answers 404.
        if request.path.hasPrefix("/page-walk/") {
            if request.path.hasPrefix("/page-walk/steady") {
                if request.header("If-None-Match") == pageWalkSteadyETag {
                    return .respond(status: 304, headers: [("ETag", pageWalkSteadyETag)], body: Data())
                }
                return .respond(
                    status: 200, headers: [("Content-Type", "application/json"), ("ETag", pageWalkSteadyETag)],
                    body: Data(#"{"version":0}"#.utf8))
            }
            guard let version = state.nextPageWalkVersion(request.path) else {
                return .respond(status: 404, headers: [], body: Data())
            }
            return .respond(
                status: 200, headers: [("Content-Type", "application/json"), ("ETag", "\"pw-\(version)\"")],
                body: Data(#"{"version":\#(version)}"#.utf8))
        }
        let segments = request.path.split(separator: "/").map(String.init)
        // write-redirect-not-followed: every write here is answered with a
        // same-origin redirect to /write-redirect/landed, which answers
        // anything (so a followed hop succeeds, and is counted there).
        if request.path == "/write-redirect/put" || request.path == "/\(writeRedirectAccount)/projects/\(writeRedirectAccount).json" {
            return .respond(status: 302, headers: [("Location", "/write-redirect/landed"), ("X-Request-Id", "req-302")], body: Data())
        }
        if request.path == "/write-redirect/post" {
            return .respond(status: 307, headers: [("Location", "/write-redirect/landed"), ("X-Request-Id", "req-307")], body: Data())
        }
        if request.path == "/write-redirect/landed" {
            return .respond(status: 200, headers: [("Content-Type", "application/json")], body: Data(storedBody.utf8))
        }
        // redirected-read-whole: a download's hop 1, answered with a
        // long-lived 302 and no body, to the file on the same origin.
        if request.path == downloadPath {
            return .respond(
                status: 302,
                headers: [("Location", downloadFilePath), ("Cache-Control", "max-age=31536000")],
                body: Data())
        }
        if request.target == downloadFilePath {
            return .respond(
                status: 200,
                headers: [("Content-Type", "application/octet-stream"), ("Cache-Control", "max-age=31536000"), ("ETag", #""vfile""#)],
                body: downloadFile)
        }
        if segments.first == "echo" {
            return .respond(
                status: 201,
                headers: [("X-Echo-Header", "echoed"), ("Content-Type", "application/octet-stream")],
                body: Data([0, 1, 2, 0x7F, 0x80, 0xFE, 0xFF]))
        }
        if segments.first == "status", segments.count == 2, let status = Int(segments[1]) {
            return statusReply(status)
        }
        if segments.first == "once" {
            return .respond(status: 503, headers: [("Retry-After", "1")], body: Data(#"{"error":"unavailable"}"#.utf8))
        }
        if segments.first == "upload" {
            let ok = request.body == streamPayload
            return .respond(
                status: 200, headers: [("Content-Type", "text/plain")],
                body: Data("\(ok ? "whole" : "corrupt") \(request.body.count)".utf8))
        }
        if segments.first == "hold" || segments.first == "7777" {
            return .hold(seconds: holdSeconds)
        }
        // The revalidation reads, and the probe's: 200 with an ETag, or 304
        // to a request carrying that ETag as If-None-Match.
        if segments.count == 3, segments[1] == "projects" {
            // read-your-writes: the update earns a token; the read is
            // answered stale, and must not be stored.
            if ["\(freshAfterProjectId)", "\(freshAfterProjectId).json"].contains(segments[2]) {
                if request.method == "PUT" {
                    return .respond(
                        status: 200,
                        headers: [("Content-Type", "application/json"), ("Fresh-After", freshAfterToken)],
                        body: Data(freshAfterBody.utf8))
                }
                return .respond(
                    status: 200,
                    headers: [
                        ("Content-Type", "application/json"), ("ETag", freshAfterETag),
                        ("Freshness", "stale"), ("Cache-Control", "private, no-store"),
                    ],
                    body: Data(freshAfterBody.utf8))
            }
            // error-keeps-stored: once the suite says so, every read of the
            // stored resource that reaches the server is a 5xx, conditional
            // or not.
            if ["\(storedProjectId)", "\(storedProjectId).json"].contains(segments[2]), let status = state.failingStatus {
                return statusReply(status)
            }
            for (id, etag, body) in [
                (revalidationProjectId, revalidationETag, revalidationBody),
                (probeProjectId, probeETag, probeBody),
                (storedProjectId, storedETag, storedBody),
            ] where ["\(id)", "\(id).json"].contains(segments[2]) {
                if request.header("If-None-Match") == etag {
                    return .respond(status: 304, headers: [("ETag", etag)], body: Data())
                }
                var headers = [("Content-Type", "application/json"), ("ETag", etag)]
                // Fresh for an hour, so a cache that serves only-if-cached
                // from fresh entries alone holds it through the 5xx.
                if id == storedProjectId { headers.append(("Cache-Control", "max-age=3600")) }
                return .respond(status: 200, headers: headers, body: Data(body.utf8))
            }
        }
        // A client call: /{account}/projects.json, the account naming the status.
        if segments.count == 2, segments[1] == "projects.json", let account = Int(segments[0]) {
            if passThroughStatuses.contains(account) { return statusReply(account) }
            return .respond(status: 200, headers: [("Content-Type", "application/json")], body: Data("[]".utf8))
        }
        return .respond(status: 404, headers: [], body: Data())
    }

    static let pageWalkSteadyETag = #""pw-steady""#

    /// The URLs late-304 reads: one outside any walk, one as a begun walk's page.
    static let late304PlainPath = "/late-304/plain.json"
    static let late304WalkPath = "/late-304/walk.json"
    /// How long late-304 waits for a read to reach the server or come back
    /// before it stops waiting.
    static let late304Wait: Double = 5

    static func late304ETag(_ version: Int) -> String { "\"late-304-\(version)\"" }

    /// The URL fresh-after-store reads: no other case reads it.
    static let freshAfterStorePath = "/fresh-after-store/resource.json"
    /// The token fresh-after-store's reads carry, and its step-4 200 answers with.
    static let freshAfterStoreToken = "v1.conformance-fas"
    static func freshAfterStoreETag(_ version: Int) -> String { "\"fresh-after-store-\(version)\"" }
    static let revalidationProjectId = 7
    static let revalidationETag = #""v1""#
    static let revalidationName = "Revalidated"
    static let revalidationBody = """
        {"id": 7, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "Revalidated", \
        "url": "https://3.basecampapi.com/1/projects/7.json", \
        "app_url": "https://3.basecamp.com/1/projects/7", "people": {"team": {"count": 0, "sample": []}}}
        """

    /// The second resource, which the revalidation case executes directly
    /// to check a response's `notModified`.
    static let probeProjectId = 8
    static let probeETag = #""v8""#
    static let probeBody = """
        {"id": 8, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "Probed", \
        "url": "https://3.basecampapi.com/1/projects/8.json", \
        "app_url": "https://3.basecamp.com/1/projects/8", "people": {"team": {"count": 0, "sample": []}}}
        """

    /// The resource error-keeps-stored reads: 200 with an ETag until the
    /// suite turns its failure on.
    static let storedProjectId = 9
    static let storedETag = #""v9""#
    static let storedName = "Stored"
    static let storedBody = """
        {"id": 9, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "Stored", \
        "url": "https://3.basecampapi.com/1/projects/9.json", \
        "app_url": "https://3.basecamp.com/1/projects/9", "people": {"team": {"count": 0, "sample": []}}}
        """

    /// The project read-your-writes updates then reads: no other case reads
    /// it, so nothing is stored for it before the case runs.
    static let freshAfterProjectId = 10
    static let freshAfterToken = "v1.conformance-ryw"
    static let freshAfterETag = #""v10""#
    static let freshAfterName = "Fresh After"
    static let freshAfterBody = """
        {"id": 10, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "Fresh After", \
        "url": "https://3.basecampapi.com/1/projects/10.json", \
        "app_url": "https://3.basecamp.com/1/projects/10", "people": {"team": {"count": 0, "sample": []}}}
        """

    /// The 5xx statuses error-keeps-stored answers a revalidation with.
    static let failingStatuses = [503, 500]

    /// The account (and project id) of write-redirect-not-followed's client
    /// call, a project update answered 302.
    static let writeRedirectAccount = 302

    static let downloadPath = "/download/hop1"
    /// The file's URL carries a query, as a signed storage URL does; the
    /// file is served only with it, so a redirect stored without its query
    /// leads nowhere.
    static let downloadFilePath = "/download/file?sig=conformance"
    /// The file the download's redirect leads to: never empty, so an empty
    /// body is never the file.
    static let downloadFile = Data("conformance download file".utf8)

    static func statusReply(_ status: Int) -> LoopbackServer.Reply {
        var headers: [(String, String)] = [("X-Request-Id", "req-\(status)")]
        if status == 429 || status == 503 { headers.append(("Retry-After", "1")) }
        if status == 304 { return .respond(status: 304, headers: headers, body: Data()) }
        headers.append(("Content-Type", "application/json"))
        return .respond(status: status, headers: headers, body: Data(#"{"error":"status \#(status)"}"#.utf8))
    }
}

/// The outcome of `ExecutorConformance/run(_:)`.
public struct ExecutorConformanceReport: Sendable, CustomStringConvertible {
    /// One case's outcome.
    public struct Case: Sendable {
        /// The case's name (`ExecutorConformance/caseNames`).
        public let name: String
        /// Why it failed; empty when it passed.
        public let failures: [String]
        /// True when the case passed.
        public var passed: Bool { failures.isEmpty }

        public init(name: String, failures: [String]) {
            self.name = name
            self.failures = failures
        }
    }

    /// Every case, in the order it ran.
    public let cases: [Case]

    /// True when every case passed.
    public var passed: Bool { !cases.isEmpty && cases.allSatisfy(\.passed) }

    /// The named case, if it ran.
    public subscript(name: String) -> Case? { cases.first { $0.name == name } }

    public init(cases: [Case]) {
        self.cases = cases
    }

    public var description: String {
        cases.map { c in
            c.passed ? "PASS \(c.name)" : "FAIL \(c.name)\n" + c.failures.map { "  - \($0)" }.joined(separator: "\n")
        }.joined(separator: "\n")
    }
}

// MARK: - Cases

/// What the suite's server answers that changes as a case runs.
final class ServerState: @unchecked Sendable {
    private let lock = NSLock()
    private var failing: Int?
    private var versions: [String: Int] = [:]
    private var gone: Set<String> = []
    private var lateVersion = 1
    private var lateArmed: String?
    private var lateHeld: [String] = []
    private var lateReached: [String] = []
    private var fasVersion = 1
    private var fasClaims = false
    private var fasValidators: [String?] = []

    /// The next version of a page-walk resource, or nil once it is gone.
    func nextPageWalkVersion(_ path: String) -> Int? {
        lock.withLock {
            if gone.contains(path) { return nil }
            versions[path, default: 0] += 1
            return versions[path]
        }
    }

    /// Makes a page-walk resource answer 404 from now on.
    func markGone(_ path: String) {
        lock.withLock { _ = gone.insert(path) }
    }

    /// The version late-304's resources answer with.
    var late304Version: Int {
        get { lock.withLock { lateVersion } }
        set { lock.withLock { lateVersion = newValue } }
    }

    /// Holds the next request for `path` that carries version 1's ETag.
    func armLate304(_ path: String) {
        lock.withLock { lateArmed = path }
    }

    func disarmLate304() {
        lock.withLock { lateArmed = nil }
    }

    /// Whether to hold this request for `path`: true once per arming, and
    /// recorded.
    func late304Holds(_ path: String) -> Bool {
        lock.withLock {
            guard lateArmed == path else { return false }
            lateArmed = nil
            lateHeld.append(path)
            return true
        }
    }

    /// The late-304 paths whose read A the server held, in order.
    var late304Held: [String] { lock.withLock { lateHeld } }

    /// The paths whose held 304 was released after a newer version was
    /// stored: the halves that reached the late 304, in order.
    var late304Reached: [String] { lock.withLock { lateReached } }

    func recordLate304Reached(_ path: String) {
        lock.withLock { lateReached.append(path) }
    }

    /// The version fresh-after-store's resource answers with.
    var freshAfterStoreVersion: Int {
        get { lock.withLock { fasVersion } }
        set { lock.withLock { fasVersion = newValue } }
    }

    /// The `If-None-Match` (or nil) each fresh-after-store read carrying
    /// `Fresh-After` reached the server with, in order.
    var freshAfterStoreValidators: [String?] { lock.withLock { fasValidators } }

    func recordFreshAfterStoreValidator(_ value: String?) {
        lock.withLock { fasValidators.append(value) }
    }

    /// Makes the next 200 fresh-after-store's resource answers carry
    /// `Freshness: fresh` and a `Fresh-After` token.
    func armFreshAfterStoreClaims() {
        lock.withLock { fasClaims = true }
    }

    /// Whether this 200 carries the claims: true once per arming.
    func takeFreshAfterStoreClaims() -> Bool {
        lock.withLock {
            defer { fasClaims = false }
            return fasClaims
        }
    }

    /// The status every read of error-keeps-stored's resource is answered
    /// with, or nil while it answers 200.
    var failingStatus: Int? {
        get { lock.withLock { failing } }
        set { lock.withLock { failing = newValue } }
    }
}

/// Counts `execute` calls on the way to the executor under test.
private final class CountingExecutor: RequestExecutor, @unchecked Sendable {
    let inner: any RequestExecutor
    private let lock = NSLock()
    private var calls = 0

    init(_ inner: any RequestExecutor) { self.inner = inner }

    var count: Int { lock.withLock { calls } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        lock.withLock { calls += 1 }
        return try await inner.execute(request)
    }
}

/// Keeps the body of the last response the executor it wraps returned, so
/// error-keeps-stored compares a cache-only hit with the stored body byte
/// for byte, not only by the name it decodes to.
final class BodyRecorder: RequestExecutor, @unchecked Sendable {
    let inner: any RequestExecutor
    private let lock = NSLock()
    private var body: Data?

    init(_ inner: any RequestExecutor) { self.inner = inner }

    var last: Data? { lock.withLock { body } }
    func reset() { lock.withLock { body = nil } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        lock.withLock { body = response.body }
        return response
    }
}

private final class ProgressLog: @unchecked Sendable {
    private let lock = NSLock()
    private var reports: [(Int64, Int64?)] = []
    func record(_ sent: Int64, _ total: Int64?) { lock.withLock { reports.append((sent, total)) } }
    var all: [(Int64, Int64?)] { lock.withLock { reports } }
}

private struct Suite {
    let server: LoopbackServer
    let executor: any RequestExecutor
    let state: ServerState

    static let userAgent = "basecamp-executor-conformance/1"

    func operation(_ name: String, mutation: Bool = false) -> OperationInfo {
        OperationInfo(service: "Conformance", operation: name, resourceType: "conformance", isMutation: mutation)
    }

    func client(_ executor: any RequestExecutor) throws -> BasecampClient {
        try BasecampClient(
            executor: executor, userAgent: Self.userAgent,
            config: BasecampConfig(baseURL: server.baseURL, enableRetry: true))
    }

    func header(_ response: ExecutorResponse, _ name: String) -> String? {
        response.headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
    }

    // sends-as-given

    func sendsAsGiven() async -> [String] {
        var failures: [String] = []
        let target = "/echo/path?alpha=1&beta=two%20words"
        let body = Data(#"{"name":"conformance","n":1}"#.utf8)
        let headers = [
            "User-Agent": Self.userAgent,
            "Accept": "application/json",
            "Content-Type": "application/json",
            "X-Conformance-Caller": "caller-value-1",
        ]
        let request = ExecutorRequest(
            operation: operation("SendsAsGiven", mutation: true), method: "POST", url: server.url(target),
            headers: headers, body: .data(body, contentType: "application/json"), idempotent: false)
        let response: ExecutorResponse
        do {
            response = try await executor.execute(request)
        } catch {
            return ["execute threw \(error)"]
        }
        guard let seen = server.requests.last(where: { $0.path == "/echo/path" }) else {
            return ["the server never received the request"]
        }
        if seen.method != "POST" { failures.append("method: sent POST, server saw \(seen.method)") }
        if seen.target != target { failures.append("URL: sent \(target), server saw \(seen.target)") }
        // User-Agent is the one header the executor may replace with the
        // app's own (ideally with the SDK's token appended); every other one
        // arrives as sent.
        for (name, value) in headers where name != "User-Agent" && seen.header(name) != value {
            failures.append("header \(name): sent \(value), server saw \(seen.header(name) ?? "nothing")")
        }
        // The request's headers are the complete set: the executor sets each
        // one, never appends to what its own stack adds (SPEC §13 "Headers are
        // the complete set"). URLSession joins an appended value into one
        // comma-separated line, so a comma outside a comment counts as a
        // second value: User-Agent's grammar has none.
        for name in ["User-Agent", "Accept", "Content-Type"] {
            let lines = seen.headers.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
            if lines.count != 1 {
                failures.append("header \(name) arrived \(lines.count) times, not once")
            } else if name == "User-Agent", Self.isJoinedList(lines[0].value) {
                failures.append("header User-Agent arrived as a joined list (\(lines[0].value)): appended, not set")
            }
        }
        if seen.body != body { failures.append("body: sent \(body.count) bytes, server saw \(seen.body.count) different bytes") }
        if response.status != 201 { failures.append("status: server answered 201, executor returned \(response.status)") }
        if header(response, "X-Echo-Header") != "echoed" {
            failures.append("response header X-Echo-Header missing or changed: \(header(response, "X-Echo-Header") ?? "nothing")")
        }
        if response.body != Data([0, 1, 2, 0x7F, 0x80, 0xFE, 0xFF]) {
            failures.append("response body changed: \(Array(response.body))")
        }
        return failures
    }

    // statuses-pass-through

    func statusesPassThrough() async -> [String] {
        var failures: [String] = []
        for status in ExecutorConformance.passThroughStatuses {
            let request = ExecutorRequest(
                operation: operation("Status\(status)"), method: "GET", url: server.url("/status/\(status)"),
                headers: ["User-Agent": Self.userAgent, "Accept": "application/json"], idempotent: true)
            do {
                let response = try await executor.execute(request)
                if response.status != status {
                    failures.append("\(status): executor returned \(response.status)")
                }
                if status == 429, header(response, "Retry-After") != "1" {
                    failures.append("429: Retry-After did not come back")
                }
            } catch {
                failures.append("\(status): executor threw \(error) instead of returning the response")
            }
        }
        let client: BasecampClient
        do { client = try self.client(executor) } catch { return failures + ["client construction threw \(error)"] }
        let expected: [Int: String] = [
            304: "api_error", 401: "auth_required", 403: "forbidden", 404: "not_found",
            422: "validation", 429: "rate_limit", 500: "api_error", 503: "api_error",
        ]
        for status in ExecutorConformance.passThroughStatuses {
            do {
                _ = try await client.forAccount(String(status)).projects.list()
                failures.append("client \(status): the call succeeded")
            } catch let error as BasecampError {
                let code = conformanceCode(error)
                if code != expected[status] { failures.append("client \(status): mapped to \(code), not \(expected[status]!)") }
                if error.httpStatusCode != status {
                    failures.append("client \(status): httpStatus \(error.httpStatusCode.map(String.init) ?? "nil")")
                }
                if status == 429, error.retryAfterSeconds != 1 {
                    failures.append("client 429: retryAfter \(error.retryAfterSeconds.map(String.init) ?? "nil"), not 1")
                }
                if status != 304, error.requestId != "req-\(status)" {
                    failures.append("client \(status): requestId \(error.requestId ?? "nil")")
                }
            } catch {
                failures.append("client \(status): threw \(error), not a BasecampError")
            }
        }
        return failures
    }

    // revalidation

    /// Two reads of one resource. The server answers 200 with an ETag, and
    /// 304 to a request carrying it. An executor that sends no validators gets
    /// two 200s; one that sends them must resolve the 304 from its own cache.
    /// A raw 304 handed back is `api_error` (statuses-pass-through) and fails.
    ///
    /// Then two executes of a second resource, directly: a response carrying
    /// `notModified` fails unless the server received a request during that
    /// execute, the last of them carried the resource's ETag as
    /// If-None-Match (so it was answered 304), and the response is the 200
    /// with the stored body. The flag is never required.
    func revalidation() async -> [String] {
        var failures: [String] = []
        let client: BasecampClient
        do { client = try self.client(executor) } catch { return ["client construction threw \(error)"] }
        let projects = client.forAccount("1").projects
        for read in 1...2 {
            do {
                let project = try await projects.get(projectId: ExecutorConformance.revalidationProjectId)
                if project.name != ExecutorConformance.revalidationName {
                    failures.append("read \(read): body came back as \(project.name)")
                }
            } catch let error as BasecampError {
                failures.append("read \(read): \(conformanceCode(error)) (HTTP \(error.httpStatusCode.map(String.init) ?? "none")); an executor that sends If-None-Match must answer the 304 from its stored 200")
            } catch {
                failures.append("read \(read): threw \(error)")
            }
        }
        let path = "/1/projects/\(ExecutorConformance.probeProjectId).json"
        let request = ExecutorRequest(
            operation: operation("GetProject"), method: "GET", url: server.url(path),
            headers: ["User-Agent": Self.userAgent, "Accept": "application/json"], idempotent: true)
        for probe in 1...2 {
            let before = server.count(path: path)
            let response: ExecutorResponse
            do {
                response = try await executor.execute(request)
            } catch {
                failures.append("probe \(probe): execute threw \(error)")
                continue
            }
            guard response.notModified else { continue }
            let sent = server.requests.filter { $0.path == path }.dropFirst(before)
            if sent.isEmpty {
                failures.append("probe \(probe): notModified set, but the server received no request during that execute; a response the cache served without asking the origin is not a revalidation")
            } else if sent.last?.header("If-None-Match") != ExecutorConformance.probeETag {
                failures.append("probe \(probe): notModified set, but the last request carried If-None-Match \(sent.last?.header("If-None-Match") ?? "none"), not the resource's ETag, so the origin did not answer it 304")
            }
            if response.status != 200 || response.body != Data(ExecutorConformance.probeBody.utf8) {
                failures.append("probe \(probe): notModified set on HTTP \(response.status) without the stored body; a revalidation returns the stored 200")
            }
        }
        return failures
    }

    // non-idempotent-once

    func nonIdempotentOnce() async -> [String] {
        var failures: [String] = []
        let request = ExecutorRequest(
            operation: operation("CreateOnce", mutation: true), method: "POST", url: server.url("/once"),
            headers: ["User-Agent": Self.userAgent, "Accept": "application/json", "Content-Type": "application/json"],
            body: .data(Data("{}".utf8), contentType: "application/json"), idempotent: false)
        do {
            let response = try await executor.execute(request)
            if response.status != 503 { failures.append("executor returned \(response.status), not the 503") }
        } catch {
            failures.append("executor threw \(error) instead of returning the 503")
        }
        let hits = server.count(path: "/once")
        if hits != 1 { failures.append("a non-idempotent request answered 503 reached the server \(hits) times, not once") }

        let counting = CountingExecutor(executor)
        do {
            let client = try self.client(counting)
            do {
                _ = try await client.forAccount("503").projects.list()
                failures.append("a client's idempotent call answered 503 succeeded")
            } catch let error as BasecampError {
                if conformanceCode(error) != "api_error" || error.httpStatusCode != 503 {
                    failures.append("a client's idempotent call answered 503 surfaced as \(conformanceCode(error)) (HTTP \(error.httpStatusCode.map(String.init) ?? "nil")), not api_error 503")
                }
            } catch {
                failures.append("a client's idempotent call answered 503 threw \(error), not api_error 503")
            }
            if counting.count != 1 {
                failures.append("a client made \(counting.count) executes for one idempotent call answered 503, not 1")
            }
        } catch {
            failures.append("client construction threw \(error)")
        }
        return failures
    }

    // write-redirect-not-followed

    /// A write answered by a same-origin redirect, direct (a PUT answered
    /// 302, a POST answered 307) and through a client (a project update
    /// answered 302). The executor returns the 3xx (or throws the SDK's own
    /// `api_error` carrying it, a wrapped default executor's verdict) and
    /// sends nothing to its Location (SPEC §13 "Request Executor" rule 4, "Redirect Handling"): a
    /// followed write is a different write (bc3 302s a recurring entry's PUT
    /// to its occurrence) or a bodiless GET whose 200 reads as the write's
    /// success. Any request at the Location counts, whatever its method.
    func writeRedirectNotFollowed() async -> [String] {
        var failures: [String] = []
        let landed = "/write-redirect/landed"
        for (method, path, status) in [("PUT", "/write-redirect/put", 302), ("POST", "/write-redirect/post", 307)] {
            let before = server.count(path: landed)
            let request = ExecutorRequest(
                operation: operation("Redirected\(method)", mutation: true), method: method, url: server.url(path),
                headers: ["User-Agent": Self.userAgent, "Accept": "application/json", "Content-Type": "application/json"],
                body: .data(Data(#"{"name":"redirected"}"#.utf8), contentType: "application/json"),
                idempotent: method == "PUT")
            do {
                let response = try await executor.execute(request)
                if response.status != status {
                    failures.append("\(method) answered \(status): executor returned \(response.status), not the \(status)")
                }
            } catch let error as BasecampError where conformanceCode(error) == "api_error" && error.httpStatusCode == status {
                // The SDK's own verdict on an unfollowed write redirect (a
                // wrapped default executor's; TypeScript's and Kotlin's reject rather
                // than resolves), which a client surfaces as it is.
            } catch {
                failures.append("\(method) answered \(status): executor threw \(error) instead of returning the \(status)")
            }
            let sent = server.count(path: path)
            if sent != 1 { failures.append("\(method) answered \(status) reached the server \(sent) times, not once") }
            let followed = server.count(path: landed) - before
            if followed != 0 {
                failures.append("\(method) answered \(status) was followed: \(followed) request(s) reached its Location; a write's redirect is returned, never followed")
            }
        }

        let counting = CountingExecutor(executor)
        do {
            let client = try self.client(counting)
            let account = ExecutorConformance.writeRedirectAccount
            let path = "/\(account)/projects/\(account).json"
            let before = server.count(path: landed)
            do {
                _ = try await client.forAccount(String(account)).projects.update(
                    projectId: account, req: UpdateProjectRequest(name: "redirected"))
                failures.append("client: a project update answered 302 succeeded")
            } catch let error as BasecampError {
                if conformanceCode(error) != "api_error" || error.httpStatusCode != 302 {
                    failures.append("client: a project update answered 302 surfaced as \(conformanceCode(error)) (HTTP \(error.httpStatusCode.map(String.init) ?? "nil")), not api_error 302")
                }
            } catch {
                failures.append("client: a project update answered 302 threw \(error), not api_error 302")
            }
            if counting.count != 1 { failures.append("client: \(counting.count) executes for one update, not 1") }
            let sent = server.count(path: path)
            if sent != 1 { failures.append("client: the update reached the server \(sent) times, not once") }
            let followed = server.count(path: landed) - before
            if followed != 0 {
                failures.append("client: the update's 302 was followed: \(followed) request(s) reached its Location")
            }
        } catch {
            failures.append("client construction threw \(error)")
        }
        return failures
    }

    // error-keeps-stored

    /// What a cache-only read through a client came back with: on a hit,
    /// the decoded name and the body bytes the executor returned for it.
    enum CachedRead {
        case hit(name: String, body: Data?)
        case miss
        case other(String)
    }

    func cachedRead(_ projects: ProjectsService, _ bodies: BodyRecorder) async -> CachedRead {
        bodies.reset()
        do {
            let project = try await projects.get(
                projectId: ExecutorConformance.storedProjectId,
                requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            return .hit(name: project.name, body: bodies.last)
        } catch let error as BasecampError where conformanceCode(error) == "cache_miss" {
            return .miss
        } catch let error as BasecampError {
            return .other("surfaced \(conformanceCode(error)) (HTTP \(error.httpStatusCode.map(String.init) ?? "none"))")
        } catch {
            return .other("threw \(error)")
        }
    }

    /// A read stored, then the same read revalidated and answered 503 (then
    /// 500), through a client, as `observe` reads: networkOnly to fetch,
    /// cacheOnly to read what is stored. The 5xx surfaces as `api_error` and
    /// leaves the stored copy alone (SPEC §13 "Request Executor" rule 3): an
    /// executor that answered the cache-only read before the 5xx answers it
    /// the same after, not with the error and not with a miss, and with the
    /// body the server sent, byte for byte. One that
    /// stores nothing (a cache-only miss after the first read) must still
    /// miss after the 5xx, not serve the error it stored.
    // MARK: page walks (SPEC §13 "Page walks")

    /// What a cache-only read of a page-walk resource got.
    private enum WalkRead: Equatable {
        case hit(version: Int?, tag: String?)
        case miss
        case other(String)
    }

    private func walkGET(_ path: String, _ policy: CachePolicy, _ walk: PageWalk? = nil) -> ExecutorRequest {
        var options = RequestOptions().with(CachePolicy.Key.self, policy)
        options[PageWalk.Key.self] = walk
        var headers = ["User-Agent": Self.userAgent, "Accept": "application/json"]
        if let directive = policy == .cacheOnly ? "only-if-cached" : policy == .networkOnly ? "no-cache" : nil {
            headers["Cache-Control"] = directive
        }
        return ExecutorRequest(
            operation: operation("PageWalk"), method: "GET", url: server.url(path), headers: headers,
            idempotent: true, requestOptions: options)
    }

    /// A networkOnly read, under `walk` if given; a failure is described.
    private func fetch(_ path: String, _ walk: PageWalk? = nil) async -> String? {
        do {
            let response = try await executor.execute(walkGET(path, .networkOnly, walk))
            return (200...299).contains(response.status) || response.status == 404
                ? nil : "the read of \(path) came back HTTP \(response.status)"
        } catch {
            return "the read of \(path) threw \(error)"
        }
    }

    private func cached(_ path: String, versionKey: String = "version") async -> WalkRead {
        do {
            let response = try await executor.execute(walkGET(path, .cacheOnly))
            if response.status == 504 { return .miss }
            guard (200...299).contains(response.status) else { return .other("came back HTTP \(response.status)") }
            let object = try? JSONSerialization.jsonObject(with: response.body) as? [String: Any]
            let tag = response.walkTag.flatMap { $0.isEmpty ? nil : $0 }
            return .hit(version: object?[versionKey] as? Int, tag: tag)
        } catch ExecutorError.cacheMiss {
            return .miss
        } catch {
            return .other("threw \(error)")
        }
    }

    func pageWalkTag() async -> [String] {
        // Fresh per run, as the SDK's are: a store may remember the ids it finished.
        let run = UUID().uuidString
        var failures: [String] = []
        let changing = "/page-walk/changing/tag"
        let steady = "/page-walk/steady/tag"
        if let failure = await fetch(changing, PageWalk(id: "conformance-a-\(run)", page: 1)) { return [failure] }
        switch await cached(changing) {
        case .miss, .hit(_, nil):
            // No store, or a store that keeps no tags: correct, and
            // observePages shows the first page alone from it.
            return []
        case .hit(_, let tag?) where tag != "conformance-a-\(run)/1":
            failures.append("a cache-only read of an entry walk conformance-a stored came back tagged \(tag), not conformance-a/1")
        case .other(let what):
            return ["the cache-only read \(what)"]
        case .hit:
            break
        }
        if let failure = await fetch(changing) { return failures + [failure] }
        if case .hit(_, let tag?) = await cached(changing) {
            failures.append("after a 200 to a request carrying no walk, the entry still came back tagged \(tag); a write outside a walk stores no tag")
        }
        if let failure = await fetch(steady, PageWalk(id: "conformance-a-\(run)", page: 1)) { return failures + [failure] }
        if let failure = await fetch(steady, PageWalk(id: "conformance-b-\(run)", page: 2)) { return failures + [failure] }
        switch await cached(steady) {
        case .hit(_, "conformance-b-\(run)/2"), .miss:
            break
        case .hit(_, let tag):
            failures.append("after walk conformance-b revalidated an unchanged entry, it came back tagged \(tag ?? "none"), not conformance-b/2: a 304 under a walk retags the entry though nothing else changed")
        case .other(let what):
            failures.append("the cache-only read after a revalidation \(what)")
        }
        return failures
    }

    func pageWalkStaging() async -> [String] {
        guard let staging = executor as? any PageWalkStaging else { return [] }
        let run = UUID().uuidString
        var failures: [String] = []
        let path = "/page-walk/changing/staging"
        if let failure = await fetch(path) { return [failure] }
        guard case .hit(let first?, _) = await cached(path) else {
            // Nothing stored, so nothing to hold.
            return []
        }
        // A tag is checked when one is returned: a store that stages but keeps
        // no tags is correct.
        func expect(_ version: Int, tag: String?, _ when: String) async {
            switch await cached(path) {
            case .hit(version, let got) where tag == nil || got == nil || got == tag:
                break
            case .hit(let got, let gotTag):
                failures.append("\(when): the cache-only read came back version \(got.map(String.init) ?? "?") tagged \(gotTag ?? "none"), not version \(version)\(tag.map { " tagged \($0)" } ?? "")")
            case .miss:
                failures.append("\(when): the cache-only read missed, not version \(version)")
            case .other(let what):
                failures.append("\(when): the cache-only read \(what)")
            }
        }
        await staging.beginWalk("conformance-held-\(run)")
        if let failure = await fetch(path, PageWalk(id: "conformance-held-\(run)", page: 1)) { return failures + [failure] }
        await expect(first, tag: nil, "while walk conformance-held was begun and unfinished")
        await staging.finishWalk("conformance-held-\(run)", commit: false)
        await expect(first, tag: nil, "after walk conformance-held was abandoned")

        await staging.beginWalk("conformance-commit-\(run)")
        if let failure = await fetch(path, PageWalk(id: "conformance-commit-\(run)", page: 1)) { return failures + [failure] }
        await staging.finishWalk("conformance-commit-\(run)", commit: true)
        await expect(first + 2, tag: "conformance-commit-\(run)/1", "after walk conformance-commit committed")

        await staging.beginWalk("conformance-earlier-\(run)")
        await staging.beginWalk("conformance-later-\(run)")
        if let failure = await fetch(path, PageWalk(id: "conformance-earlier-\(run)", page: 1)) { return failures + [failure] }
        if let failure = await fetch(path, PageWalk(id: "conformance-later-\(run)", page: 1)) { return failures + [failure] }
        await staging.finishWalk("conformance-later-\(run)", commit: true)
        await staging.finishWalk("conformance-earlier-\(run)", commit: true)
        await expect(first + 4, tag: "conformance-later-\(run)/1",
                     "after two overlapping walks committed in the opposite order to their begins (the later-begun one's list stands)")

        let gone = "/page-walk/changing/gone"
        if let failure = await fetch(gone) { return failures + [failure] }
        await staging.beginWalk("conformance-refused-\(run)")
        if let failure = await fetch(gone, PageWalk(id: "conformance-refused-\(run)", page: 1)) { return failures + [failure] }
        state.markGone(gone)
        if let failure = await fetch(gone) { return failures + [failure] }
        let removed = await cached(gone) == .miss
        await staging.finishWalk("conformance-refused-\(run)", commit: true)
        if removed, await cached(gone) != .miss {
            failures.append("a walk that stored an entry before a 404 removed it brought it back when it committed: a removal is never held, and drops that URL from every held walk")
        }
        return failures
    }

    // fresh-after-store

    /// What one of fresh-after-store's executes got: an answer (its status,
    /// the version its body names, and the freshness claims it carried), a
    /// miss, or a failure described.
    private enum FreshAfterStoreRead {
        case answered(status: Int, version: Int?, freshness: String?, freshAfter: String?)
        case miss
        case other(String)

        var describe: String {
            switch self {
            case .answered(let status, let version, _, _):
                "came back HTTP \(status) with version \(version.map(String.init) ?? "unknown")"
            case .miss: "missed"
            case .other(let what): what
            }
        }

        /// The freshness claims an answer carried, described, or nil.
        var claims: String? {
            guard case .answered(_, _, let freshness, let freshAfter) = self else { return nil }
            let carried = [freshness.map { "Freshness: \($0)" }, freshAfter.map { "Fresh-After: \($0)" }].compactMap { $0 }
            return carried.isEmpty ? nil : carried.joined(separator: ", ")
        }
    }

    /// One execute of fresh-after-store's URL under `policy`, carrying
    /// `Fresh-After` and the `Cache-Control` given; with the request the
    /// server received during it, if any.
    private func freshAfterStoreRead(
        _ policy: CachePolicy, freshAfter: Bool, cacheControl: String?
    ) async -> (FreshAfterStoreRead, LoopbackServer.Request?) {
        let path = ExecutorConformance.freshAfterStorePath
        var headers = ["User-Agent": Self.userAgent, "Accept": "application/json"]
        if let cacheControl { headers["Cache-Control"] = cacheControl }
        if freshAfter { headers["Fresh-After"] = ExecutorConformance.freshAfterStoreToken }
        let request = ExecutorRequest(
            operation: operation("FreshAfterStore"), method: "GET", url: server.url(path), headers: headers,
            idempotent: true, requestOptions: RequestOptions().with(CachePolicy.Key.self, policy))
        let before = server.requests.count
        let read: FreshAfterStoreRead
        do {
            let response = try await executor.execute(request)
            if response.status == 504 {
                read = .miss
            } else {
                let object = try? JSONSerialization.jsonObject(with: response.body) as? [String: Any]
                read = .answered(
                    status: response.status, version: object?["version"] as? Int,
                    freshness: header(response, "Freshness"), freshAfter: header(response, "Fresh-After"))
            }
        } catch ExecutorError.cacheMiss {
            read = .miss
        } catch {
            read = .other("threw \(error)")
        }
        let seen = server.requests.dropFirst(before).last { $0.path == path }
        return (read, seen)
    }

    /// SPEC §13 "Cache Policy and Reactive Reads", "Reads that carry
    /// `Fresh-After`": a GET carrying `Fresh-After` goes to the origin
    /// whatever the policy in its options says, still revalidates and is stored, and no store
    /// keeps `Freshness` or `Fresh-After` or carries a stored one into a
    /// 304's answer. Six direct executes of a URL no other case reads:
    /// (1) a plain GET stores version 1, fresh for an hour; (2) a networkOnly
    /// GET shows whether the executor sends validators; (3) a cacheOnly GET
    /// whether it has a store; (4) a default-policy GET carrying
    /// `Fresh-After` and `no-cache`, as the SDK sends it, must reach the
    /// server, revalidating version 1, and its 200 (version 2, `Freshness:
    /// fresh` and a token) be returned, both headers included; (5) a
    /// cacheOnly GET must answer version 2 with neither claim; (6) a GET
    /// carrying `Fresh-After` and `no-cache`, as the SDK sends it, must
    /// reach the server revalidating version 2, and its answer carry neither
    /// claim. An executor with no store passes by missing in (3) and (5).
    func freshAfterStore() async -> [String] {
        state.freshAfterStoreVersion = 1
        var failures: [String] = []
        func etag(_ version: Int) -> String { ExecutorConformance.freshAfterStoreETag(version) }

        // (1) Version 1, fresh for an hour.
        let (first, _) = await freshAfterStoreRead(.default, freshAfter: false, cacheControl: nil)
        guard case .answered(200...299, 1?, _, _) = first else {
            return ["step 1: a plain GET \(first.describe), not version 1"]
        }
        // (2) Whether the executor sends validators.
        let (second, secondSeen) = await freshAfterStoreRead(.networkOnly, freshAfter: false, cacheControl: "no-cache")
        guard case .answered(200...299, 1?, _, _) = second else {
            return ["step 2: a networkOnly GET \(second.describe), not version 1"]
        }
        let sendsValidators = secondSeen?.header("If-None-Match") == etag(1)
        // (3) Whether it has a store.
        let (third, _) = await freshAfterStoreRead(.cacheOnly, freshAfter: false, cacheControl: "only-if-cached")
        let hasStore: Bool
        switch third {
        case .miss: hasStore = false
        case .answered(200...299, 1?, _, _): hasStore = true
        default: return ["step 3: a cacheOnly GET \(third.describe), not version 1 or a miss"]
        }

        // (4) A default-policy GET carrying Fresh-After and no-cache: to the origin,
        // revalidated, and its 200 returned.
        state.freshAfterStoreVersion = 2
        state.armFreshAfterStoreClaims()
        let (fourth, fourthSeen) = await freshAfterStoreRead(.default, freshAfter: true, cacheControl: "no-cache")
        _ = state.takeFreshAfterStoreClaims()
        if let seen = fourthSeen {
            if sendsValidators, seen.header("If-None-Match") != etag(1) {
                failures.append("step 4: a GET carrying Fresh-After reached the server with If-None-Match \(seen.header("If-None-Match") ?? "none"), not version 1's ETag: the store stepped aside for it rather than revalidating")
            }
            if case .answered(200...299, 2?, let freshness, let freshAfter) = fourth {
                // The answer is that 200, both headers included: the client
                // captures the token and judges require from it.
                if freshness != "fresh" || freshAfter != ExecutorConformance.freshAfterStoreToken {
                    failures.append("step 4: the answer to a GET carrying Fresh-After carried \(fourth.claims ?? "no claims"), not the server's Freshness: fresh, Fresh-After: \(ExecutorConformance.freshAfterStoreToken): the executor returned the stored copy's headers, not the response's")
                }
            } else {
                failures.append("step 4: a GET carrying Fresh-After \(fourth.describe), not the server's 200 with version 2")
            }
        } else {
            failures.append("step 4: a GET carrying Fresh-After \(fourth.describe) without reaching the server: a store answered it from a copy that predates the write")
        }

        // (5) The store holds version 2, and no claim.
        if hasStore {
            let (fifth, _) = await freshAfterStoreRead(.cacheOnly, freshAfter: false, cacheControl: "only-if-cached")
            switch fifth {
            case .answered(200...299, 2?, _, _):
                if let claims = fifth.claims {
                    failures.append("step 5: the cache-only answer carried \(claims): a store keeps neither Freshness nor Fresh-After")
                }
            case .answered(200...299, 1?, _, _):
                failures.append("step 5: the cache-only read answered version 1: the store did not store the 200 to the GET carrying Fresh-After, and shows the state from before the write")
            default:
                failures.append("step 5: the cache-only read \(fifth.describe), not version 2")
            }
        }

        // (6) As the SDK sends it: Fresh-After and no-cache. A bare 304
        // answers a matching validator; the answer carries no claim.
        let (sixth, sixthSeen) = await freshAfterStoreRead(.default, freshAfter: true, cacheControl: "no-cache")
        if let seen = sixthSeen {
            if sendsValidators, seen.header("If-None-Match") != etag(2) {
                failures.append("step 6: a GET carrying Fresh-After and no-cache reached the server with If-None-Match \(seen.header("If-None-Match") ?? "none"), not version 2's ETag")
            }
        } else {
            failures.append("step 6: a GET carrying Fresh-After and no-cache \(sixth.describe) without reaching the server")
        }
        switch sixth {
        case .answered(200...299, 2?, _, _):
            if let claims = sixth.claims {
                failures.append("step 6: the answer to a bare 304 carried \(claims): a stored claim was carried into it")
            }
        default:
            failures.append("step 6: a GET carrying Fresh-After and no-cache \(sixth.describe), not version 2")
        }
        return failures
    }

    // late-304

    /// A 304 that arrives after a newer response was stored refreshes only
    /// the entry its own request validated (SPEC §13 "Page walks", §17 step
    /// 2): it never writes the older entry back over the newer one. Version 1
    /// is stored by a plain read; read A, a networkOnly read, goes out
    /// carrying `If-None-Match` for version 1, and the server holds
    /// it; meanwhile read B stores version 2 under another ETag; then A is
    /// answered with a bare 304. A cache-only read must still answer version
    /// 2. Run outside any walk, and, for an executor that stages walks, with
    /// A as a begun walk's page, checked again after that walk commits. An
    /// executor that stores nothing, sends no validator, or never lets B past
    /// the held A passes.
    func late304() async -> [String] {
        let plain = await late304Half("outside a walk", ExecutorConformance.late304PlainPath, staging: nil)
        guard plain.stores, let staging = executor as? any PageWalkStaging else { return plain.failures }
        let walked = await late304Half("a begun walk's page", ExecutorConformance.late304WalkPath, staging: staging)
        return plain.failures + walked.failures
    }

    /// One half of late-304 on `path`, with A as a begun walk's page when
    /// `staging` is given. `stores` is false when the executor stored nothing
    /// to overwrite, or the half failed before A's 304 could matter. The held reply is always released, and a walk
    /// begun and not committed is abandoned, before this returns: a walk is finished once for each `beginWalk`, and
    /// never when the half ended before beginning it (SPEC §13).
    private func late304Half(
        _ label: String, _ path: String, staging: (any PageWalkStaging)?
    ) async -> (stores: Bool, failures: [String]) {
        state.late304Version = 1
        defer {
            state.disarmLate304()
            server.release(path: path)
        }
        let walkID = staging == nil ? nil : "conformance-late-304-\(UUID().uuidString)"
        var walk = Late304Walk.notBegun
        let result = await late304Exchange(label, path, walkID: walkID, staging: staging, walk: &walk)
        if let staging, let walkID, walk == .begun { await staging.finishWalk(walkID, commit: false) }
        return result
    }

    /// How far late-304's walk got, so the half finishes it only if it began.
    enum Late304Walk { case notBegun, begun, committed }

    private func late304Exchange(
        _ label: String, _ path: String, walkID: String?, staging: (any PageWalkStaging)?, walk: inout Late304Walk
    ) async -> (stores: Bool, failures: [String]) {
        let wait = ExecutorConformance.late304Wait
        let executor = self.executor
        func read() async -> WalkRead { await cached(path, versionKey: "fetched") }
        func describe(_ got: WalkRead) -> String {
            switch got {
            case .hit(let version, _): "answered version \(version.map(String.init) ?? "unknown")"
            case .miss: "missed"
            case .other(let what): what
            }
        }
        // Version 1, stored by a plain read.
        do {
            _ = try await executor.execute(walkGET(path, .default))
        } catch {
            return (false, ["\(label): the first read threw \(error)"])
        }
        switch await read() {
        case .miss:
            return (false, [])  // it stores nothing: no store to overwrite
        case .other(let what):
            return (false, ["\(label): the cache-only read after the first read \(what)"])
        case .hit:
            break
        }
        if let staging, let walkID {
            await staging.beginWalk(walkID)
            walk = .begun
        }

        // A: the read whose 304 arrives late, sent networkOnly (as B is), so
        // a store with a fresh entry still puts its validator on the wire
        // rather than answering A itself.
        let aRequest = walkGET(path, .networkOnly, walkID.map { PageWalk(id: $0, page: 1) })
        let aDone = Latch()
        state.armLate304(path)
        let a = Task {
            defer { aDone.set() }
            return try await executor.execute(aRequest)
        }
        let deadline = Date().addingTimeInterval(wait)
        var held = false
        while Date() < deadline {
            held = state.late304Held.contains(path)
            if held || aDone.isSet { break }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        state.disarmLate304()
        // Seen again after disarming: a hold that landed after the last look.
        held = state.late304Held.contains(path)
        if !held {
            if aDone.isSet { return (true, []) }  // it sent no If-None-Match for version 1: nothing comes back late
            return (false, ["\(label): read A neither reached the server nor came back within \(Int(wait * 1000))ms"])
        }

        // B: version 2, under another ETag, stored while A's 304 is held.
        state.late304Version = 2
        let bRequest = walkGET(path, .networkOnly)
        let b = Task { try await executor.execute(bRequest) }
        guard await bounded(b, seconds: wait) != nil else {
            // B waits on A (one connection, or coalesced reads): no newer entry can land first.
            server.release(path: path)
            _ = await a.result
            _ = await b.result
            return (true, [])
        }
        guard case .hit(2?, _) = await read() else {
            // B's 200 was not stored: nothing newer for A's 304 to overwrite.
            server.release(path: path)
            _ = await a.result
            return (true, [])
        }

        if aDone.isSet {
            // A already ended (its own timeout, an error): nothing can come
            // back late to a read that is over.
            server.release(path: path)
            return (true, [])
        }
        state.recordLate304Reached(path)
        server.release(path: path)
        var failures: [String] = []
        switch await bounded(a, seconds: wait) {
        case nil:
            failures.append("\(label): read A, answered 304 after a newer 200 was stored, did not come back within \(Int(wait * 1000))ms")
        case .success(let response)? where !(200...299).contains(response.status):
            failures.append("\(label): read A, answered 304 after a newer 200 was stored, came back with \(response.status)")
        case .failure(let error)?:
            failures.append("\(label): read A, answered 304 after a newer 200 was stored, threw \(error)")
        case .success?:
            break
        }
        let after = await read()
        if case .hit(2?, _) = after {} else {
            failures.append("\(label): after a 304 for version 1 arrived late, the cache-only read \(describe(after)), not version 2")
        }
        if let staging, let walkID {
            walk = .committed
            await staging.finishWalk(walkID, commit: true)
            let afterCommit = await read()
            if case .hit(2?, _) = afterCommit {} else {
                failures.append("\(label): after the walk committed, the cache-only read \(describe(afterCommit)), not version 2")
            }
        }
        return (true, failures)
    }

    func errorKeepsStored() async -> [String] {
        var failures: [String] = []
        let client: BasecampClient
        let bodies = BodyRecorder(executor)
        do { client = try self.client(bodies) } catch { return ["client construction threw \(error)"] }
        let projects = client.forAccount("1").projects
        let id = ExecutorConformance.storedProjectId
        let stored = Data(ExecutorConformance.storedBody.utf8)
        let networkOnly = RequestOptions().with(CachePolicy.Key.self, .networkOnly)
        defer { state.failingStatus = nil }
        do {
            let project = try await projects.get(projectId: id, requestOptions: networkOnly)
            if project.name != ExecutorConformance.storedName { failures.append("the first read came back as \(project.name)") }
        } catch {
            return ["the first read failed: \(error)"]
        }
        let stores: Bool
        switch await cachedRead(projects, bodies) {
        case .hit(let name, let body):
            stores = true
            if name != ExecutorConformance.storedName {
                failures.append("the cache-only read after the first read came back as \(name)")
            } else if body != stored {
                failures.append("the cache-only read after the first read came back with \(body?.count ?? 0) bytes that are not the stored body")
            }
        case .miss:
            stores = false
        case .other(let what):
            return failures + ["the cache-only read after the first read \(what), not the stored copy or cache_miss"]
        }
        for status in ExecutorConformance.failingStatuses {
            state.failingStatus = status
            do {
                _ = try await projects.get(projectId: id, requestOptions: networkOnly)
                failures.append("\(status): the read answered \(status) succeeded")
            } catch let error as BasecampError {
                if conformanceCode(error) != "api_error" || error.httpStatusCode != status {
                    failures.append("\(status): the read surfaced \(conformanceCode(error)) (HTTP \(error.httpStatusCode.map(String.init) ?? "none")), not api_error \(status)")
                }
            } catch {
                failures.append("\(status): the read threw \(error), not api_error \(status)")
            }
            switch (await cachedRead(projects, bodies), stores) {
            case (.hit(let name, let body), true) where name == ExecutorConformance.storedName && body == stored:
                break
            case (.hit(let name, let body), true) where name == ExecutorConformance.storedName:
                failures.append("\(status): the cache-only read after it came back with \(body?.count ?? 0) bytes that are not the stored body")
            case (.hit(let name, _), _):
                failures.append("\(status): the cache-only read after it came back as \(name), not the stored copy")
            case (.miss, true):
                failures.append("\(status): the cache-only read after it missed: the \(status) removed the stored copy, which a 5xx leaves alone")
            case (.miss, false):
                break
            case (.other(let what), _):
                failures.append("\(status): the cache-only read after it \(what): the \(status) replaced the stored copy")
            }
        }
        return failures
    }

    // redirected-read-whole

    /// A download's hop 1 (SPEC §14) as the SDK sends it (a GET carrying
    /// only User-Agent, default policy), answered with a long-lived 302 and
    /// no body to a file on the same origin, executed three times, so an
    /// executor that stores the first answer serves the later ones from its
    /// store. Each answer is the redirect itself (the SDK reads its Location
    /// and fetches the file) or the file (the executor followed it). A 2xx
    /// with any other body is what the SDK hands the caller as the file: an
    /// executor that keeps the redirect's empty body under the download's
    /// URL as a 2xx serves an empty file.
    func redirectedReadWhole() async -> [String] {
        var failures: [String] = []
        let file = ExecutorConformance.downloadFile
        let request = ExecutorRequest(
            operation: OperationInfo(service: "Account", operation: "DownloadURL", resourceType: "download", isMutation: false),
            method: "GET", url: server.url(ExecutorConformance.downloadPath), headers: ["User-Agent": Self.userAgent],
            idempotent: true)
        for read in 1...3 {
            let label = "read \(read)"
            let response: ExecutorResponse
            do {
                response = try await executor.execute(request)
            } catch {
                failures.append("\(label): execute threw \(error)")
                continue
            }
            switch response.status {
            case 300...399:
                let location = header(response, "Location") ?? ""
                let resolved = URL(string: location, relativeTo: request.url)?.absoluteURL
                if response.status != 302 || resolved != server.url(ExecutorConformance.downloadFilePath) {
                    failures.append("\(label): returned \(response.status) with Location \(location.isEmpty ? "missing" : location), not the redirect the server sent")
                }
            case 200...299:
                if response.body != file {
                    failures.append("\(label): returned \(response.status) with \(response.body.count) bytes that are not the file; a redirect's empty body kept as a \(response.status) is handed to the caller as the file")
                }
            default:
                failures.append("\(label): returned \(response.status), not the redirect or the file")
            }
        }
        return failures
    }

    // cache-miss

    /// A cache-only read of a URL nothing has fetched, direct and through a
    /// client. An executor may answer it from its own store and send nothing;
    /// whatever does reach the server must carry only-if-cached, or the miss
    /// it reports answers some other request (one that dropped the directive
    /// and went to the origin for real).
    func cacheMiss() async -> [String] {
        var failures: [String] = []
        let options = RequestOptions().with(CachePolicy.Key.self, .cacheOnly)
        let request = ExecutorRequest(
            operation: operation("CacheOnly"), method: "GET", url: server.url("/cache/never-fetched"),
            headers: ["User-Agent": Self.userAgent, "Accept": "application/json", "Cache-Control": "only-if-cached"],
            idempotent: true, requestOptions: options)
        do {
            let response = try await executor.execute(request)
            if response.status != 504 { failures.append("a cache-only read of an unfetched URL returned \(response.status), not CacheMiss or 504") }
        } catch ExecutorError.cacheMiss {
            // The typed miss (SPEC §13): the only error that means "nothing
            // stored", whoever wrote the executor.
        } catch {
            failures.append("cache-only read threw \(error), not CacheMiss")
        }
        // A miss may cost at most the one request an executor makes to its
        // own cache layer; a second means it went to the origin for it.
        let direct = server.count(path: "/cache/never-fetched")
        if direct > 1 { failures.append("the cache-only read reached the server \(direct) times (at most 1)") }
        failures += arrivedWithoutOnlyIfCached(path: "/cache/never-fetched")
        do {
            let client = try self.client(executor)
            defer {
                let hits = server.count(path: "/200/projects.json")
                if hits > 1 { failures.append("client: the cache-only read reached the server \(hits) times (at most 1)") }
                failures += arrivedWithoutOnlyIfCached(path: "/200/projects.json").map { "client: \($0)" }
            }
            _ = try await client.forAccount("200").projects.list(requestOptions: options)
            failures.append("client: the cache-only read succeeded")
        } catch let error as BasecampError {
            if conformanceCode(error) != "cache_miss" { failures.append("client: surfaced \(conformanceCode(error)), not cache_miss") }
            if error.isRetryable { failures.append("client: cache_miss is retryable") }
        } catch {
            failures.append("client: threw \(error), not cache_miss")
        }
        return failures
    }

    /// One failure for each arrival at `path` whose Cache-Control lacks the
    /// only-if-cached directive (comma-separated, case-insensitive).
    func arrivedWithoutOnlyIfCached(path: String) -> [String] {
        server.requests.filter { $0.path == path }.compactMap { seen in
            let directives = (seen.combined("Cache-Control") ?? "").split(separator: ",")
            let carried = directives.contains {
                $0.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare("only-if-cached") == .orderedSame
            }
            return carried ? nil : "\(path) reached the server without only-if-cached"
        }
    }

    /// Whether a User-Agent value holds a comma outside a parenthesized
    /// comment, i.e. is two values joined.
    static func isJoinedList(_ value: String) -> Bool {
        var depth = 0
        for character in value {
            switch character {
            case "(": depth += 1
            case ")": depth = max(0, depth - 1)
            case "," where depth == 0: return true
            default: break
            }
        }
        return false
    }

    // streaming-body

    func streamingBody() async -> [String] {
        var failures: [String] = []
        let payload = ExecutorConformance.streamPayload
        let log = ProgressLog()
        let body = RequestBody.stream(
            contentType: "application/octet-stream", length: Int64(payload.count),
            onProgress: { sent, total in log.record(sent, total) },
            open: { InputStream(data: payload) })
        let request = ExecutorRequest(
            operation: operation("Upload", mutation: true), method: "POST", url: server.url("/upload"),
            headers: ["User-Agent": Self.userAgent, "Accept": "application/json", "Content-Type": "application/octet-stream"],
            body: body, idempotent: false)
        do {
            let response = try await executor.execute(request)
            let answer = String(decoding: response.body, as: UTF8.self)
            if response.status != 200 || answer != "whole \(payload.count)" {
                failures.append("the server got: \(response.status) \(answer) (expected whole \(payload.count))")
            }
        } catch {
            return ["execute threw \(error)"]
        }
        // The upload is not idempotent: a second send is a second upload.
        let uploads = server.count(path: "/upload")
        if uploads != 1 { failures.append("the body was sent \(uploads) times, not once") }
        // Progress is a declared capability: checked only when the executor
        // says it reports (SPEC §13 "Bodies").
        guard executor.supportsUploadProgress else { return failures }
        let reports = log.all
        if let last = reports.last {
            if last.0 != Int64(payload.count) { failures.append("last progress report: sent \(last.0) of \(payload.count)") }
        } else {
            failures.append("supportsUploadProgress is true but onProgress was never called")
        }
        return failures
    }

    // cancellation

    /// A call cancelled while the server holds its answer back, direct and
    /// through a client, must end promptly as cancellation and must abandon
    /// the exchange: the server sees the connection close while it still
    /// holds the reply, for every exchange the call sent. An executor that
    /// only stops waiting, leaving a send running, would keep a connection
    /// (and, for a mutation, its effect) alive behind a call the app believes
    /// is over.
    func cancellation() async -> [String] {
        var failures: [String] = []
        let request = ExecutorRequest(
            operation: operation("Hold"), method: "GET", url: server.url("/hold"),
            headers: ["User-Agent": Self.userAgent, "Accept": "application/json"], idempotent: true)
        let executor = self.executor
        let task = Task { try await executor.execute(request) }
        // Cancelling only means something once the request is on the wire: an
        // executor that never sent it could pass by throwing on cancel alone.
        guard await waitForRequest(path: "/hold", count: 1) else {
            task.cancel()
            _ = await bounded(task)
            server.release(path: "/hold")
            return ["the request never reached the server, so cancelling it tested nothing"]
        }
        task.cancel()
        switch await bounded(task) {
        case nil:
            failures.append("a cancelled execute did not end within \(Int(ExecutorConformance.cancellationBound)) seconds")
        case .success(let response)?:
            failures.append("a cancelled execute returned \(response.status)")
        case .failure(let error)?:
            if !isCancellation(error) { failures.append("a cancelled execute threw \(error), not cancellation") }
        }
        if await !waitForClose(path: "/hold") {
            failures.append("cancelling the execute left the request open at the server")
        }
        // Only after the verdict: lets a send the executor left running end.
        server.release(path: "/hold")

        do {
            let client = try self.client(executor)
            let call = Task { try await client.forAccount("7777").projects.list() }
            guard await waitForRequest(path: "/7777/projects.json", count: 1) else {
                call.cancel()
                _ = await bounded(call)
                server.release(path: "/7777/projects.json")
                failures.append("client: the request never reached the server, so cancelling it tested nothing")
                return failures
            }
            call.cancel()
            switch await bounded(call) {
            case nil:
                failures.append("client: a cancelled call did not end within \(Int(ExecutorConformance.cancellationBound)) seconds")
            case .success?:
                failures.append("client: a cancelled call succeeded")
            case .failure(let error)?:
                if !isCancellation(error) { failures.append("client: a cancelled call threw \(error), not cancellation") }
            }
            if await !waitForClose(path: "/7777/projects.json") {
                failures.append("client: cancelling the call left the request open at the server")
            }
            server.release(path: "/7777/projects.json")
        } catch {
            failures.append("client construction threw \(error)")
        }
        return failures
    }


    /// The task's result, or nil when it has not ended `seconds` (by default
    /// `cancellationBound`) after this is called: an executor that ignores cancellation
    /// fails the case rather than hanging the suite. The task itself is left
    /// to end on its own.
    func bounded<T: Sendable>(
        _ task: Task<T, any Error>, seconds: Double = ExecutorConformance.cancellationBound
    ) async -> Result<T, any Error>? {
        let once = ResumeOnce()
        return await withCheckedContinuation { (continuation: CheckedContinuation<Result<T, any Error>?, Never>) in
            Task {
                let result = await task.result
                if once.claim() { continuation.resume(returning: result) }
            }
            Task {
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                if once.claim() { continuation.resume(returning: nil) }
            }
        }
    }

    // errors-pass-through

    /// The SDK side of the seam, the version the app links (SPEC §13 "The
    /// executor's own errors are the app's"): a client on an executor that
    /// throws an error of a type only this suite knows surfaces that same
    /// instance, unwrapped. The suite supplies the throwing executor, so the
    /// app's executor is not called.
    func errorsPassThrough() async -> [String] {
        let thrown = SuiteError()
        let client: BasecampClient
        do { client = try self.client(Throwing(error: thrown)) } catch { return ["client construction threw \(error)"] }
        do {
            _ = try await client.forAccount("200").projects.list()
            return ["the call succeeded on an executor that throws"]
        } catch let error as SuiteError {
            return error === thrown ? [] : ["surfaced a different instance of the executor's error: a copy, not the error it threw"]
        } catch {
            return ["surfaced \(error), not the executor's own error"]
        }
    }

    // read-your-writes

    /// SPEC §13 "Read-Your-Writes Tokens", through a client: the update's
    /// `Fresh-After` reaches the client through the executor, the read
    /// carries it once as sent, and the stale answer is returned but never
    /// stored, so a cache-only read after it misses.
    func readYourWrites() async -> [String] {
        let id = ExecutorConformance.freshAfterProjectId
        let token = ExecutorConformance.freshAfterToken
        let client: BasecampClient
        do { client = try self.client(executor) } catch { return ["client construction threw \(error)"] }
        let projects = client.forAccount("1").projects
        let path = "/1/projects/\(id).json"
        var failures: [String] = []
        do {
            _ = try await projects.update(projectId: id, req: UpdateProjectRequest(name: "Fresh After"))
        } catch {
            return ["the update threw \(error)"]
        }
        let before = server.requests.count
        do {
            let project = try await projects.get(projectId: id)
            if project.name != ExecutorConformance.freshAfterName {
                failures.append("the stale read returned \"\(project.name)\", not the body the server sent")
            }
        } catch {
            return failures + ["the read threw \(error)"]
        }
        let reads = server.requests.dropFirst(before).filter { $0.method == "GET" && $0.path == path }
        if reads.count != 1 {
            failures.append("the read reached the server \(reads.count) times, not once")
        }
        if let read = reads.first {
            let sent = read.headers.filter { $0.name.caseInsensitiveCompare("Fresh-After") == .orderedSame }
            if sent.count != 1 || sent.first?.value != token {
                failures.append("the read carried Fresh-After \(sent.map { "\"\($0.value)\"" }), not \"\(token)\" exactly once: the executor dropped the update's header or did not send the read's as given")
            }
        }
        do {
            let cached = try await projects.get(
                projectId: id, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            failures.append("a cache-only read after the stale answer hit (\"\(cached.name)\"): the stale answer was stored")
        } catch let error as BasecampError where conformanceCode(error) == "cache_miss" {
        } catch let error as BasecampError {
            failures.append("the cache-only read surfaced \(conformanceCode(error)), not a miss")
        } catch {
            failures.append("the cache-only read threw \(error), not a miss")
        }
        return failures
    }

    /// Whether the server saw `count` requests for `path` within 3 seconds.
    func waitForRequest(path: String, count: Int) async -> Bool {
        let deadline = Date().addingTimeInterval(3)
        while server.count(path: path) < count, Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return server.count(path: path) >= count
    }

    /// Whether the server saw every held exchange that arrived for `path`
    /// closed by the client within `cancellationBound` seconds: one closed
    /// while another (a hedge, a resend) runs on is still a request left open.
    func waitForClose(path: String) async -> Bool {
        let deadline = Date().addingTimeInterval(ExecutorConformance.cancellationBound)
        while server.closedEarly(path: path) < server.count(path: path), Date() < deadline {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return server.closedEarly(path: path) >= server.count(path: path)
    }

    func isCancellation(_ error: any Error) -> Bool {
        if error is CancellationError { return true }
        if (error as? URLError)?.code == .cancelled { return true }
        return false
    }
}

/// SPEC §6's code for a `BasecampError`.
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

/// The suite's own error type: no app or SDK code can name it, so only the
/// instance the executor threw can match.
private final class SuiteError: Error, @unchecked Sendable {}

/// Throws `error` on every execute, sending nothing.
private struct Throwing: RequestExecutor {
    let error: SuiteError
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse { throw error }
}

/// A flag set once, from any thread.
private final class Latch: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}

/// Lets exactly one of two racers resume a continuation.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var claimed = false

    func claim() -> Bool {
        lock.withLock {
            if claimed { return false }
            claimed = true
            return true
        }
    }
}
