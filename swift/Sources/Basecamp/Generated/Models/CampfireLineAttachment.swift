// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType

/// A file on an upload line (`chats/lines/_upload.json.jbuilder`). A gallery is
/// one upload line with a file for each picture.
public struct CampfireLineAttachment: Codable, Sendable {
    public var byteSize: Int?
    public var contentType: String?
    public var downloadUrl: String?
    public var filename: String?
    /// See `width`.
    public var height: Int32?
    /// The file's storage key.
    public var key: String?
    /// Full-size preview URL.
    public var previewUrl: String?
    /// Whether `url`, `preview_url` and `thumbnail_url` show a preview.
    public var previewable: Bool?
    /// True while the preview is still being made, and absent otherwise.
    /// Processing can fail or take long, so don't wait for it indefinitely.
    public var processingPreview: Bool?
    /// Thumbnail URL.
    public var thumbnailUrl: String?
    public var title: String?
    /// A preview of the file, when `previewable`.
    public var url: String?
    /// Pixel width. With `height`, the ratio to draw the preview at when the file
    /// is `previewable`; the preview itself can be smaller. Null until the
    /// preview is made and for a file without dimensions, and may be
    /// float-spelled (`1024.0`), see `RichTextAttachment.width` (BC3 #14763).
    public var width: Int32?

    public init(
        byteSize: Int? = nil,
        contentType: String? = nil,
        downloadUrl: String? = nil,
        filename: String? = nil,
        height: Int32? = nil,
        key: String? = nil,
        previewUrl: String? = nil,
        previewable: Bool? = nil,
        processingPreview: Bool? = nil,
        thumbnailUrl: String? = nil,
        title: String? = nil,
        url: String? = nil,
        width: Int32? = nil
    ) {
        self.byteSize = byteSize
        self.contentType = contentType
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.height = height
        self.key = key
        self.previewUrl = previewUrl
        self.previewable = previewable
        self.processingPreview = processingPreview
        self.thumbnailUrl = thumbnailUrl
        self.title = title
        self.url = url
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: "downloadUrl")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.key = try container.decodeIfPresent(String.self, forKey: "key")
        self.previewUrl = try container.decodeIfPresent(String.self, forKey: "previewUrl")
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: "previewable")
        self.processingPreview = try container.decodeIfPresent(Bool.self, forKey: "processingPreview")
        self.thumbnailUrl = try container.decodeIfPresent(String.self, forKey: "thumbnailUrl")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
        self.width = try container.decodeDimensionIfPresent(forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.downloadUrl, forKey: "downloadUrl")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.key, forKey: "key")
        try container.encodeIfPresent(self.previewUrl, forKey: "previewUrl")
        try container.encodeIfPresent(self.previewable, forKey: "previewable")
        try container.encodeIfPresent(self.processingPreview, forKey: "processingPreview")
        try container.encodeIfPresent(self.thumbnailUrl, forKey: "thumbnailUrl")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.url, forKey: "url")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}
