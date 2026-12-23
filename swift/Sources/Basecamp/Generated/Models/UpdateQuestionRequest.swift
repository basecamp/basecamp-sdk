// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct UpdateQuestionRequest: Codable, Sendable {
    public var schedule: QuestionScheduleInput?
    /// The question text. An update carries a title, a schedule or both.
    public var title: String?

    public init(schedule: QuestionScheduleInput? = nil, title: String? = nil) {
        self.schedule = schedule
        self.title = title
    }
}
