// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// The event payload delivered to webhook URLs.
/// This is the body of an outbound webhook HTTP request.
/// Also appears as the body field in WebhookDelivery.request.
public struct WebhookEvent: Codable, Sendable {
    public var copy: WebhookCopy?
    public var createdAt: Date?
    public var creator: Person?
    public var details: JSONValue?
    public var id: Int?
    public var kind: String?
    public var performedBy: Person?
    public var recording: Recording?

    public init(
        copy: WebhookCopy? = nil,
        createdAt: Date? = nil,
        creator: Person? = nil,
        details: JSONValue? = nil,
        id: Int? = nil,
        kind: String? = nil,
        performedBy: Person? = nil,
        recording: Recording? = nil
    ) {
        self.copy = copy
        self.createdAt = createdAt
        self.creator = creator
        self.details = details
        self.id = id
        self.kind = kind
        self.performedBy = performedBy
        self.recording = recording
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.copy = try container.decodeIfPresent(WebhookCopy.self, forKey: "copy")
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: "createdAt")
        self.creator = try container.decodeIfPresent(Person.self, forKey: "creator")
        self.details = try container.decodeIfPresent(JSONValue.self, forKey: "details")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.kind = try container.decodeIfPresent(String.self, forKey: "kind")
        self.performedBy = try container.decodeIfPresent(Person.self, forKey: "performedBy")
        self.recording = try container.decodeIfPresent(Recording.self, forKey: "recording")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.copy, forKey: "copy")
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: "createdAt")
        try container.encodeIfPresent(self.creator, forKey: "creator")
        try container.encodeIfPresent(self.details, forKey: "details")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.kind, forKey: "kind")
        try container.encodeIfPresent(self.performedBy, forKey: "performedBy")
        try container.encodeIfPresent(self.recording, forKey: "recording")
    }
}
