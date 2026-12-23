// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

/// A person as bc3's `people/_person_minimal.json.jbuilder` renders them —
/// the same three-key partial behind UpcomingSchedulePerson and
/// OutOfOfficePerson. All three keys are emitted unconditionally, so all
/// three are required.
public struct MyAssignmentAssignee: Codable, Sendable {
    public let avatarUrl: String
    public let id: Int
    public let name: String

    public init(avatarUrl: String, id: Int, name: String) {
        self.avatarUrl = avatarUrl
        self.id = id
        self.name = name
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.avatarUrl = try container.decode(String.self, forKey: "avatarUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.avatarUrl, forKey: "avatarUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
    }
}
