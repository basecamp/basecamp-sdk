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
    /// The words after the chatbot's name, such as "beta" in "!deploy beta".
    /// Only used with a `type` of `integration_command`.
    public var command: String?
    /// The message. Required unless `type` is `upload`, which ignores it.
    public var content: String?
    public var contentType: String?
    /// The part of the original line being replied to, kept with the reply.
    /// Only used with `original_id`.
    public var excerpt: String?
    /// The label of a line of files, such as "2 images". Required with a `type`
    /// of `upload`, and only used with it.
    public var name: String?
    /// The ID of the line this one replies to. It must be a line in the same
    /// Campfire (or Ping) that is not trashed or deleted, or the create answers
    /// 422 (BC3 #14461).
    public var originalId: Int?
    /// The chatbot's name. Required with a `type` of `integration_command`, and
    /// only used with it. `content` is then the message as typed, such as
    /// "!deploy beta".
    public var serviceName: String?
    /// The `attachable_sgid` of each file, from CreateAttachment. Only used with
    /// a `type` of `upload`. A file that can't be used is left off; when none
    /// can, the create answers 422.
    public var sgid: [String]?
    /// What to post, when it isn't text: `upload` for one line of files already
    /// uploaded, or `integration_command` for a chatbot's command. Leave it out
    /// for text.
    public var type: String?
    /// A unique string the caller generates for this line, up to 255
    /// characters. Repeating a create with the same `uuid` and `content_type`
    /// answers 201 with the line the first attempt created, instead of creating
    /// another; lines are matched per person within a Campfire for one day.
    /// While the first attempt is still running, a repeat can answer 422; send
    /// it again. Without a `uuid`, every request creates a line.
    public var uuid: String?

    public init(
        command: String? = nil,
        content: String? = nil,
        contentType: String? = nil,
        excerpt: String? = nil,
        name: String? = nil,
        originalId: Int? = nil,
        serviceName: String? = nil,
        sgid: [String]? = nil,
        type: String? = nil,
        uuid: String? = nil
    ) {
        self.command = command
        self.content = content
        self.contentType = contentType
        self.excerpt = excerpt
        self.name = name
        self.originalId = originalId
        self.serviceName = serviceName
        self.sgid = sgid
        self.type = type
        self.uuid = uuid
    }
}
