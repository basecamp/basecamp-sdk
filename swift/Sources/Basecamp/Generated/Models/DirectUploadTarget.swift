// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct DirectUploadTarget: Codable, Sendable {
    public let headers: DirectUploadHeaders
    public let url: String

    public init(headers: DirectUploadHeaders, url: String) {
        self.headers = headers
        self.url = url
    }
}
