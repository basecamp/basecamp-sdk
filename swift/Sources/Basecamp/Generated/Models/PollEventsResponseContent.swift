// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The poll envelope. Every 200 carries `events` and `position`; `next` only
/// while the walk continues.
public struct PollEventsResponseContent: Codable, Sendable {
    /// Up to 100 events, oldest first, strict event-id order. A page may be empty
    /// while the walk crosses history the filters exclude — keep following `next`.
    public let events: [FeedEvent]
    /// Durable position token for resuming later. Persist only after the page's
    /// events have been processed.
    public let position: String
    /// Absolute continuation URL, present only while the current walk has more
    /// to serve; absent means the walk reached its (frozen) head — poll again
    /// later from `position`.
    public var next: String?

    public init(events: [FeedEvent], position: String, next: String? = nil) {
        self.events = events
        self.position = position
        self.next = next
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.events = try container.decode([FeedEvent].self, forKey: "events")
        self.position = try container.decode(String.self, forKey: "position")
        self.next = try container.decodeIfPresent(String.self, forKey: "next")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.events, forKey: "events")
        try container.encode(self.position, forKey: "position")
        try container.encodeIfPresent(self.next, forKey: "next")
    }
}
