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
import BasecampSharedTodoBucket

public struct UpdateScheduleSettingsRequest: Codable, Sendable {
    public let includeDueAssignments: Bool

    public init(includeDueAssignments: Bool) {
        self.includeDueAssignments = includeDueAssignments
    }
}
