// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The project's wallpaper, included only in single-project responses when attached.
/// Project lists and home responses omit it.
public struct ProjectWallpaper: Codable, Sendable {
    /// fill|tile
    public let mode: String
    /// An authenticated API-host URL that redirects to the wallpaper image in storage, not a public image link.
    /// Use the SDK's authenticated download helper instead of placing this URL directly in an image element.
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
