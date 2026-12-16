// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CreateAttachmentResponseContent: Codable, Sendable {
    public var attachableSgid: String?
    public var byteSize: Int?
    public var caption: String?
    public var contentType: String?
    public var downloadUrl: String?
    public var filename: String?
    public var height: Int32?
    public var id: Int?
    public var key: String?
    public var previewUrl: String?
    public var previewable: Bool?
    public var processingPreview: Bool?
    public var sgid: String?
    public var statusUrl: String?
    public var thumbnailUrl: String?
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
