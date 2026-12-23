// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Content from another site, such as a YouTube video, that rich text shows
/// inline. Put it in rich text as `<bc-attachment sgid="SGID"></bc-attachment>`
/// once its status is `active`; an embed that is not active shows as a link to
/// its URL.
public struct Embed: Codable, Sendable {
    /// An embed's signed global id, an opaque string.
    public let sgid: String
    /// `pending` while Basecamp asks the provider about the URL, then `active`,
    /// or `not_found` when the provider has nothing to embed.
    public let status: EmbedStatus
    public let url: String
    /// The provider's HTML, sanitized. Present only when the embed is active and
    /// the provider gave HTML; may be empty.
    public var content: String?
    /// Such as `embed/youtube-video`. Present only when the embed is active.
    public var contentType: String?
    /// Present only when the embed is active, and null when the provider gave no
    /// image.
    public var imageUrl: String?
    /// The provider's oEmbed type, such as `video`, `rich` or `photo`. Present
    /// only when the embed is active.
    public var type: String?

    public init(
        sgid: String,
        status: EmbedStatus,
        url: String,
        content: String? = nil,
        contentType: String? = nil,
        imageUrl: String? = nil,
        type: String? = nil
    ) {
        self.sgid = sgid
        self.status = status
        self.url = url
        self.content = content
        self.contentType = contentType
        self.imageUrl = imageUrl
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.sgid = try container.decode(String.self, forKey: "sgid")
        self.status = try container.decode(EmbedStatus.self, forKey: "status")
        self.url = try container.decode(String.self, forKey: "url")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
        self.type = try container.decodeIfPresent(String.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.sgid, forKey: "sgid")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
        try container.encodeIfPresent(self.type, forKey: "type")
    }
}
