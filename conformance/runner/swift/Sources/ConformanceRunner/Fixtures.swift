import ConformanceSupport
import Foundation

/// Arbitrary JSON value that preserves 64-bit integer precision.
///
/// Fixture bodies carry IDs beyond 2^53 (integer-precision.json), so numbers
/// are decoded as `Int64` first and only fall back to `Double` when the value
/// is not an integer. Re-encoding an `.int` therefore round-trips the exact
/// digits to the wire.
indirect enum JSON: Codable, Equatable, Sendable {
    case null
    case bool(Bool)
    case int(Int64)
    case double(Double)
    case string(String)
    case array([JSON])
    case object([String: JSON])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let b = try? container.decode(Bool.self) {
            self = .bool(b)
        } else if let i = try? container.decode(Int64.self) {
            self = .int(i)
        } else if let d = try? container.decode(Double.self) {
            self = .double(d)
        } else if let s = try? container.decode(String.self) {
            self = .string(s)
        } else if let a = try? container.decode([JSON].self) {
            self = .array(a)
        } else if let o = try? container.decode([String: JSON].self) {
            self = .object(o)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Unsupported JSON value")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let b): try container.encode(b)
        case .int(let i): try container.encode(i)
        case .double(let d): try container.encode(d)
        case .string(let s): try container.encode(s)
        case .array(let a): try container.encode(a)
        case .object(let o): try container.encode(o)
        }
    }

    // MARK: - Accessors

    var intValue: Int64? {
        switch self {
        case .int(let i): i
        case .double(let d): d == d.rounded() ? Int64(exactly: d.rounded()) : nil
        default: nil
        }
    }

    var stringValue: String? {
        if case .string(let s) = self { return s }
        return nil
    }

    var boolValue: Bool? {
        if case .bool(let b) = self { return b }
        return nil
    }

    var arrayValue: [JSON]? {
        if case .array(let a) = self { return a }
        return nil
    }

    var objectValue: [String: JSON]? {
        if case .object(let o) = self { return o }
        return nil
    }

    /// A query parameter's text form for `requestQueryParam`: a string as
    /// itself, any other scalar as its JSON spelling.
    var queryText: String {
        if case .string(let s) = self { return s }
        return display
    }

    /// Display form used in failure messages.
    var display: String {
        switch self {
        case .null: "null"
        case .bool(let b): String(b)
        case .int(let i): String(i)
        case .double(let d): String(d)
        case .string(let s): "\"\(s)\""
        case .array, .object:
            (try? String(data: JSONEncoder().encode(self), encoding: .utf8) ?? "?") ?? "?"
        }
    }

    /// Serializes this value to JSON `Data`.
    func serialized() throws -> Data {
        // JSONEncoder refuses top-level fragments on older platforms; wrap and
        // slice is unnecessary on modern macOS — encode directly.
        try JSONEncoder().encode(self)
    }

    /// Parses raw data into a JSON value, or nil when not valid JSON.
    static func parse(_ data: Data) -> JSON? {
        try? JSONDecoder().decode(JSON.self, from: data)
    }

    /// Navigates a dot-separated key path through nested objects and arrays.
    ///
    /// A segment that names a key descends an object; one that reads as a
    /// non-negative integer indexes an array (`assignees.0.id`). That is the Go
    /// runner's `digPath` exactly, and it has to be: the fixtures are shared, and
    /// `recording_summary.json` pins a projection's first assignee that way.
    /// Anything the path cannot resolve stays nil, which the caller reports as a
    /// failed assertion rather than a silent pass.
    func navigate(_ path: String) -> JSON? {
        var current = self
        for key in path.split(separator: ".") {
            switch current {
            case .object(let members):
                guard let next = members[String(key)] else { return nil }
                current = next
            case .array(let elements):
                guard let index = Int(key), index >= 0, index < elements.count else { return nil }
                current = elements[index]
            default:
                return nil
            }
        }
        return current
    }
}

// MARK: - Fixture models

/// One conformance test case, matching conformance/tests.schema.json.
struct TestCase: Decodable {
    let name: String
    let operation: String
    private let method: String?
    private let path: String?
    let pathParams: [String: JSON]?
    let queryParams: [String: JSON]?
    let requestBody: [String: JSON]?
    /// The server-provided link a SPEC §24 link-sibling case acts on. A
    /// leading `{origin}` stands for the mock server's origin.
    let link: String?
    private let mockResponses: [MockResponse]?
    private let assertions: [Assertion]?
    private let tags: [String]?
    let configOverrides: ConfigOverrides?
    /// Per-call request options (SPEC §13 "Per-Call Request Options").
    let requestOptions: RequestOptionsFixture?
    private let mode: String?
    /// A literal continuation for a page sibling's first call (SPEC section 8,
    /// Single-Page Reads). Absent reads the first page.
    let continuation: String?
    /// How many more times a page-read case calls the sibling after its first
    /// call, each with the previous page's `next` passed through its string
    /// form. Absent means none.
    let followNext: Int?
    /// SPEC §19: calls made first, in order, on the same client, for what
    /// one call leaves on the client for the next (§13: the read-your-writes
    /// jar, the confirmed idempotency keys).
    let priorCalls: [PriorCall]?

    var fixtureMethod: String { method ?? "" }
    var fixturePath: String { path ?? "" }
    var responses: [MockResponse] { mockResponses ?? [] }
    var allAssertions: [Assertion] { assertions ?? [] }
    var allTags: [String] { tags ?? [] }
    /// Whether the fixture stated a queue at all. An EMPTY queue is a
    /// deliberate declaration (the HTTPS-enforcement case makes no request);
    /// an absent key is a malformed fixture, and collapsing the two lets one
    /// through as a test that exercises nothing.
    var declaresMockResponses: Bool { mockResponses != nil }
    /// Live tests are TS-only (canonical wire-capturer); other runners filter
    /// them out at load time. The rule itself lives in `ConformanceSupport` so
    /// the case census (#602) tests the predicate this run loop applies rather
    /// than a copy of it.
    var isMock: Bool { CaseCensus.isMockMode(mode) }
}

/// A case's `requestOptions`: `headers` become the call's caller headers and
/// `probe` rides as an opaque value under `ProbeKey`, which only the runner's
/// probe transport reads.
struct RequestOptionsFixture: Decodable {
    let headers: [String: String]?
    let probe: String?
    /// SPEC §13 "Read-Your-Writes Tokens": automatic, require or omit.
    let freshness: String?
}

/// One of a case's `priorCalls` (SPEC §19). Its result is not asserted; one
/// that fails fails the case as a fixture error.
struct PriorCall: Decodable {
    let operation: String
    let method: String?
    let path: String?
    let pathParams: [String: JSON]?
    let queryParams: [String: JSON]?
    let requestBody: [String: JSON]?
    let requestOptions: RequestOptionsFixture?
}

extension TestCase {
    /// A prior call as a case the dispatch table runs: its own operation,
    /// parameters, body and options, under the case's config.
    init(prior: PriorCall, of parent: TestCase) {
        name = "\(parent.name) (prior \(prior.operation))"
        operation = prior.operation
        method = prior.method
        path = prior.path
        pathParams = prior.pathParams
        queryParams = prior.queryParams
        requestBody = prior.requestBody
        link = nil
        mockResponses = nil
        assertions = nil
        tags = nil
        configOverrides = parent.configOverrides
        requestOptions = prior.requestOptions
        mode = nil
        continuation = nil
        followNext = nil
        priorCalls = nil
    }

    /// The prior calls as cases, in order.
    var priorCases: [TestCase] { (priorCalls ?? []).map { TestCase(prior: $0, of: self) } }
}

struct ConfigOverrides: Decodable {
    let baseUrl: String?
    let maxPages: Int?
    let maxItems: Int?
    /// Pins the list operation to a single page (SPEC section 8).
    let page: Int?
    /// Overrides the client-wide retry cap as a TOTAL attempt count (SPEC
    /// section 2). Swift exposes no numeric cap by design, so the runner maps
    /// this onto `enableRetry` — see Runner.swift.
    let maxRetries: Int?
    /// Hosts allowed plain HTTP (SPEC §9 "Development Hosts"), passed through
    /// `BasecampConfig.developmentHTTPHosts`.
    let developmentHttpHosts: [String]?
    /// Web origins links are taken on (SPEC §24), passed through
    /// `BasecampConfig.webOrigins`.
    let webOrigins: [String]?
    /// Turn on the SDK's ETag store (SPEC §17) for the case.
    let cacheEnabled: Bool?
}

struct MockResponse: Decodable, Sendable {
    let status: Int?
    /// Raw flag, kept rather than folded into `isNetworkError`: the schema pins
    /// the literal `true`, so `networkError: false` is not legal. Collapsing it
    /// to "not a network error" lets a `status` + `networkError: false` entry
    /// slip past the exactly-one-of backstop and be served as a plain success.
    let networkError: Bool?
    private let headers: [String: String]?
    let body: JSON?
    private let delay: Int?

    var isNetworkError: Bool { networkError == true }
    var allHeaders: [String: String] { headers ?? [:] }
    var delayMs: Int { delay ?? 0 }
}

struct Assertion: Decodable {
    let type: String
    /// An explicit `expected: null` is a real expectation (the field must be
    /// absent), distinct from an omitted key (the assertion is malformed). The
    /// synthesized `decodeIfPresent` collapses both to nil, which turns the
    /// former into "assertion missing expected value" — a false FAIL.
    let expected: JSON?
    private let min: Double?
    private let max: Double?
    private let path: String?
    /// Request index for per-request assertions (0-based; negative = from end).
    private let index: Int?
    /// `requestHeaderSame`'s second request.
    let otherIndex: Int?
    /// requestBodyRaw's encoding of `expected`: "utf8" (default) or "base64".
    let encoding: String?

    private enum CodingKeys: String, CodingKey {
        case type, expected, min, max, path, index, otherIndex, encoding
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)
        expected = container.contains(.expected)
            ? try container.decode(JSON.self, forKey: .expected)
            : nil
        min = try container.decodeIfPresent(Double.self, forKey: .min)
        max = try container.decodeIfPresent(Double.self, forKey: .max)
        path = try container.decodeIfPresent(String.self, forKey: .path)
        index = try container.decodeIfPresent(Int.self, forKey: .index)
        otherIndex = try container.decodeIfPresent(Int.self, forKey: .otherIndex)
        encoding = try container.decodeIfPresent(String.self, forKey: .encoding)
    }

    var maxValue: Double { max ?? 0 }
    var fieldPath: String { path ?? "" }
    var requestIndex: Int { index ?? 0 }
    /// Raw minimum for `delayBetweenRequests`. `checkDelayGaps` applies the
    /// default itself so no call site can gate the assertion away — a `min` of
    /// zero silently disabled the whole check in two other runners.
    var minDelayMs: Double? { min }
    /// Raw index for `delayBetweenRequests`, which must tell "gap 0" from
    /// "every gap". Distinct from `requestIndex`, whose 0 default is correct
    /// for the per-request assertions.
    var gapIndex: Int? { index }
}
