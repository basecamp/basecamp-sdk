// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct InboxItem: Codable, Sendable {
    public let addressedAt: Date
    public let addressingId: Int
    public let event: FeedEvent
    public let reason: String

    public init(
        addressedAt: Date,
        addressingId: Int,
        event: FeedEvent,
        reason: String
    ) {
        self.addressedAt = addressedAt
        self.addressingId = addressingId
        self.event = event
        self.reason = reason
    }

    enum CodingKeys: String, CodingKey {
        case addressedAt
        case addressingId
        case event
        case reason
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.addressedAt = try container.decodeWireInstant(forKey: .addressedAt)
        self.addressingId = try container.decode(Int.self, forKey: .addressingId)
        self.event = try container.decode(FeedEvent.self, forKey: .event)
        self.reason = try container.decode(String.self, forKey: .reason)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeWireInstant(self.addressedAt, forKey: .addressedAt)
        try container.encode(self.addressingId, forKey: .addressingId)
        try container.encode(self.event, forKey: .event)
        try container.encode(self.reason, forKey: .reason)
    }
}
