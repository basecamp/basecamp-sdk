// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore
import BasecampMyAssignments
import BasecampPings

public struct GetNavigationPingsResponseContent: Codable, Sendable {
    public let unreads: [NavigationPingUnread]
    public var recents: [NavigationPingRecent]?

    public init(unreads: [NavigationPingUnread], recents: [NavigationPingRecent]? = nil) {
        self.unreads = unreads
        self.recents = recents
    }
}
