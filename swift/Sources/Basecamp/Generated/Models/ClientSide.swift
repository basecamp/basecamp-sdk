// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Deprecated: This shape is deprecated since 2024-01: Use Client Visibility feature instead
public struct ClientSide: Codable, Sendable {
    public var appUrl: String?
    public var url: String?

    public init(appUrl: String? = nil, url: String? = nil) {
        self.appUrl = appUrl
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
