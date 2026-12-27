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

public struct CampfireLine: Codable, Sendable {
    /// The record's web address, to open in Basecamp or a browser.
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    /// The record's address in the API: JSON, for the SDK. To open the record in
    /// Basecamp or a browser, use `app_url`.
    public let url: String
    public let visibleToClients: Bool
    public var attachments: [CampfireLineAttachment]?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    /// What was said, as HTML: a line typed as plain text comes back escaped. On
    /// a code snippet it is the code itself, not HTML. Absent on an uploaded
    /// file, which is in `attachments`, and on a `/play` sound that shows only a
    /// picture. `title` is the same as plain text, cut to 100 characters.
    public var content: String?
    /// The picture of a `/play` line whose sound has one, sent in place of
    /// `content`. Absent on every other line.
    public var imageUrl: String?
    /// The language of a code line, such as `ruby`. Absent on every other line.
    public var language: String?
    public var original: CampfireLineOriginal?
    /// The ID of the line this one replies to (BC3 #14407). Absent when the line
    /// is not a reply; kept after the quoted line is deleted.
    public var originalId: Int?
    /// The sound a `/play` line plays. Absent on every other line.
    public var soundUrl: String?
    /// The string the line's sender gave when creating it, so a client can match
    /// a line it sent to its own pending copy. Null when there was none
    /// (BC3 #14759).
    public var uuid: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        attachments: [CampfireLineAttachment]? = nil,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        content: String? = nil,
        imageUrl: String? = nil,
        language: String? = nil,
        original: CampfireLineOriginal? = nil,
        originalId: Int? = nil,
        soundUrl: String? = nil,
        uuid: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.attachments = attachments
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.content = content
        self.imageUrl = imageUrl
        self.language = language
        self.original = original
        self.originalId = originalId
        self.soundUrl = soundUrl
        self.uuid = uuid
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.parent = try container.decode(RecordingParent.self, forKey: "parent")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.attachments = try container.decodeIfPresent([CampfireLineAttachment].self, forKey: "attachments")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
        self.language = try container.decodeIfPresent(String.self, forKey: "language")
        self.original = try container.decodeIfPresent(CampfireLineOriginal.self, forKey: "original")
        self.originalId = try container.decodeIfPresent(Int.self, forKey: "originalId")
        self.soundUrl = try container.decodeIfPresent(String.self, forKey: "soundUrl")
        self.uuid = try container.decodeIfPresent(String.self, forKey: "uuid")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.attachments, forKey: "attachments")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
        try container.encodeIfPresent(self.language, forKey: "language")
        try container.encodeIfPresent(self.original, forKey: "original")
        try container.encodeIfPresent(self.originalId, forKey: "originalId")
        try container.encodeIfPresent(self.soundUrl, forKey: "soundUrl")
        try container.encodeIfPresent(self.uuid, forKey: "uuid")
    }
}

extension CampfireLine {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
