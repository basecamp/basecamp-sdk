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

public struct CreateCommentRequest: Codable, Sendable {
    public let content: String
    /// The part of the original comment being replied to, as plain text, kept
    /// with the reply and shown instead of the whole original. Basecamp stores it
    /// as sent, without checking that the original contains it. Only used with
    /// `original_id`.
    public var excerpt: String?
    /// The ID of the comment this one replies to. It must be another comment on
    /// the same recording that is not trashed or deleted, or the create answers
    /// 404 and posts nothing (BC3 #14768).
    public var originalId: Int?

    public init(content: String, excerpt: String? = nil, originalId: Int? = nil) {
        self.content = content
        self.excerpt = excerpt
        self.originalId = originalId
    }
}
