// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The team on a project: how many there are, and the first few to draw.
public struct ProjectTeam: Codable, Sendable {
    /// Everyone on the team, however many `sample` holds.
    public let count: Int32
    /// The first people on the team, up to 20. ListProjectPeople pages through
    /// everyone with access to the project, its clients included.
    public let sample: [ProjectTeamPerson]

    public init(count: Int32, sample: [ProjectTeamPerson]) {
        self.count = count
        self.sample = sample
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.count = try container.decode(Int32.self, forKey: "count")
        self.sample = try container.decode([ProjectTeamPerson].self, forKey: "sample")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.count, forKey: "count")
        try container.encode(self.sample, forKey: "sample")
    }
}
