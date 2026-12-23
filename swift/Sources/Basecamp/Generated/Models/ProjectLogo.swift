// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The project's logo, included only in single-project responses when attached.
/// Project lists and home responses omit it. Absent logos omit this member, not null.
public struct ProjectLogo: Codable, Sendable {
    /// An authenticated API-host URL that redirects to storage, not a public image link.
    /// Use the SDK's authenticated download helper rather than an image element.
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
