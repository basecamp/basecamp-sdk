// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// One feed row: a thin pointer, not resource state. Refetch the referenced
/// recording through the canonical resource APIs before acting on it. The same
/// shape rides the inbox (`InboxItem.event`) and, with two transport-only
/// extras, the live stream.
public struct FeedEvent: Codable, Sendable {
    /// The action that produced the event (e.g. `created`).
    public let action: String
    /// The bucket (project or circle) the recording lives in.
    public let bucketId: Int
    public let createdAt: Date
    /// The person the action is attributed to.
    public let creatorId: Int
    /// Cataloged event type (e.g. `message.created`). Only cataloged types are served.
    public let eventType: String
    /// Feed-global event id; the poll lane serves ids in strict ascending order.
    public let id: Int
    /// Event kind (e.g. `message_created`).
    public let kind: String
    /// The recording the event references.
    public let recordingId: Int
    /// Type-specific details, carried verbatim as a JSON document — present only
    /// for the types that publish one, absent (not empty) for every other type.
    /// `boost.created` publishes `boost_id`, plus `boosted_event_id` and
    /// `boosted_event_type`, both `null` for a boost on the recording itself
    /// (`boosted_event_type` also `null` when the boosted event's kind is not
    /// cataloged); `card.moved` publishes `column_id` and `previous_column_id`,
    /// the containing columns (going on hold within a column reports the same
    /// column twice). Verbatim on purpose: the connector's push lane delivers
    /// the same object, and a typed projection would drop explicit nulls and
    /// any member a newly cataloged type adds, making the two lanes disagree.
    /// Go carries it as `json.RawMessage`; TypeScript `unknown`; Python `Any`;
    /// Ruby a Hash; Kotlin `JsonElement`; Rust `serde_json::Value`; Swift the
    /// SDK's `JSONValue` (numbers as `Double`).
    public var details: JSONValue?
    /// The agent that carried out a delegated action; `null` on the wire when the
    /// action was performed directly. The effective performer — used by the
    /// `performers`/`exclude_performers` filters — is this when present, else
    /// `creator_id`.
    public var performedById: Int?

    public init(
        action: String,
        bucketId: Int,
        createdAt: Date,
        creatorId: Int,
        eventType: String,
        id: Int,
        kind: String,
        recordingId: Int,
        details: JSONValue? = nil,
        performedById: Int? = nil
    ) {
        self.action = action
        self.bucketId = bucketId
        self.createdAt = createdAt
        self.creatorId = creatorId
        self.eventType = eventType
        self.id = id
        self.kind = kind
        self.recordingId = recordingId
        self.details = details
        self.performedById = performedById
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.action = try container.decode(String.self, forKey: "action")
        self.bucketId = try container.decode(Int.self, forKey: "bucketId")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creatorId = try container.decode(Int.self, forKey: "creatorId")
        self.eventType = try container.decode(String.self, forKey: "eventType")
        self.id = try container.decode(Int.self, forKey: "id")
        self.kind = try container.decode(String.self, forKey: "kind")
        self.recordingId = try container.decode(Int.self, forKey: "recordingId")
        self.details = try container.decodeIfPresent(JSONValue.self, forKey: "details")
        self.performedById = try container.decodeIfPresent(Int.self, forKey: "performedById")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.action, forKey: "action")
        try container.encode(self.bucketId, forKey: "bucketId")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creatorId, forKey: "creatorId")
        try container.encode(self.eventType, forKey: "eventType")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.kind, forKey: "kind")
        try container.encode(self.recordingId, forKey: "recordingId")
        try container.encodeIfPresent(self.details, forKey: "details")
        try container.encodeIfPresent(self.performedById, forKey: "performedById")
    }
}
