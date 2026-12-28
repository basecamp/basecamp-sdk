// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CreateLinkPreviewRequest: Codable, Sendable {
    /// The address of the page.
    public let url: String

    public init(url: String) {
        self.url = url
    }
}
