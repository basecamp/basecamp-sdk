// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedBoost
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct UpdateCommentRequest: Codable, Sendable {
    public let content: String

    public init(content: String) {
        self.content = content
    }
}
