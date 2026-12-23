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

/// When an assignable was completed and by whom.
public struct UpcomingAssignableCompletion: Codable, Sendable {
    public let createdAt: Date
    public let creator: UpcomingSchedulePerson

    public init(createdAt: Date, creator: UpcomingSchedulePerson) {
        self.createdAt = createdAt
        self.creator = creator
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(UpcomingSchedulePerson.self, forKey: "creator")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
    }
}
