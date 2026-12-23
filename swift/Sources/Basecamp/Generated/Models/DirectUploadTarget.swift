// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Where to send a direct upload's file: the URL on the host the direct upload
/// was created on, and the headers to send with it.
public struct DirectUploadTarget: Codable, Sendable {
    public let headers: DirectUploadHeaders
    public let url: String

    public init(headers: DirectUploadHeaders, url: String) {
        self.headers = headers
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.headers = try container.decode(DirectUploadHeaders.self, forKey: "headers")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.headers, forKey: "headers")
        try container.encode(self.url, forKey: "url")
    }
}
