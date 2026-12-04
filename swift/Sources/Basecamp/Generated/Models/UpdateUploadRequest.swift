// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct UpdateUploadRequest: Codable, Sendable {
    public var baseName: String?
    public var description: String?

    public init(baseName: String? = nil, description: String? = nil) {
        self.baseName = baseName
        self.description = description
    }
}
