// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCard
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodoBucket

public struct CreateCardRequest: Codable, Sendable {
    /// People to assign to the new card. BC3 keeps only the ids it finds among
    /// the card table's reachable people and silently drops the rest.
    public var assigneeIds: [Int]?
    public var content: String?
    public var dueOn: String?
    /// Notify the people assigned through assignee_ids. Off unless true.
    public var notify: Bool?
    public let title: String

    public init(
        assigneeIds: [Int]? = nil,
        content: String? = nil,
        dueOn: String? = nil,
        notify: Bool? = nil,
        title: String
    ) {
        self.assigneeIds = assigneeIds
        self.content = content
        self.dueOn = dueOn
        self.notify = notify
        self.title = title
    }
}
