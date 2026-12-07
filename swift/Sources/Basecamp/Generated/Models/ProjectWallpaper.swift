// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct ProjectWallpaper: Codable, Sendable {
    public let mode: String
    public let url: String

    public init(mode: String, url: String) {
        self.mode = mode
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.mode = try container.decode(String.self, forKey: "mode")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.mode, forKey: "mode")
        try container.encode(self.url, forKey: "url")
    }
}
