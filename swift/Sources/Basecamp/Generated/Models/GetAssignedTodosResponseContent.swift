// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTimelineEvent
import BasecampSharedTodo
import BasecampSharedTodoBucket

public struct GetAssignedTodosResponseContent: Codable, Sendable {
    public var groupedBy: String?
    public var person: Person?
    public var todos: [Todo]?

    public init(groupedBy: String? = nil, person: Person? = nil, todos: [Todo]? = nil) {
        self.groupedBy = groupedBy
        self.person = person
        self.todos = todos
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.groupedBy = try container.decodeIfPresent(String.self, forKey: "groupedBy")
        self.person = try container.decodeIfPresent(Person.self, forKey: "person")
        self.todos = try container.decodeIfPresent([Todo].self, forKey: "todos")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.groupedBy, forKey: "groupedBy")
        try container.encodeIfPresent(self.person, forKey: "person")
        try container.encodeIfPresent(self.todos, forKey: "todos")
    }
}
