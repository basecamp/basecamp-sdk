// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct QuestionAnswerUpdatePayload: Codable, Sendable {
    public let content: String
    public var groupOn: String?

    public init(content: String, groupOn: String? = nil) {
        self.content = content
        self.groupOn = groupOn
    }
}
