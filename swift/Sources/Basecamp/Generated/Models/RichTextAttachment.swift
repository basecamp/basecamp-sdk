// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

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
    public var height: Int32?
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
        self.height = try container.decodeIfPresent(Int32.self, forKey: "height")
        self.width = try container.decodeIfPresent(Int32.self, forKey: "width")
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
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}
