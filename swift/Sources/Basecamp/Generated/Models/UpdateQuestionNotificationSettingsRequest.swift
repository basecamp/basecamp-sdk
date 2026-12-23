// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct UpdateQuestionNotificationSettingsRequest: Codable, Sendable {
    /// Whether the authenticated user is asked this question. Omit to leave it unchanged.
    /// Turning it on also subscribes the user unless `subscribed: false` is sent with it.
    public var responding: Bool?
    /// Whether the authenticated user is notified when someone answers. Omit to leave it unchanged.
    public var subscribed: Bool?

    public init(responding: Bool? = nil, subscribed: Bool? = nil) {
        self.responding = responding
        self.subscribed = subscribed
    }
}
