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

public struct UpdateCardRequest: Codable, Sendable {
    public var assigneeIds: [Int]?
    public var content: String?
    public var dueOn: String?
    /// Notify people newly assigned through assignee_ids in this same request.
    /// Off unless true, and has no effect without assignee_ids: people already
    /// assigned are not notified again.
    public var notify: Bool?
    public var title: String?

    public init(
        assigneeIds: [Int]? = nil,
        content: String? = nil,
        dueOn: String? = nil,
        notify: Bool? = nil,
        title: String? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.content = content
        self.dueOn = dueOn
        self.notify = notify
        self.title = title
    }
}
