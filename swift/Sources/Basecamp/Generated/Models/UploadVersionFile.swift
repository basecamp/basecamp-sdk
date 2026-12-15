// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct UploadVersionFile: Codable, Sendable {
    public let appDownloadUrl: String
    public let current: Bool
    public let downloadUrl: String
    public let filename: String
    public var byteSize: Int?
    public var contentType: String?

    public init(
        appDownloadUrl: String,
        current: Bool,
        downloadUrl: String,
        filename: String,
        byteSize: Int? = nil,
        contentType: String? = nil
    ) {
        self.appDownloadUrl = appDownloadUrl
        self.current = current
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.byteSize = byteSize
        self.contentType = contentType
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appDownloadUrl = try container.decode(String.self, forKey: "appDownloadUrl")
        self.current = try container.decode(Bool.self, forKey: "current")
        self.downloadUrl = try container.decode(String.self, forKey: "downloadUrl")
        self.filename = try container.decode(String.self, forKey: "filename")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appDownloadUrl, forKey: "appDownloadUrl")
        try container.encode(self.current, forKey: "current")
        try container.encode(self.downloadUrl, forKey: "downloadUrl")
        try container.encode(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
    }
}
