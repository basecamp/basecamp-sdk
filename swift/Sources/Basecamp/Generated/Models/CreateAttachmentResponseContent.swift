// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CreateAttachmentResponseContent: Codable, Sendable {
    public var attachableSgid: String?

    public init(attachableSgid: String? = nil) {
        self.attachableSgid = attachableSgid
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.attachableSgid = try container.decodeIfPresent(String.self, forKey: "attachableSgid")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.attachableSgid, forKey: "attachableSgid")
    }
}
