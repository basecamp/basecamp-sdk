// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct NotificationSettings: Codable, Sendable {
    public let hideBadgeCounts: Bool
    public let sortPingsFirst: Bool
    public let state: NotificationSettingsState
    public var refreshAt: Date?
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
