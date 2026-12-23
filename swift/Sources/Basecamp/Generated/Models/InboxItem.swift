// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// One addressed delivery. `addressing_id` is the item's own identity — the
/// dedupe key — since one event can address the same principal for several
/// reasons.
public struct InboxItem: Codable, Sendable {
    public let addressedAt: Date
    public let addressingId: Int
    public let event: FeedEvent
    /// Why the principal was addressed: `mentioned`, `assigned`, `subscribed`,
    /// `watched`, `pinged`, or `boosted`.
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

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.addressedAt = try container.decodeWireInstant(forKey: "addressedAt")
        self.addressingId = try container.decode(Int.self, forKey: "addressingId")
        self.event = try container.decode(FeedEvent.self, forKey: "event")
        self.reason = try container.decode(String.self, forKey: "reason")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.addressedAt, forKey: "addressedAt")
        try container.encode(self.addressingId, forKey: "addressingId")
        try container.encode(self.event, forKey: "event")
        try container.encode(self.reason, forKey: "reason")
    }
}
