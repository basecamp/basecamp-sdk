// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CreateEmbedRequest: Codable, Sendable {
    /// The URL of the content to embed.
    public let url: String

    public init(url: String) {
        self.url = url
    }
}
