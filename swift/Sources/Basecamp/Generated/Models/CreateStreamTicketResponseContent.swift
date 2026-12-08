// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CreateStreamTicketResponseContent: Codable, Sendable {
    public let expiresIn: Int32
    public let ticket: String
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
