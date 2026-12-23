// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CreateDirectUploadResponseContent: Codable, Sendable {
    /// The sgid to upload the file to, and to embed the attachment by. It can
    /// upload the file for 24 hours, and never expires as an embed handle.
    public let attachableSgid: String
    public let directUpload: DirectUploadTarget
    public let id: Int
    public var byteSize: Int?
    public var contentType: String?
    public var filename: String?
    public var previewStatusUrl: String?
    public var previewable: Bool?

    public init(
        attachableSgid: String,
        directUpload: DirectUploadTarget,
        id: Int,
        byteSize: Int? = nil,
        contentType: String? = nil,
        filename: String? = nil,
        previewStatusUrl: String? = nil,
        previewable: Bool? = nil
    ) {
        self.attachableSgid = attachableSgid
        self.directUpload = directUpload
        self.id = id
        self.byteSize = byteSize
        self.contentType = contentType
        self.filename = filename
        self.previewStatusUrl = previewStatusUrl
        self.previewable = previewable
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.attachableSgid = try container.decode(String.self, forKey: "attachableSgid")
        self.directUpload = try container.decode(DirectUploadTarget.self, forKey: "directUpload")
        self.id = try container.decode(Int.self, forKey: "id")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.previewStatusUrl = try container.decodeIfPresent(String.self, forKey: "previewStatusUrl")
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: "previewable")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.attachableSgid, forKey: "attachableSgid")
        try container.encode(self.directUpload, forKey: "directUpload")
        try container.encode(self.id, forKey: "id")
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.previewStatusUrl, forKey: "previewStatusUrl")
        try container.encodeIfPresent(self.previewable, forKey: "previewable")
    }
}
