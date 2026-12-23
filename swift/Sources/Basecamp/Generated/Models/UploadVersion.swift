// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// A version event for an upload, from GET /uploads/{id}/versions.json.
///
/// `action` is one of `created`, `active` (the upload's publication) or `blob_changed`
/// (a file replacement). To list the file's PAST versions, select entries that carry
/// an `upload` whose `current` is false — the original file arrives as `created` or
/// `active`, never `blob_changed`, so filtering on that action drops the original
/// and keeps the current file instead. This is an Event plus the file it recorded, rendered by its own
/// partial rather than the shared event one, so upload fields don't leak onto todo,
/// message and card events.
public struct UploadVersion: Codable, Sendable {
    public let action: String
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let recordingId: Int
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var details: EventDetails?
    public var upload: UploadVersionFile?

    public init(
        action: String,
        createdAt: Date,
        creator: Person,
        id: Int,
        recordingId: Int,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        details: EventDetails? = nil,
        upload: UploadVersionFile? = nil
    ) {
        self.action = action
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.recordingId = recordingId
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.details = details
        self.upload = upload
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.action = try container.decode(String.self, forKey: "action")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.recordingId = try container.decode(Int.self, forKey: "recordingId")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.details = try container.decodeIfPresent(EventDetails.self, forKey: "details")
        self.upload = try container.decodeIfPresent(UploadVersionFile.self, forKey: "upload")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.action, forKey: "action")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.recordingId, forKey: "recordingId")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.details, forKey: "details")
        try container.encodeIfPresent(self.upload, forKey: "upload")
    }
}
