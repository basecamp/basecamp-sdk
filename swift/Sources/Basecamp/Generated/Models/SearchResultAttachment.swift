// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// A file attached to a search result, in either of two wire shapes.
///
/// This is an optional-field superset over the two variants the search
/// projection emits (the TimelineAttachment approach): the rich-text
/// attachment/blob shape rendered through `attachments/_attachment` +
/// `blobs/_blob` — the same emitters `RichTextAttachment` models — and the
/// aggregate a chat upload line builds inline in
/// `chats/lines/_upload.json.jbuilder`: a `title` and `url` over the same
/// `blobs/_blob` fields, since BC3 #14763. Only four keys are `@required`,
/// the ones both variants sent before that; `id`, `sgid` and `caption`
/// identify the rich-text variant, `title` and `url` the upload line.
public struct SearchResultAttachment: Codable, Sendable {
    /// Size of the file in bytes (both variants).
    public let byteSize: Int
    /// MIME type of the file (both variants).
    public let contentType: String
    /// Authenticated download URL for the file (both variants).
    public let downloadUrl: String
    /// Original filename (both variants).
    public let filename: String
    /// The caption its author gave the file, null without one (rich-text
    /// variant).
    public var caption: String?
    /// See `width` (both variants).
    public var height: Int32?
    /// Attachment id (rich-text variant).
    public var id: Int?
    /// Full-size preview URL (both variants).
    public var previewUrl: String?
    /// Whether the blob can be previewed (both variants).
    public var previewable: Bool?
    /// Signed global id of the attachment (rich-text variant).
    public var sgid: String?
    /// Thumbnail URL (both variants).
    public var thumbnailUrl: String?
    /// Title of the attachment recording (chat upload-line variant).
    public var title: String?
    /// Browser preview URL of the blob (chat upload-line variant).
    public var url: String?
    /// Pixel width (both variants) — null for non-image blobs and may be
    /// float-spelled (`1024.0`); see `RichTextAttachment.width`.
    public var width: Int32?

    public init(
        byteSize: Int,
        contentType: String,
        downloadUrl: String,
        filename: String,
        caption: String? = nil,
        height: Int32? = nil,
        id: Int? = nil,
        previewUrl: String? = nil,
        previewable: Bool? = nil,
        sgid: String? = nil,
        thumbnailUrl: String? = nil,
        title: String? = nil,
        url: String? = nil,
        width: Int32? = nil
    ) {
        self.byteSize = byteSize
        self.contentType = contentType
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.caption = caption
        self.height = height
        self.id = id
        self.previewUrl = previewUrl
        self.previewable = previewable
        self.sgid = sgid
        self.thumbnailUrl = thumbnailUrl
        self.title = title
        self.url = url
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.byteSize = try container.decode(Int.self, forKey: "byteSize")
        self.contentType = try container.decode(String.self, forKey: "contentType")
        self.downloadUrl = try container.decode(String.self, forKey: "downloadUrl")
        self.filename = try container.decode(String.self, forKey: "filename")
        self.caption = try container.decodeIfPresent(String.self, forKey: "caption")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.previewUrl = try container.decodeIfPresent(String.self, forKey: "previewUrl")
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: "previewable")
        self.sgid = try container.decodeIfPresent(String.self, forKey: "sgid")
        self.thumbnailUrl = try container.decodeIfPresent(String.self, forKey: "thumbnailUrl")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
        self.width = try container.decodeDimensionIfPresent(forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.byteSize, forKey: "byteSize")
        try container.encode(self.contentType, forKey: "contentType")
        try container.encode(self.downloadUrl, forKey: "downloadUrl")
        try container.encode(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.caption, forKey: "caption")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.previewUrl, forKey: "previewUrl")
        try container.encodeIfPresent(self.previewable, forKey: "previewable")
        try container.encodeIfPresent(self.sgid, forKey: "sgid")
        try container.encodeIfPresent(self.thumbnailUrl, forKey: "thumbnailUrl")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.url, forKey: "url")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}
