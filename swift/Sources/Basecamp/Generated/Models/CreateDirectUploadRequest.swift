// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct CreateDirectUploadRequest: Codable, Sendable {
    public let blob: DirectUploadBlob

    public init(blob: DirectUploadBlob) {
        self.blob = blob
    }
}
