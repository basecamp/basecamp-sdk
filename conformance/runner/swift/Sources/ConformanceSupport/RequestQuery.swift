import Foundation

/// The runner's SECOND mock origin, which `{{foreignOrigin}}` resolves to
/// (conformance/schema.json). Loopback http on another port, so the SDK's
/// localhost carve-out admits it, and never the origin the client is
/// configured with: a fixture that overrode baseUrl onto the first candidate
/// gets the next.
public func foreignOrigin(for baseURL: String) -> String {
    let base = URL(string: baseURL).map(originKey)
    let candidates = ["http://127.0.0.1:3001", "http://127.0.0.1:3002"]
    return candidates.first { URL(string: $0).map(originKey) != base } ?? candidates[1]
}

/// scheme://host:port of a URL, lowercased, with the scheme's default port
/// filled in, so two spellings of one origin compare equal.
public func originKey(_ url: URL) -> String {
    let scheme = (url.scheme ?? "").lowercased()
    let host = (url.host ?? "").lowercased()
    let port = url.port ?? (scheme == "https" ? 443 : scheme == "http" ? 80 : -1)
    return "\(scheme)://\(host):\(port)"
}

/// The names of the query parameters in a raw (still percent-encoded) query
/// string, in order. A parameter written with an empty value (`page=`) or no
/// `=` at all (`page`) is a parameter like any other: it is named here.
public func queryParameterNames(_ rawQuery: String) -> [String] {
    rawQuery.split(separator: "&", omittingEmptySubsequences: true).map { pair in
        let name = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let spaced = name.replacingOccurrences(of: "+", with: " ")
        return spaced.removingPercentEncoding ?? spaced
    }
}

/// The requestQueryAbsent assertion (SPEC §19): the request at `index`
/// (negative counts from the end) carries no query parameter named `name`.
/// A parameter present with an empty value (`page=`) is present. An index
/// past the recorded requests fails rather than passing vacuously.
///
/// `queries` holds each recorded request's raw query, as the SDK sent it.
public func checkRequestQueryAbsent(_ queries: [String], name: String, index: Int) -> String? {
    guard let i = resolveRequestIndex(index, queries.count) else {
        return "Expected query parameter \"\(name)\" absent on request index \(index), but only \(queries.count) requests were recorded"
    }
    if queryParameterNames(queries[i]).contains(name) {
        return "Expected query parameter \"\(name)\" absent on request index \(index), got \"\(queries[i])\""
    }
    return nil
}

/// A foreignRequestCount `expected`, as the fixture wrote it.
public enum ExpectedCount: Sendable, Equatable {
    /// No `expected` (or an explicit null): `max` bounds the count instead.
    case absent
    case integer(Int)
    /// Present but not an integer; carries the value for the message.
    case notInteger(String)
}

/// The foreignRequestCount assertion (SPEC §19): the second mock origin
/// received exactly `expected` requests or, with no expected, at most
/// `max`. A non-integer expected fails rather than being coerced.
public func checkForeignRequestCount(_ count: Int, expected: ExpectedCount, max: Double) -> String? {
    switch expected {
    case .notInteger(let value):
        return "foreignRequestCount expected must be an integer, got \(value)"
    case .integer(let want):
        return count == want ? nil : "Expected \(want) requests to the foreign origin, got \(count)"
    case .absent:
        return Double(count) > max ? "Expected at most \(Int(max)) requests to the foreign origin, got \(count)" : nil
    }
}

/// The foreignRequestHeaderAbsent assertion (SPEC §19): no request the second
/// mock origin received carried the header `name` (case-insensitively),
/// whatever its value, an empty one included. It holds with no foreign request
/// at all; a case pairs it with foreignRequestCount to say how many hops it reads.
public func checkForeignRequestHeaderAbsent(_ foreign: [[String: String]], name: String) -> String? {
    let index = foreign.firstIndex { headers in
        headers.keys.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }
    return index.map { "Expected no request to the foreign origin to carry \(name), but foreign request \($0) did" }
}
