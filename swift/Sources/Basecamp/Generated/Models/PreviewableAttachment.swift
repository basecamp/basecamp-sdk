// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct PreviewableAttachment: Codable, Sendable {
    public var appUrl: String?
    public var contentType: String?
    public var filename: String?
    public var filesize: Int?
    public var height: Int32?
    public var id: Int?
    public var url: String?
    public var width: Int32?

    public init(
        appUrl: String? = nil,
        contentType: String? = nil,
        filename: String? = nil,
        filesize: Int? = nil,
        height: Int32? = nil,
        id: Int? = nil,
        url: String? = nil,
        width: Int32? = nil
    ) {
        self.appUrl = appUrl
        self.contentType = contentType
        self.filename = filename
        self.filesize = filesize
        self.height = height
        self.id = id
        self.url = url
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.filesize = try container.decodeIfPresent(Int.self, forKey: "filesize")
        self.height = try container.decodeIfPresent(Int32.self, forKey: "height")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
        self.width = try container.decodeIfPresent(Int32.self, forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.filesize, forKey: "filesize")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.url, forKey: "url")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}
