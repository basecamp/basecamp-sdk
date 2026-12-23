// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The file a direct upload will receive.
public struct DirectUploadBlob: Codable, Sendable {
    public let byteSize: Int
    public let contentType: String
    public let filename: String

    public init(byteSize: Int, contentType: String, filename: String) {
        self.byteSize = byteSize
        self.contentType = contentType
        self.filename = filename
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.byteSize = try container.decode(Int.self, forKey: "byteSize")
        self.contentType = try container.decode(String.self, forKey: "contentType")
        self.filename = try container.decode(String.self, forKey: "filename")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.byteSize, forKey: "byteSize")
        try container.encode(self.contentType, forKey: "contentType")
        try container.encode(self.filename, forKey: "filename")
    }
}
