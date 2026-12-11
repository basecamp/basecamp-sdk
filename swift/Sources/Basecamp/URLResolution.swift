import Foundation
// Re-exported so `import BasecampURLResolution` alone names what this module's
// API is spelled in: AccountClient and BasecampError.
@_exported import BasecampSDKCore

// MARK: - URL Resolution (SPEC §25)
//
// resolveURL answers one question about a Basecamp URL from outside the
// program (a tapped deep link, a push notification's target, an app_url):
// which modeled read does it address? It is offline and never guesses. The
// paths it knows are the generated route table (Generated/ResourceRoutes.swift,
// emitted from spec/resource-routes.json); this file is only the matching
// algorithm, ported from the Go reference (go/pkg/basecamp/resolve.go). It
// sends nothing, reads nothing and calls no hook.
//
// The string is read as UTF-8 bytes as written: no URL or URLComponents parse
// repairs, decodes or normalizes it first (SPEC §25 step 1).

/// What a URL turned out to be (SPEC §25 "Result"). Every outcome is a value;
/// only a malformed `origins` argument to `resolveURL` throws.
public enum ResolvedURL: Sendable, Hashable {
    /// The URL addresses a modeled read.
    case resource(ResourceRef)
    /// An address in another account: route it to that account's client.
    /// `accountId` is written as bc3 writes it in a path, zero-padded to
    /// seven digits.
    case otherAccount(accountId: String)
    /// This client's Basecamp, but no modeled read. `accountId` is set
    /// when the path named this client's account. Open it in a web view.
    case unrecognized(accountId: String?)
    /// Not one of this client's Basecamp origins.
    case foreign
    /// Not a URL the resolver will read.
    case invalid

    /// The account the path names, for every outcome that has one.
    public var accountId: String? {
        switch self {
        case .resource(let ref): return ref.accountId
        case .otherAccount(let accountId): return accountId
        case .unrecognized(let accountId): return accountId
        case .foreign, .invalid: return nil
        }
    }
}

/// A modeled read and the ids it takes. It is the address the URL spells, not
/// a promise that the record exists: the read finds out.
public struct ResourceRef: Sendable, Hashable {
    /// The resource kind, one per read operation.
    public let kind: ResourceKind
    /// The generated operation id, e.g. "GetTodo".
    public let operation: String
    /// The account, zero-padded to seven digits as bc3 writes it in a path.
    public let accountId: String
    /// The project the URL is scoped by (`{bucketId}`); nil when it names
    /// none. A Project's own id is its `projectId` param.
    public let bucketId: Int?
    /// The operation's path labels other than accountId, in the operation's
    /// order, named as the operation names them.
    public let params: [ResourceParam]
    /// The recording the page was opened scrolled to (`#__recording_<id>`):
    /// an unverified focus id of unknown kind, which `GetRecording` reads.
    public let anchor: Int?
    /// True when the URL carried a non-empty query and the read is one a query
    /// may filter or page (an account page or a listing): the reference names
    /// the read unfiltered, so a caller that cannot apply the query itself
    /// should open the URL instead (SPEC.md §25 "Unapplied queries"). The
    /// query itself is not carried.
    public let hasUnappliedQuery: Bool

    /// The integer label `name`, if the reference has it.
    public func id(_ name: String) -> Int? {
        for param in params where param.name == name {
            if case .id(let value) = param.value { return value }
        }
        return nil
    }

    /// The date label `name` (YYYY-MM-DD), if the reference has it.
    public func date(_ name: String) -> String? {
        for param in params where param.name == name {
            if case .date(let value) = param.value { return value }
        }
        return nil
    }

    // The generated `address` reads params by position: the resolver builds
    // them from the route's labels, so each is of the label's type.
    func idParam(at index: Int) -> Int {
        guard case .id(let value) = params[index].value else { preconditionFailure("param \(index) of \(kind) is not an id") }
        return value
    }

    func dateParam(at index: Int) -> String {
        guard case .date(let value) = params[index].value else { preconditionFailure("param \(index) of \(kind) is not a date") }
        return value
    }
}

/// One label of a `ResourceRef`.
public struct ResourceParam: Sendable, Hashable {
    /// A label's value: an id from 1 to 2^53 − 1, or a calendar date written
    /// YYYY-MM-DD (`GetScheduleEntryOccurrence`'s `date`).
    public enum Value: Sendable, Hashable {
        case id(Int)
        case date(String)
    }

    public let name: String
    public let value: Value
}

extension AccountClient {
    /// Resolves `url` to the modeled read it addresses, by SPEC §25's
    /// algorithm: offline, synchronous, sending nothing.
    ///
    /// ```swift
    /// switch try account.resolveURL(link) {
    /// case .resource(let ref):
    ///     switch ref.address {
    ///     case .todo(let todoId): showTodo(try await account.todos.get(todoId: todoId))
    ///     default: openInWebView(link)
    ///     }
    /// case .otherAccount(let accountId): route(link, to: accountId)
    /// case .unrecognized, .foreign, .invalid: openInWebView(link)
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - url: The URL, as received.
    ///   - origins: Origins whose URLs count as this client's Basecamp for this
    ///     call, beyond the base URL's origin family and
    ///     `BasecampConfig.webOrigins` (where a staging or local bc3's app
    ///     origin belongs). Each must be a scheme and an authority with no path, and use https
    ///     unless its host may use plain http under the client's configuration
    ///     (localhost, or `BasecampConfig.developmentHTTPHosts`).
    /// - Throws: `BasecampError.usage` for a malformed origin, before `url`
    ///   is read. Nothing about `url` throws.
    public func resolveURL(_ url: String, origins: [String] = []) throws -> ResolvedURL {
        let config = client.config
        for origin in origins {
            if let refusal = Origins.refusal(of: origin, developmentHosts: config.developmentHTTPHosts) {
                throw BasecampError.usage(
                    message: "resolver origin refused: \(refusal)",
                    hint: "Pass an origin such as https://app.example.com, on https unless BasecampConfig.developmentHTTPHosts lists its host")
            }
        }
        let accepted = Origins.accepted(
            baseURL: config.baseURL, webOrigins: config.webOrigins.union(origins))
        return URLResolver.resolve(url, accepted: accepted, accountId: accountId)
    }
}

struct ResourceLabel: Sendable {
    let name: String
    let isDate: Bool
}

struct ResourceRoute: Sendable {
    let kind: ResourceKind
    let operation: String
    let labels: [ResourceLabel]
    let paths: [String]
    /// A query on the URL may change what the read returns.
    let queryFilters: Bool
}

enum URLResolver {
    /// 2^53 − 1, the largest id every SDK's generated reads take without
    /// rounding (SPEC §25 "Result").
    static let maxID = (1 << 53) - 1

    private enum Segment: Sendable {
        case literal(String)
        case label(String)
        case pair(String, String)
    }

    private struct CompiledPath: Sendable {
        let route: Int
        let segments: [Segment]
        let hasPair: Bool
    }

    /// The table's paths split once, on first use.
    private static let compiled: [CompiledPath] = resourceRoutes.enumerated().flatMap { index, route in
        route.paths.map { path in
            let segments: [Segment] = path.split(separator: "/", omittingEmptySubsequences: false).map { part in
                guard part.hasPrefix("{") else { return .literal(String(part)) }
                if let at = part.firstIndex(of: "@") {
                    return .pair(String(part[part.index(after: part.startIndex)..<part.index(before: at)]),
                                 String(part[part.index(at, offsetBy: 2)..<part.index(before: part.endIndex)]))
                }
                return .label(String(part.dropFirst().dropLast()))
            }
            let hasPair = segments.contains { if case .pair = $0 { return true } else { return false } }
            return CompiledPath(route: index, segments: segments, hasPair: hasPair)
        }
    }

    static func isHex(_ c: UInt8) -> Bool {
        Origins.isDigit(c) || (c >= 0x61 && c <= 0x66) || (c >= 0x41 && c <= 0x46)
    }

    // MARK: Resolution

    /// SPEC §25 steps 1 to 8.
    static func resolve(_ raw: String, accepted: Set<String>, accountId: String) -> ResolvedURL {
        // Step 1.
        guard !Origins.hasForbiddenByte(raw), let authority = Origins.splitAuthority(raw) else { return .invalid }
        var path = authority.rest
        var fragment: Substring = ""
        if let hash = path.firstIndex(of: "#") {
            fragment = path[path.index(after: hash)...]
            path = path[..<hash]
        }
        var query: Substring = ""
        if let question = path.firstIndex(of: "?") {
            query = path[path.index(after: question)...]
            path = path[..<question]
        }
        let bytes = Array(path.utf8)
        for (i, byte) in bytes.enumerated() where byte == UInt8(ascii: "%") {
            guard i + 2 < bytes.count, isHex(bytes[i + 1]), isHex(bytes[i + 2]) else { return .invalid }
        }

        // Step 2.
        guard accepted.contains(Origins.key(authority)) else { return .foreign }

        // Step 3.
        if path.isEmpty || path == "/" { return .unrecognized(accountId: nil) }
        if path.hasSuffix("/") { path = path.dropLast() }
        let segments = path.dropFirst().split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        for segment in segments {
            let lower = segment.lowercased()
            let dots = lower.replacingOccurrences(of: "%2e", with: ".")
            if segment.isEmpty || dots == "." || dots == ".." || lower.contains("%2f") || lower.contains("%5c") {
                return .invalid
            }
        }

        // Step 4.
        let slug = segments[0]
        guard slug.utf8.count >= 7, Origins.allDigits(slug) else { return .unrecognized(accountId: nil) }
        var account = String(slug.drop { $0 == "0" })
        guard !account.isEmpty else { return .unrecognized(accountId: nil) }
        let same = account == String(accountId.drop { $0 == "0" })
        // As bc3 writes it in a path, padded to seven digits (AccountSlug's
        // "%07d"), so a client built from it addresses the same account.
        if account.utf8.count < 7 { account = String(repeating: "0", count: 7 - account.utf8.count) + account }
        guard same else { return .otherAccount(accountId: account) }

        // Step 5.
        var rest = Array(segments.dropFirst())
        var hasJSON = false
        if let last = rest.last, last.hasSuffix(".json") {
            rest[rest.count - 1] = String(last.dropLast(".json".count))
            hasJSON = true
        }

        // Step 6.
        for path in compiled {
            let route = resourceRoutes[path.route]
            guard let values = match(path, rest, hasJSON: hasJSON, labels: route.labels) else { continue }
            var bucketId: Int?
            if case .id(let id)? = values["bucketId"] { bucketId = id }
            // Step 7. A fragment directive (":~:text=…") is not part of the
            // anchor; browsers append it and strip it again.
            var anchor: Int?
            let focus = fragment.range(of: ":~:").map { fragment[..<$0.lowerBound] } ?? fragment
            if focus.hasPrefix("__recording_") {
                anchor = parseID(focus.dropFirst("__recording_".count))
            }
            return .resource(ResourceRef(
                kind: route.kind, operation: route.operation, accountId: account, bucketId: bucketId,
                params: route.labels.map { ResourceParam(name: $0.name, value: values[$0.name]!) },
                anchor: anchor,
                // Step 8. The query is never applied; say so where it may
                // have filtered the read.
                hasUnappliedQuery: route.queryFilters && !query.isEmpty))
        }
        return .unrecognized(accountId: account)
    }

    /// Matches segments against one table path (step 6), returning each
    /// label's value by name.
    private static func match(
        _ path: CompiledPath, _ segments: [String], hasJSON: Bool, labels: [ResourceLabel]
    ) -> [String: ResourceParam.Value]? {
        guard path.segments.count == segments.count, !(hasJSON && path.hasPair) else { return nil }
        var values: [String: ResourceParam.Value] = [:]
        func bind(_ name: String, _ text: Substring) -> Bool {
            let isDate = labels.contains { $0.name == name && $0.isDate }
            let value: ResourceParam.Value? = isDate ? parseDate(text).map { .date($0) } : parseID(text).map { .id($0) }
            guard let value else { return false }
            values[name] = value
            return true
        }
        for (part, segment) in zip(path.segments, segments) {
            switch part {
            case .literal(let literal):
                guard literal == segment else { return nil }
            case .label(let name):
                guard bind(name, segment[...]) else { return nil }
            case .pair(let left, let right):
                let halves = segment.split(separator: "@", omittingEmptySubsequences: false)
                guard halves.count == 2, bind(left, halves[0]), bind(right, halves[1]) else { return nil }
            }
        }
        return values
    }

    /// An integer label: ASCII digits, no leading zero, 1 to 2^53 − 1.
    static func parseID<S: StringProtocol>(_ s: S) -> Int? {
        guard let first = s.utf8.first, first != UInt8(ascii: "0"), s.utf8.count <= 16, Origins.allDigits(s),
              let n = Int(s), n <= maxID
        else { return nil }
        return n
    }

    /// The date label: YYYYMMDD or YYYY-MM-DD naming a real proleptic Gregorian
    /// date in years 0001 to 9999, returned as YYYY-MM-DD. Hand-rolled:
    /// Foundation's Gregorian calendar is Julian before 1582.
    static func parseDate<S: StringProtocol>(_ s: S) -> String? {
        let b = Array(s.utf8)
        let digits: [UInt8]
        if b.count == 8 {
            digits = b
        } else if b.count == 10, b[4] == UInt8(ascii: "-"), b[7] == UInt8(ascii: "-") {
            digits = Array(b[0..<4] + b[5..<7] + b[8..<10])
        } else {
            return nil
        }
        guard digits.allSatisfy(Origins.isDigit) else { return nil }
        func number(_ range: Range<Int>) -> Int { digits[range].reduce(0) { $0 * 10 + Int($1 - 0x30) } }
        let year = number(0..<4), month = number(4..<6), day = number(6..<8)
        guard year >= 1, (1...12).contains(month) else { return nil }
        let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        let days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1]
        guard (1...days).contains(day) else { return nil }
        let text = String(decoding: digits, as: UTF8.self)
        return "\(text.prefix(4))-\(text.dropFirst(4).prefix(2))-\(text.suffix(2))"
    }
}
