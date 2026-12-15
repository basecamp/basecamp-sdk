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
    public let assigneeId: String

    public init(assigneeId: String) {
        self.assigneeId = assigneeId
    }
}
