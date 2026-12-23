// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRichTextAttachment

/// The writable note payload — the wire body is the nested {note: {content}}
/// envelope, the ProjectConstructionAttributes treatment.
public struct MyNoteAttributes: Codable, Sendable {
    /// The note's rich-text body (HTML).
    public let content: String

    public init(content: String) {
        self.content = content
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.content = try container.decode(String.self, forKey: "content")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.content, forKey: "content")
    }
}
