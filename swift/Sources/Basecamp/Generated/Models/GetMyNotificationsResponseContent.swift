// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct GetMyNotificationsResponseContent: Codable, Sendable {
    /// Total number of current bubble-ups, for notification UI counts
    /// (independent of the `limit_bubble_ups` cap on the `bubble_ups` array).
    public let bubbleUpsCount: Int32
    /// Total number of scheduled bubble-ups, for notification UI counts
    /// (present even when `limit_bubble_ups` omits the `scheduled_bubble_ups`
    /// array).
    public let scheduledBubbleUpsCount: Int32
    /// Items the user has saved with Bubble Up (BC5 addition). Roughly the
    /// successor to `memories` but with optional scheduling — see
    /// `scheduled_bubble_ups` for the time-deferred subset.
    public var bubbleUps: [BasecampNotification]?
    /// Legacy "save forever" collection. Permanently `[]` on BC5 by documented
    /// contract (`doc/api/sections/my_notifications.md`, codified by BC3 #11628):
    /// an always-empty placeholder superseded by `bubble_ups`. BC4 (the `four`
    /// branch) still populates it — an accepted BC4→BC5 subtractive delta
    /// recorded in `spec/api-gaps/memories-emptied-regression.md`. New
    /// integrations should use `bubble_ups` / `scheduled_bubble_ups` and must
    /// not rely on `memories` on BC5.
    public var memories: [BasecampNotification]?
    public var reads: [BasecampNotification]?
    /// Bubble Ups scheduled to resurface in the future (BC5 addition).
    public var scheduledBubbleUps: [BasecampNotification]?
    public var unreads: [BasecampNotification]?

    public init(
        bubbleUpsCount: Int32,
        scheduledBubbleUpsCount: Int32,
        bubbleUps: [BasecampNotification]? = nil,
        memories: [BasecampNotification]? = nil,
        reads: [BasecampNotification]? = nil,
        scheduledBubbleUps: [BasecampNotification]? = nil,
        unreads: [BasecampNotification]? = nil
    ) {
        self.bubbleUpsCount = bubbleUpsCount
        self.scheduledBubbleUpsCount = scheduledBubbleUpsCount
        self.bubbleUps = bubbleUps
        self.memories = memories
        self.reads = reads
        self.scheduledBubbleUps = scheduledBubbleUps
        self.unreads = unreads
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bubbleUpsCount = try container.decode(Int32.self, forKey: "bubbleUpsCount")
        self.scheduledBubbleUpsCount = try container.decode(Int32.self, forKey: "scheduledBubbleUpsCount")
        self.bubbleUps = try container.decodeIfPresent([BasecampNotification].self, forKey: "bubbleUps")
        self.memories = try container.decodeIfPresent([BasecampNotification].self, forKey: "memories")
        self.reads = try container.decodeIfPresent([BasecampNotification].self, forKey: "reads")
        self.scheduledBubbleUps = try container.decodeIfPresent([BasecampNotification].self, forKey: "scheduledBubbleUps")
        self.unreads = try container.decodeIfPresent([BasecampNotification].self, forKey: "unreads")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bubbleUpsCount, forKey: "bubbleUpsCount")
        try container.encode(self.scheduledBubbleUpsCount, forKey: "scheduledBubbleUpsCount")
        try container.encodeIfPresent(self.bubbleUps, forKey: "bubbleUps")
        try container.encodeIfPresent(self.memories, forKey: "memories")
        try container.encodeIfPresent(self.reads, forKey: "reads")
        try container.encodeIfPresent(self.scheduledBubbleUps, forKey: "scheduledBubbleUps")
        try container.encodeIfPresent(self.unreads, forKey: "unreads")
    }
}
