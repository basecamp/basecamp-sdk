// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

/// The current user's notification settings.
public struct NotificationSettings: Codable, Sendable {
    /// Whether unread badges leave out the count.
    public let hideBadgeCounts: Bool
    /// Whether Pings sort above other notifications.
    public let sortPingsFirst: Bool
    public let state: NotificationSettingsState
    /// When the current snooze or off-hours period ends, and so when to read the
    /// settings again. Absent when neither is running.
    public var refreshAt: Date?
    /// Seconds until `refresh_at`, rounded up. Sent only with it.
    public var refreshIn: Int32?

    public init(
        hideBadgeCounts: Bool,
        sortPingsFirst: Bool,
        state: NotificationSettingsState,
        refreshAt: Date? = nil,
        refreshIn: Int32? = nil
    ) {
        self.hideBadgeCounts = hideBadgeCounts
        self.sortPingsFirst = sortPingsFirst
        self.state = state
        self.refreshAt = refreshAt
        self.refreshIn = refreshIn
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.hideBadgeCounts = try container.decode(Bool.self, forKey: "hideBadgeCounts")
        self.sortPingsFirst = try container.decode(Bool.self, forKey: "sortPingsFirst")
        self.state = try container.decode(NotificationSettingsState.self, forKey: "state")
        self.refreshAt = try container.decodeWireInstantIfPresent(forKey: "refreshAt")
        self.refreshIn = try container.decodeIfPresent(Int32.self, forKey: "refreshIn")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.hideBadgeCounts, forKey: "hideBadgeCounts")
        try container.encode(self.sortPingsFirst, forKey: "sortPingsFirst")
        try container.encode(self.state, forKey: "state")
        try container.encodeWireInstantIfPresent(self.refreshAt, forKey: "refreshAt")
        try container.encodeIfPresent(self.refreshIn, forKey: "refreshIn")
    }
}
