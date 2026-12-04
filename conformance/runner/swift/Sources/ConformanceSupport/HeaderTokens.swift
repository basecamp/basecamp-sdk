import Foundation

/// A `{{…}}` header value the runner does not define. Surfaced as an error
/// rather than served literally: a typo'd token on the wire would be an
/// unparseable header, which the SDK answers with its ordinary backoff — the
/// exact outcome the case exists to distinguish from.
public struct UnrecognisedHeaderToken: Error, CustomStringConvertible, Sendable {
    public let value: String
    public var description: String {
        "unrecognised header token \"\(value)\": only {{httpdate+Ns}} and {{foreignOrigin}} are defined (conformance/schema.json)"
    }
}

/// Substitutes the tokens a fixture header value may carry,
/// `{{httpdate+Ns}}` (SPEC §19, conformance/schema.json), at the moment the
/// response is served. Every other value passes through untouched.
///
/// The token resolves to the IMF-fixdate of floor(now) + N + 1 seconds: the
/// first whole second strictly more than N seconds after the second the
/// response is served in. A compliant SPEC §6 parser sees a remainder in
/// (N − latency, N + 1] and, rounding up, computes at least N whole seconds, so
/// the fixture pairs it with a `delayBetweenRequests` floor of N × 1000 ms. It
/// exists because a static fixture has no clock: a literal past date pins only
/// the fall-through, and a far-future one is differently behaved per host.
///
/// N is one to nine digits, so the arithmetic is exact everywhere and every
/// runner's date formatter stays in range; a longer N is an unrecognised token.
///
/// `{{foreignOrigin}}` may sit anywhere in a value (inside a Link target, or a
/// Location) and is replaced by the runner's second mock origin before
/// anything else, so a fixture can name a cross-origin URL without a port.
/// Any other `{{…}}` left anywhere in the value throws too, not only a whole
/// one: a typo'd `<{{foreignOrign}}/projects.json?page=3>` served literally
/// resolves as a same-origin path, and a case counting foreign requests then
/// passes having never named the foreign origin.
public func resolveHeaderValue(_ raw: String, now: Date, foreignOrigin: String) throws -> String {
    let value = raw.replacingOccurrences(of: "{{foreignOrigin}}", with: foreignOrigin)
    guard value.hasPrefix("{{"), value.hasSuffix("}}"), value.count >= 4 else {
        if let open = value.range(of: "{{"), value.range(of: "}}", range: open.upperBound..<value.endIndex) != nil {
            throw UnrecognisedHeaderToken(value: value)
        }
        return value
    }
    let inner = value.dropFirst(2).dropLast(2)
    let prefix = "httpdate+"
    guard inner.hasPrefix(prefix), inner.hasSuffix("s") else { throw UnrecognisedHeaderToken(value: value) }
    let digits = inner.dropFirst(prefix.count).dropLast()
    guard !digits.isEmpty, digits.count <= 9, digits.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(digits) else {
        throw UnrecognisedHeaderToken(value: value)
    }
    let seconds = floor(now.timeIntervalSince1970) + Double(n) + 1
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: "GMT")
    formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
    return formatter.string(from: Date(timeIntervalSince1970: seconds))
}

/// The first header, across a case's mock responses in order, whose value does
/// not resolve, as `mockResponses[i].headers.<name>: <why>`; nil when all do.
///
/// A runner checks this before dispatch: a resolver error raised while serving
/// would reach the SDK as a transport error, and an errorRaised case would
/// count it as the error it expects.
public func unresolvedHeaderToken(_ responseHeaders: [[String: String]]) -> String? {
    for (i, headers) in responseHeaders.enumerated() {
        for name in headers.keys.sorted() {
            do {
                _ = try resolveHeaderValue(headers[name]!, now: Date(timeIntervalSince1970: 0), foreignOrigin: "http://127.0.0.1:1")
            } catch {
                return "mockResponses[\(i)].headers.\(name): \(error)"
            }
        }
    }
    return nil
}
