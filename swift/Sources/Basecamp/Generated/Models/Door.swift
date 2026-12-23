// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

/// An external link (`Door` recording), as ListDoors, GetDoor, CreateDoor and
/// UpdateDoor render it: the shared recording envelope plus the outside `url`,
/// the `service` struct and `description`. Docked, so it carries no `parent`.
public struct Door: Codable, Sendable {
    public let appUrl: String
    public let bucket: RecordingBucket
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let service: DoorService
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    /// The external link's outside address (e.g. the Figma URL) — NOT this
    /// record's API URL. The door partial renders the shared recording partial
    /// and then `json.(recording.recordable, :url, :service, :description)`,
    /// which overwrites the recording's url key. `app_url` is still this record's
    /// Basecamp URL (a redirector to the outside address).
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    /// Rich-text (HTML) description shown beneath the link.
    public var description: String?
    /// Ordinal position within the project's External links section.
    public var position: Int32?
    public var subscriptionUrl: String?

    public init(
        appUrl: String,
        bucket: RecordingBucket,
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        service: DoorService,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        description: String? = nil,
        position: Int32? = nil,
        subscriptionUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.service = service
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.description = description
        self.position = position
        self.subscriptionUrl = subscriptionUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(RecordingBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.service = try container.decode(DoorService.self, forKey: "service")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.service, forKey: "service")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
    }
}

extension Door {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
