// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The people on a project, by group, for drawing a row of avatars. Only the
/// team is sent: the project's clients are not in it. Absent on BC4.
public struct ProjectPeople: Codable, Sendable {
    public let team: ProjectTeam

    public init(team: ProjectTeam) {
        self.team = team
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.team = try container.decode(ProjectTeam.self, forKey: "team")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.team, forKey: "team")
    }
}
