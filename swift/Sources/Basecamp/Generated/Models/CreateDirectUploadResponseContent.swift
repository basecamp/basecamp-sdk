// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct CreateDirectUploadResponseContent: Codable, Sendable {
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
}
