// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct CreateCampfireLineRequest: Codable, Sendable {
    public let content: String
    public var contentType: String?
    /// The part of the original line being replied to, kept with the reply.
    /// Only used with `original_id`.
    public var excerpt: String?
    /// The ID of the line this one replies to. It must be a line in the same
    /// Campfire (or Ping) that is not trashed or deleted, or the create answers
    /// 422 (BC3 #14461).
    public var originalId: Int?
    /// A unique string the caller generates for this line, up to 255
    /// characters. Repeating a create with the same `uuid` and `content_type`
    /// answers 201 with the line the first attempt created, instead of creating
    /// another; lines are matched per person within a Campfire for one day.
    /// While the first attempt is still running, a repeat can answer 422; send
    /// it again. Without a `uuid`, every request creates a line.
    public var uuid: String?

    public init(
        content: String,
        contentType: String? = nil,
        excerpt: String? = nil,
        originalId: Int? = nil,
        uuid: String? = nil
    ) {
        self.content = content
        self.contentType = contentType
        self.excerpt = excerpt
        self.originalId = originalId
        self.uuid = uuid
    }
}
