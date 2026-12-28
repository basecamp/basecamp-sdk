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
    /// The `content_version` of the read this update is based on. When the
    /// comment has been edited since, Basecamp answers 409
    /// (ContentVersionConflictError) and saves nothing. Send the version you read,
    /// never one fetched just to send: a fresh version always matches, and the
    /// update then erases the edit it should have stopped at. Omitted, the update
    /// goes through unchecked.
    public var contentVersion: String?

    public init(content: String, contentVersion: String? = nil) {
        self.content = content
        self.contentVersion = contentVersion
    }
}
