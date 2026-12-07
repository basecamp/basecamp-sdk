// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct ProjectLogo: Codable, Sendable {
    public let url: String

    public init(url: String) {
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.url, forKey: "url")
    }
}
