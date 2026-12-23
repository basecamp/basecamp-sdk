// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The uploaded attachment. Only `attachable_sgid` is sure to be sent: Basecamp
/// sent nothing else from the API host before BC3 #15097, so the rest are
/// optional.
public struct CreateAttachmentResponseContent: Codable, Sendable {
    /// Signed global ID for embedding the file in rich text.
    public var attachableSgid: String?
    /// Size of the file in bytes.
    public var byteSize: Int?
    /// The caption written under the file. Null on a new upload, which has none.
    public var caption: String?
    public var contentType: String?
    /// URL of the uploaded file.
    public var downloadUrl: String?
    public var filename: String?
    /// Pixel height. Null when Basecamp doesn't know it; see `width`.
    public var height: Int32?
    /// The attachment's id.
    public var id: Int?
    /// Basecamp's storage key for the file, the one its preview and download URLs
    /// are built from.
    public var key: String?
    /// URL of a full-size preview image of the file.
    public var previewUrl: String?
    /// Whether Basecamp shows the file as a preview image.
    public var previewable: Bool?
    /// True while Basecamp is still making the preview, so the preview and
    /// thumbnail URLs may not show the file yet. Absent otherwise.
    public var processingPreview: Bool?
    /// Signed global ID for embedding the file in rich text. Same value as
    /// `attachable_sgid`.
    public var sgid: String?
    /// URL to poll for whether the preview is still being made.
    public var statusUrl: String?
    /// URL of a thumbnail image of the file, sized for a card.
    public var thumbnailUrl: String?
    /// Pixel width. Null when Basecamp doesn't know it, and may be float-spelled
    /// (`1024.0`); see `RichTextAttachment.width`.
    public var width: Int32?

    public init(
        attachableSgid: String? = nil,
        byteSize: Int? = nil,
        caption: String? = nil,
        contentType: String? = nil,
        downloadUrl: String? = nil,
        filename: String? = nil,
        height: Int32? = nil,
        id: Int? = nil,
        key: String? = nil,
        previewUrl: String? = nil,
        previewable: Bool? = nil,
        processingPreview: Bool? = nil,
        sgid: String? = nil,
        statusUrl: String? = nil,
        thumbnailUrl: String? = nil,
        width: Int32? = nil
    ) {
        self.attachableSgid = attachableSgid
        self.byteSize = byteSize
        self.caption = caption
        self.contentType = contentType
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.height = height
        self.id = id
        self.key = key
        self.previewUrl = previewUrl
        self.previewable = previewable
        self.processingPreview = processingPreview
        self.sgid = sgid
        self.statusUrl = statusUrl
        self.thumbnailUrl = thumbnailUrl
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.attachableSgid = try container.decodeIfPresent(String.self, forKey: "attachableSgid")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.caption = try container.decodeIfPresent(String.self, forKey: "caption")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: "downloadUrl")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.key = try container.decodeIfPresent(String.self, forKey: "key")
        self.previewUrl = try container.decodeIfPresent(String.self, forKey: "previewUrl")
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: "previewable")
        self.processingPreview = try container.decodeIfPresent(Bool.self, forKey: "processingPreview")
        self.sgid = try container.decodeIfPresent(String.self, forKey: "sgid")
        self.statusUrl = try container.decodeIfPresent(String.self, forKey: "statusUrl")
        self.thumbnailUrl = try container.decodeIfPresent(String.self, forKey: "thumbnailUrl")
        self.width = try container.decodeDimensionIfPresent(forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.attachableSgid, forKey: "attachableSgid")
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.caption, forKey: "caption")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.downloadUrl, forKey: "downloadUrl")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.key, forKey: "key")
        try container.encodeIfPresent(self.previewUrl, forKey: "previewUrl")
        try container.encodeIfPresent(self.previewable, forKey: "previewable")
        try container.encodeIfPresent(self.processingPreview, forKey: "processingPreview")
        try container.encodeIfPresent(self.sgid, forKey: "sgid")
        try container.encodeIfPresent(self.statusUrl, forKey: "statusUrl")
        try container.encodeIfPresent(self.thumbnailUrl, forKey: "thumbnailUrl")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}
