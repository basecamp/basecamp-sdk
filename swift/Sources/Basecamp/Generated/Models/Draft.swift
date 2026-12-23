// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// A draft envelope: a message, document, upload, or client approval/
/// correspondence saved but not yet published. Flat and purpose-built —
/// NOT the shared recording projection.
public struct Draft: Codable, Sendable {
    public let appUrl: String
    public let bucket: DraftBucket
    public let createdAt: Date
    /// Up to 300 characters of plain text; empty string when the draft has no body.
    public let excerpt: String
    public let id: Int
    public let parent: DraftParent?
    /// Always present; `null` unless the draft is scheduled to publish later.
    /// Required-presence with nullable value, like `parent`.
    public let scheduledPostingAt: Date?
    public let title: String
    /// Short recordable name: message, document, upload, client_approval,
    /// or client_correspondence.
    public let type: String
    public let updatedAt: Date

    public init(
        appUrl: String,
        bucket: DraftBucket,
        createdAt: Date,
        excerpt: String,
        id: Int,
        parent: DraftParent?,
        scheduledPostingAt: Date?,
        title: String,
        type: String,
        updatedAt: Date
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.excerpt = excerpt
        self.id = id
        self.parent = parent
        self.scheduledPostingAt = scheduledPostingAt
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(DraftBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.excerpt = try container.decode(String.self, forKey: "excerpt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.parent = try container.decode(DraftParent?.self, forKey: "parent")
        self.scheduledPostingAt = try container.decodeWireInstantOrNull(forKey: "scheduledPostingAt")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.excerpt, forKey: "excerpt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.parent, forKey: "parent")
        try container.encodeWireInstant(self.scheduledPostingAt, forKey: "scheduledPostingAt")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
    }
}
