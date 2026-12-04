import Foundation

/// What a `requestQueryParam` assertion expects of a parameter: its FIRST value
/// (a string `expected`), or ALL its values in order (an array).
public enum ExpectedQueryValue: Equatable, Sendable {
    case first(String)
    case all([String])
}

/// The values a form-encoded query string carries for `name`, in order. A
/// `+` is a space, as in every other runner's form decoding; URLComponents'
/// `queryItems` would leave it literal.
public func queryValues(_ query: String?, name: String) -> [String] {
    guard let query, !query.isEmpty else { return [] }
    return query.split(separator: "&", omittingEmptySubsequences: true).compactMap { pair in
        let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        let decode = { (raw: Substring) in
            String(raw).replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? String(raw)
        }
        guard decode(parts[0]) == name else { return nil }
        return parts.count > 1 ? decode(parts[1]) : ""
    }
}

/// Validates one `requestQueryParam` assertion, returning `nil` when it holds
/// and a failure message otherwise. A parameter the request did not carry
/// fails, whatever was expected.
///
/// Split out of the runner so its failing branches are unit-testable: every
/// committed fixture passes, so none reaches them.
public func queryParamFailure(name: String, actual: [String], expected: ExpectedQueryValue) -> String? {
    guard let first = actual.first else {
        return "Expected query parameter \"\(name)\", but the request did not carry it"
    }
    switch expected {
    case .first(let want):
        return first == want ? nil : "Expected query parameter \"\(name)\" = \"\(want)\", got \"\(first)\""
    case .all(let want):
        return actual == want ? nil : "Expected query parameter \"\(name)\" = \(want), got \(actual)"
    }
}
