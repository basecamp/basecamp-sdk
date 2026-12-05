// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedTodoBucket

public struct CampfireLineAttachment: Codable, Sendable {
    public var byteSize: Int?
    public var contentType: String?
    public var downloadUrl: String?
    public var filename: String?
    public var title: String?
    public var url: String?

    public init(
        byteSize: Int? = nil,
        contentType: String? = nil,
        downloadUrl: String? = nil,
        filename: String? = nil,
        title: String? = nil,
        url: String? = nil
    ) {
        self.byteSize = byteSize
        self.contentType = contentType
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.title = title
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: "downloadUrl")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.downloadUrl, forKey: "downloadUrl")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
