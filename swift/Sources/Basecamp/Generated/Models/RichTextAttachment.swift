// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Structured metadata for a downloadable file attachment embedded in a
/// rich text attribute. Every rich text attribute in an API response is
/// accompanied by a corresponding `*_attachments` array named after the
/// attribute (a Todo's `description_attachments` for its `description`).
/// Mentions, remote images, and opengraph embeds are excluded — only
/// downloadable file attachments appear.
public struct RichTextAttachment: Codable, Sendable {
    public let byteSize: Int
    public let contentType: String
    public let downloadUrl: String
    public let filename: String
    public let id: Int
    public let previewUrl: String
    public let previewable: Bool
    public let sgid: String
    public let thumbnailUrl: String
    /// The caption written under the file, null when it has none.
    public var caption: String?
    /// See `width` — same nullable/float-spelled behavior and cross-SDK note.
    public var height: Int32?
    /// Pixel dimensions, present as keys on every attachment but null for
    /// non-image blobs, and the BC3 API may serialize them float-spelled
    /// (`1024.0`) — hence optional/nullable rather than `@required` (the enhance
    /// pass marks them `nullable: true` in the OpenAPI). All SDKs decode both
    /// forms faithfully and type the nullable value statically: Go `types.FlexInt`
    /// → `*int32`, Kotlin `Int?` via `FlexibleIntSerializer`, Swift `Int32?`,
    /// TypeScript `number | null`, Python `Optional[int | float]` (raw JSON keeps
    /// the float), Ruby nilable. See SPEC.md §10 Type Fidelity.
    public var width: Int32?

    public init(
        byteSize: Int,
        contentType: String,
        downloadUrl: String,
        filename: String,
        id: Int,
        previewUrl: String,
        previewable: Bool,
        sgid: String,
        thumbnailUrl: String,
        caption: String? = nil,
        height: Int32? = nil,
        width: Int32? = nil
    ) {
        self.byteSize = byteSize
        self.contentType = contentType
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.id = id
        self.previewUrl = previewUrl
        self.previewable = previewable
        self.sgid = sgid
        self.thumbnailUrl = thumbnailUrl
        self.caption = caption
        self.height = height
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.byteSize = try container.decode(Int.self, forKey: "byteSize")
        self.contentType = try container.decode(String.self, forKey: "contentType")
        self.downloadUrl = try container.decode(String.self, forKey: "downloadUrl")
        self.filename = try container.decode(String.self, forKey: "filename")
        self.id = try container.decode(Int.self, forKey: "id")
        self.previewUrl = try container.decode(String.self, forKey: "previewUrl")
        self.previewable = try container.decode(Bool.self, forKey: "previewable")
        self.sgid = try container.decode(String.self, forKey: "sgid")
        self.thumbnailUrl = try container.decode(String.self, forKey: "thumbnailUrl")
        self.caption = try container.decodeIfPresent(String.self, forKey: "caption")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.width = try container.decodeDimensionIfPresent(forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.byteSize, forKey: "byteSize")
        try container.encode(self.contentType, forKey: "contentType")
        try container.encode(self.downloadUrl, forKey: "downloadUrl")
        try container.encode(self.filename, forKey: "filename")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.previewUrl, forKey: "previewUrl")
        try container.encode(self.previewable, forKey: "previewable")
        try container.encode(self.sgid, forKey: "sgid")
        try container.encode(self.thumbnailUrl, forKey: "thumbnailUrl")
        try container.encodeIfPresent(self.caption, forKey: "caption")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}
