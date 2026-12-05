// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct DirectUploadBlob: Codable, Sendable {
    public let byteSize: Int
    public let contentType: String
    public let filename: String

    public init(byteSize: Int, contentType: String, filename: String) {
        self.byteSize = byteSize
        self.contentType = contentType
        self.filename = filename
    }
}
