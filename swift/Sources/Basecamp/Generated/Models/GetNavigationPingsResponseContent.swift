// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct GetNavigationPingsResponseContent: Codable, Sendable {
    /// Every unread Ping.
    public let unreads: [NavigationPingUnread]
    /// The most recently active Pings, up to limit. Absent when there are none.
    public var recents: [NavigationPingRecent]?

    public init(unreads: [NavigationPingUnread], recents: [NavigationPingRecent]? = nil) {
        self.unreads = unreads
        self.recents = recents
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.unreads = try container.decode([NavigationPingUnread].self, forKey: "unreads")
        self.recents = try container.decodeIfPresent([NavigationPingRecent].self, forKey: "recents")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.unreads, forKey: "unreads")
        try container.encodeIfPresent(self.recents, forKey: "recents")
    }
}
