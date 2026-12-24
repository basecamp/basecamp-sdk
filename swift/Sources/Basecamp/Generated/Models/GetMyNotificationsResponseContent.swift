// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct GetMyNotificationsResponseContent: Codable, Sendable {
    /// Items the user has saved with Bubble Up (BC5 addition). Roughly the
    /// successor to `memories` but with optional scheduling — see
    /// `scheduled_bubble_ups` for the time-deferred subset.
    public let bubbleUps: [BasecampNotification]
    /// Total number of current bubble-ups, for notification UI counts
    /// (independent of the `limit_bubble_ups` cap on the `bubble_ups` array).
    public let bubbleUpsCount: Int32
    /// Legacy "save forever" collection. Permanently `[]` on BC5 by documented
    /// contract (`doc/api/sections/my_notifications.md`, codified by BC3 #11628):
    /// an always-empty placeholder superseded by `bubble_ups`. BC4 (the `four`
    /// branch) still populates it — an accepted BC4→BC5 subtractive delta
    /// recorded in `spec/api-gaps/memories-emptied-regression.md`. New
    /// integrations should use `bubble_ups` / `scheduled_bubble_ups` and must
    /// not rely on `memories` on BC5.
    public let memories: [BasecampNotification]
    public let reads: [BasecampNotification]
    /// Total number of scheduled bubble-ups, for notification UI counts
    /// (present even when `limit_bubble_ups` omits the `scheduled_bubble_ups`
    /// array).
    public let scheduledBubbleUpsCount: Int32
    public let unreads: [BasecampNotification]
    /// Bubble Ups scheduled to resurface in the future (BC5 addition).
    public var scheduledBubbleUps: [BasecampNotification]?

    public init(
        bubbleUps: [BasecampNotification],
        bubbleUpsCount: Int32,
        memories: [BasecampNotification],
        reads: [BasecampNotification],
        scheduledBubbleUpsCount: Int32,
        unreads: [BasecampNotification],
        scheduledBubbleUps: [BasecampNotification]? = nil
    ) {
        self.bubbleUps = bubbleUps
        self.bubbleUpsCount = bubbleUpsCount
        self.memories = memories
        self.reads = reads
        self.scheduledBubbleUpsCount = scheduledBubbleUpsCount
        self.unreads = unreads
        self.scheduledBubbleUps = scheduledBubbleUps
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bubbleUps = try container.decode([BasecampNotification].self, forKey: "bubbleUps")
        self.bubbleUpsCount = try container.decode(Int32.self, forKey: "bubbleUpsCount")
        self.memories = try container.decode([BasecampNotification].self, forKey: "memories")
        self.reads = try container.decode([BasecampNotification].self, forKey: "reads")
        self.scheduledBubbleUpsCount = try container.decode(Int32.self, forKey: "scheduledBubbleUpsCount")
        self.unreads = try container.decode([BasecampNotification].self, forKey: "unreads")
        self.scheduledBubbleUps = try container.decodeIfPresent([BasecampNotification].self, forKey: "scheduledBubbleUps")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bubbleUps, forKey: "bubbleUps")
        try container.encode(self.bubbleUpsCount, forKey: "bubbleUpsCount")
        try container.encode(self.memories, forKey: "memories")
        try container.encode(self.reads, forKey: "reads")
        try container.encode(self.scheduledBubbleUpsCount, forKey: "scheduledBubbleUpsCount")
        try container.encode(self.unreads, forKey: "unreads")
        try container.encodeIfPresent(self.scheduledBubbleUps, forKey: "scheduledBubbleUps")
    }
}
