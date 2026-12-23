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

/// What an upcoming-schedule item is filed under: id and title only, with no
/// `type`, `url` or `app_url`.
///
/// For an assignable, the to-do list, card column or parent to-do. Its title
/// is not always the parent's own: for a to-do inside a grouped list,
/// `todolist_or_group_title` folds in the grandparent list's title as
/// "List: Group".
///
/// For a schedule entry or recurring occurrence, the schedule, under its own
/// title.
public struct UpcomingAssignableParent: Codable, Sendable {
    public let id: Int
    public let title: String

    public init(id: Int, title: String) {
        self.id = id
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.title = try container.decode(String.self, forKey: "title")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.title, forKey: "title")
    }
}
