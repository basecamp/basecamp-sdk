// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The inbox envelope: `items` and `position` on every 200, `next` while the
/// walk continues.
public struct PollInboxResponseContent: Codable, Sendable {
    public let items: [InboxItem]
    /// Durable inbox position. Persist only after the page's items have been
    /// processed.
    public let position: String
    /// Absolute continuation URL, present only while the walk has more to serve.
    public var next: String?

    public init(items: [InboxItem], position: String, next: String? = nil) {
        self.items = items
        self.position = position
        self.next = next
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.items = try container.decode([InboxItem].self, forKey: "items")
        self.position = try container.decode(String.self, forKey: "position")
        self.next = try container.decodeIfPresent(String.self, forKey: "next")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.items, forKey: "items")
        try container.encode(self.position, forKey: "position")
        try container.encodeIfPresent(self.next, forKey: "next")
    }
}
