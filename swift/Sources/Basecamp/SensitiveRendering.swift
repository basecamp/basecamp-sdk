import Foundation

/// The stand-in a redacted member renders as: `[REDACTED]`.
///
/// SPEC.md §9 "Bearer Members Render Redacted": a model or request member
/// whose `x-basecamp-sensitive` asks for redaction (a push token, a stream
/// ticket, a person's name) renders as this in `print`, string
/// interpolation, `String(reflecting:)` and `dump`. The member itself keeps
/// its type and value, so reading it, encoding it and comparing it are
/// unchanged.
public struct RedactedValue: CustomStringConvertible, CustomDebugStringConvertible, Sendable {
    public init() {}
    public var description: String { "[REDACTED]" }
    public var debugDescription: String { "[REDACTED]" }
}

/// What generated models use to render their redacted members.
public enum SensitiveRendering {
    /// A required redacted member's mirror child. An empty one renders as
    /// itself, as Rust's SensitiveString does: whether it is set is not the
    /// secret.
    public static func child(_ value: String) -> Any {
        value.isEmpty ? value as Any : RedactedValue() as Any
    }

    /// An optional redacted member's mirror child: nil and empty render as
    /// themselves.
    public static func child(_ value: String?) -> Any {
        guard let value else { return Optional<String>.none as Any }
        return value.isEmpty ? Optional(value) as Any : Optional(RedactedValue()) as Any
    }

    /// The type as Swift prints a struct, `Name(a: 1, b: "x")`, from its
    /// redacting mirror.
    public static func describe(_ typeName: String, _ mirror: Mirror) -> String {
        let members = mirror.children.map { "\($0.label ?? "_"): \(String(reflecting: $0.value))" }
        return "\(typeName)(\(members.joined(separator: ", ")))"
    }
}

/// The headers that carry a credential, and a redacting copy of a header
/// dictionary for logging (SPEC §9 "Sensitive Header Redaction"), as Go's
/// `RedactHeaders`, TypeScript's `redactHeaders` and Ruby's
/// `Basecamp::Security.redact_headers` do.
///
/// ```swift
/// let safe = SensitiveHeaders.redacted(request.allHTTPHeaderFields ?? [:])
/// logger.debug("request headers: \(safe)")
/// ```
public enum SensitiveHeaders {
    /// `Authorization`, `Cookie`, `Set-Cookie` and `X-CSRF-Token`, lower-cased.
    public static let names: Set<String> = ["authorization", "cookie", "set-cookie", "x-csrf-token"]

    /// Whether a header of this name carries a credential, in any case.
    public static func contains(_ name: String) -> Bool {
        names.contains(name.lowercased())
    }

    /// A copy of `headers` with each credential header's value replaced by
    /// `[REDACTED]`, matching names in any case. Every other header, and every
    /// name, is kept as given.
    public static func redacted(_ headers: [String: String]) -> [String: String] {
        var result = headers
        for name in headers.keys where contains(name) {
            result[name] = RedactedValue().description
        }
        return result
    }
}
