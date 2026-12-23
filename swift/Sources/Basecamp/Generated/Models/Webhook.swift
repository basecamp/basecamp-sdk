// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct Webhook: Codable, Sendable {
    public let appUrl: String
    public let createdAt: Date
    public let id: Int
    public let payloadUrl: String
    public let updatedAt: Date
    public let url: String
    public var active: Bool?
    /// Up to the 25 most recent delivery exchanges, most recent first.
    /// Empty when the webhook hasn't delivered anything yet.
    public var recentDeliveries: [WebhookDelivery]?
    public var types: [String]?

    public init(
        appUrl: String,
        createdAt: Date,
        id: Int,
        payloadUrl: String,
        updatedAt: Date,
        url: String,
        active: Bool? = nil,
        recentDeliveries: [WebhookDelivery]? = nil,
        types: [String]? = nil
    ) {
        self.appUrl = appUrl
        self.createdAt = createdAt
        self.id = id
        self.payloadUrl = payloadUrl
        self.updatedAt = updatedAt
        self.url = url
        self.active = active
        self.recentDeliveries = recentDeliveries
        self.types = types
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.payloadUrl = try container.decode(String.self, forKey: "payloadUrl")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.active = try container.decodeIfPresent(Bool.self, forKey: "active")
        self.recentDeliveries = try container.decodeIfPresent([WebhookDelivery].self, forKey: "recentDeliveries")
        self.types = try container.decodeIfPresent([String].self, forKey: "types")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.payloadUrl, forKey: "payloadUrl")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.active, forKey: "active")
        try container.encodeIfPresent(self.recentDeliveries, forKey: "recentDeliveries")
        try container.encodeIfPresent(self.types, forKey: "types")
    }
}
