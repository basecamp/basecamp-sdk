// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// A minted stream ticket. `url` already carries the ticket in its query
/// string; connect to it verbatim.
public struct CreateStreamTicketResponseContent: Codable, Sendable {
    /// Ticket lifetime in seconds (about 120). Server-owned: expiry is arbitrated
    /// by the server, so mint fresh per connection rather than scheduling on it.
    public let expiresIn: Int32
    /// The signed ticket — an opaque bearer credential, never parsed or logged.
    public let ticket: String
    /// The exact WebSocket URL to connect to, ticket included. Sensitive because
    /// it embeds the ticket.
    public let url: String

    public init(expiresIn: Int32, ticket: String, url: String) {
        self.expiresIn = expiresIn
        self.ticket = ticket
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.expiresIn = try container.decode(Int32.self, forKey: "expiresIn")
        self.ticket = try container.decode(String.self, forKey: "ticket")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.expiresIn, forKey: "expiresIn")
        try container.encode(self.ticket, forKey: "ticket")
        try container.encode(self.url, forKey: "url")
    }
}

extension CreateStreamTicketResponseContent: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Every redacted member as [REDACTED] (SPEC.md §9).
    public var customMirror: Mirror {
        Mirror(self, children: [
            "expiresIn": expiresIn as Any,
            "ticket": SensitiveRendering.child(ticket),
            "url": SensitiveRendering.child(url),
        ], displayStyle: .struct)
    }

    public var description: String { SensitiveRendering.describe("CreateStreamTicketResponseContent", customMirror) }

    public var debugDescription: String { description }
}
