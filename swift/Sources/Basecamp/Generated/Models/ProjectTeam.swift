// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct ProjectTeam: Codable, Sendable {
    public let count: Int32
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
