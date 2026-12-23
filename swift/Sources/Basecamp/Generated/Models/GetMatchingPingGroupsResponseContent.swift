// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct GetMatchingPingGroupsResponseContent: Codable, Sendable {
    /// Whether a Ping with exactly these people already exists, the one
    /// CreatePing returns unless `new_group` is true.
    public let forkable: Bool
    /// Other group Pings with all of these people in them.
    public let matches: [PingGroupMatch]

    public init(forkable: Bool, matches: [PingGroupMatch]) {
        self.forkable = forkable
        self.matches = matches
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.forkable = try container.decode(Bool.self, forKey: "forkable")
        self.matches = try container.decode([PingGroupMatch].self, forKey: "matches")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.forkable, forKey: "forkable")
        try container.encode(self.matches, forKey: "matches")
    }
}
