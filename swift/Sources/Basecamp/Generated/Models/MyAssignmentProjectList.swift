// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

/// One list's slice of a project's assignments. The same list can come again
/// at the start of the next page with the rest of its assignments; merge by
/// `id`, not by `title`.
public struct MyAssignmentProjectList: Codable, Sendable {
    public let appUrl: String
    public let assignments: [MyAssignment]
    public let id: Int
    /// The heading My Tasks shows: `List`, `List: Group` or
    /// `Card table: Column`.
    public let title: String
    /// What `id` is: `Todolist` for a to-do list or a group in one, `Todoset`
    /// for to-dos outside any list, `Kanban::Triage`, `Kanban::NotNowColumn`,
    /// `Kanban::Column` or `Kanban::DoneColumn` for a card table column, or
    /// `Kanban::OnHold` for a column's on hold section.
    public let type: RecordingType

    public init(
        appUrl: String,
        assignments: [MyAssignment],
        id: Int,
        title: String,
        type: RecordingType
    ) {
        self.appUrl = appUrl
        self.assignments = assignments
        self.id = id
        self.title = title
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.assignments = try container.decode([MyAssignment].self, forKey: "assignments")
        self.id = try container.decode(Int.self, forKey: "id")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(RecordingType.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.assignments, forKey: "assignments")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
    }
}
