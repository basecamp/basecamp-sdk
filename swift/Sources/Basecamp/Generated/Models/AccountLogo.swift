// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct AccountLogo: Codable, Sendable {
    public var url: String?

    public init(url: String? = nil) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
