import Foundation

/// Controls how authentication is applied to HTTP requests.
///
/// The default strategy is ``BearerAuth``, which uses a ``TokenProvider``
/// to set the Authorization header with a Bearer token.
///
/// Custom strategies can implement alternative auth schemes such as
/// cookie-based auth, API keys, or mutual TLS.
///
/// ```swift
/// struct CookieAuth: AuthStrategy {
///     let sessionToken: String
///     func authenticate(_ request: inout URLRequest) async throws {
///         request.setValue("session=\(sessionToken)", forHTTPHeaderField: "Cookie")
///     }
/// }
/// ```
public protocol AuthStrategy: Sendable {
    /// Apply authentication to the given URL request.
    func authenticate(_ request: inout URLRequest) async throws
}

/// Bearer token authentication strategy (default).
///
/// Sets the Authorization header with "Bearer {token}" from a ``TokenProvider``.
public struct BearerAuth: AuthStrategy {
    private let tokenProvider: any TokenProvider

    /// Creates a BearerAuth strategy from a token provider.
    public init(tokenProvider: any TokenProvider) {
        self.tokenProvider = tokenProvider
    }

    public func authenticate(_ request: inout URLRequest) async throws {
        let token = try await tokenProvider.accessToken()
        // Judged before it is set: Foundation drops a value carrying CR or LF
        // (and on Linux NUL) without a word, so afterwards there is nothing
        // left to judge and the request would go out unauthenticated.
        guard UnsendableCredential.isSendable(token) else { throw UnsendableCredential.error }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }
}

/// The refusal of a credential header value HTTP cannot carry as given
/// (SPEC §12, "The secrets are a closed set"). Foundation never quotes such a
/// value in an error, but it never refuses one either: a value carrying CR or
/// LF is dropped, so the request goes out without its credential and comes
/// back 401, and any other control character or a non-ASCII one is sent as
/// raw bytes (or, on Darwin, cut short). So the SDK refuses it before
/// anything is sent, as every sibling SDK does: `auth_required` with a fixed
/// message that names no value, no cause, and no HTTP status
/// (``BasecampError/httpStatusCode`` is nil for it), so it is not taken for
/// a 401 and refreshed.
enum UnsendableCredential {
    static let message = "auth strategy set a header that is not a valid header value"

    static var error: BasecampError {
        .auth(message: message, hint: "Check the access token or session value for a stray character", requestId: nil)
    }

    /// Whether every byte is visible ASCII, a space or a tab: what a header
    /// value carries as given.
    static func isSendable(_ value: String) -> Bool {
        for byte in value.utf8 where byte != 0x09 && (byte < 0x20 || byte > 0x7E) {
            return false
        }
        return true
    }
}
