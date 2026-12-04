// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct FeedEvent: Codable, Sendable {
    public let action: String
    public let bucketId: Int
    public let createdAt: Date
    public let creatorId: Int
    public let eventType: String
    public let id: Int
    public let kind: String
    public let recordingId: Int
    public var details: JSONValue?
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

    enum CodingKeys: String, CodingKey {
        case action
        case bucketId
        case createdAt
        case creatorId
        case eventType
        case id
        case kind
        case recordingId
        case details
        case performedById
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.action = try container.decode(String.self, forKey: .action)
        self.bucketId = try container.decode(Int.self, forKey: .bucketId)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creatorId = try container.decode(Int.self, forKey: .creatorId)
        self.eventType = try container.decode(String.self, forKey: .eventType)
        self.id = try container.decode(Int.self, forKey: .id)
        self.kind = try container.decode(String.self, forKey: .kind)
        self.recordingId = try container.decode(Int.self, forKey: .recordingId)
        self.details = try container.decodeIfPresent(JSONValue.self, forKey: .details)
        self.performedById = try container.decodeIfPresent(Int.self, forKey: .performedById)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.action, forKey: .action)
        try container.encode(self.bucketId, forKey: .bucketId)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.creatorId, forKey: .creatorId)
        try container.encode(self.eventType, forKey: .eventType)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.kind, forKey: .kind)
        try container.encode(self.recordingId, forKey: .recordingId)
        try container.encodeIfPresent(self.details, forKey: .details)
        try container.encodeIfPresent(self.performedById, forKey: .performedById)
    }
}
