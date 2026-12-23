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

public struct AssignCardRequest: Codable, Sendable {
    /// The id of the person to assign, as a string, or `me` for the current
    /// person. Replaces everyone assigned to the card now.
    public let assigneeId: String

    public init(assigneeId: String) {
        self.assigneeId = assigneeId
    }
}
