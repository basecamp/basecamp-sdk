// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRichTextAttachment

/// The per-user notebook note (wire type Notebook::Note). Before the first
/// write, id/created_at/updated_at are present-but-null (required-nullable,
/// layered in the OpenAPI via jsonAdd) and content is empty.
public struct MyNote: Codable, Sendable {
    public let appUrl: String
    public let content: String
    public let contentAttachments: [RichTextAttachment]
    /// Null until the note is first written.
    public let createdAt: Date?
    /// Null until the note is first written.
    public let id: Int?
    public let type: String
    /// Null until the note is first written.
    public let updatedAt: Date?
    public let url: String

    public init(
        appUrl: String,
        content: String,
        contentAttachments: [RichTextAttachment],
        createdAt: Date?,
        id: Int?,
        type: String,
        updatedAt: Date?,
        url: String
    ) {
        self.appUrl = appUrl
        self.content = content
        self.contentAttachments = contentAttachments
        self.createdAt = createdAt
        self.id = id
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.content = try container.decode(String.self, forKey: "content")
        self.contentAttachments = try container.decode([RichTextAttachment].self, forKey: "contentAttachments")
        self.createdAt = try container.decodeWireInstantOrNull(forKey: "createdAt")
        self.id = try container.decode(Int?.self, forKey: "id")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstantOrNull(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.content, forKey: "content")
        try container.encode(self.contentAttachments, forKey: "contentAttachments")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
    }
}
