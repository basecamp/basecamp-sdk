// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct SearchResultAttachment: Codable, Sendable {
    public let byteSize: Int
    public let contentType: String
    public let downloadUrl: String
    public let filename: String
    public var caption: String?
    public var height: Int32?
    public var id: Int?
    public var previewUrl: String?
    public var previewable: Bool?
    public var sgid: String?
    public var thumbnailUrl: String?
    public var title: String?
    public var url: String?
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
