// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

/// One project's slice of a by-project assignment list. The same project can
/// come again at the start of the next page with the rest of its lists; merge
/// by `id`. Every key is emitted unconditionally, so all are required.
public struct MyAssignmentProject: Codable, Sendable {
    public let appUrl: String
    public let id: Int
    public let lists: [MyAssignmentProjectList]
    public let name: String
    /// Whether the current user starred the project. Always false for an agent.
    public let starred: Bool

    public init(
        appUrl: String,
        id: Int,
        lists: [MyAssignmentProjectList],
        name: String,
        starred: Bool
    ) {
        self.appUrl = appUrl
        self.id = id
        self.lists = lists
        self.name = name
        self.starred = starred
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.lists = try container.decode([MyAssignmentProjectList].self, forKey: "lists")
        self.name = try container.decode(String.self, forKey: "name")
        self.starred = try container.decode(Bool.self, forKey: "starred")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.lists, forKey: "lists")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.starred, forKey: "starred")
    }
}
