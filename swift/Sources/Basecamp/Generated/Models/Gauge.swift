// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct Gauge: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public let updatedAt: Date
    public var appUrl: String?
    public var bookmarkUrl: String?
    public var bucket: RecordingBucket?
    public var creator: Person?
    public var description: String?
    /// Optional (no `@required`): the type-specific partial renders the
    /// companion array only when the gauge has needles (bc3 `if
    /// gauge.any_needles?`), so a needle-less gauge omits the key entirely.
    /// Non-nullable — never served as JSON `null`.
    public var descriptionAttachments: [RichTextAttachment]?
    public var enabled: Bool?
    public var inheritsStatus: Bool?
    public var lastNeedleColor: String?
    public var lastNeedlePosition: Int32?
    /// Emitted alongside the other needle keys (so optional, like them), and
    /// JSON `null` for a gauge whose only needle is its first — there is no
    /// previous position yet. The enhance pass layers `nullable: true` onto the
    /// OpenAPI so the static SDKs type the value as nullable rather than
    /// flattening the first needle's null into a real 0.
    public var previousNeedlePosition: Int32?
    public var status: RecordingStatus?
    public var title: String?
    public var type: String?
    public var url: String?
    public var visibleToClients: Bool?

    public init(
        createdAt: Date,
        id: Int,
        updatedAt: Date,
        appUrl: String? = nil,
        bookmarkUrl: String? = nil,
        bucket: RecordingBucket? = nil,
        creator: Person? = nil,
        description: String? = nil,
        descriptionAttachments: [RichTextAttachment]? = nil,
        enabled: Bool? = nil,
        inheritsStatus: Bool? = nil,
        lastNeedleColor: String? = nil,
        lastNeedlePosition: Int32? = nil,
        previousNeedlePosition: Int32? = nil,
        status: RecordingStatus? = nil,
        title: String? = nil,
        type: String? = nil,
        url: String? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.updatedAt = updatedAt
        self.appUrl = appUrl
        self.bookmarkUrl = bookmarkUrl
        self.bucket = bucket
        self.creator = creator
        self.description = description
        self.descriptionAttachments = descriptionAttachments
        self.enabled = enabled
        self.inheritsStatus = inheritsStatus
        self.lastNeedleColor = lastNeedleColor
        self.lastNeedlePosition = lastNeedlePosition
        self.previousNeedlePosition = previousNeedlePosition
        self.status = status
        self.title = title
        self.type = type
        self.url = url
        self.visibleToClients = visibleToClients
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.bucket = try container.decodeIfPresent(RecordingBucket.self, forKey: "bucket")
        self.creator = try container.decodeIfPresent(Person.self, forKey: "creator")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.descriptionAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: "enabled")
        self.inheritsStatus = try container.decodeIfPresent(Bool.self, forKey: "inheritsStatus")
        self.lastNeedleColor = try container.decodeIfPresent(String.self, forKey: "lastNeedleColor")
        self.lastNeedlePosition = try container.decodeIfPresent(Int32.self, forKey: "lastNeedlePosition")
        self.previousNeedlePosition = try container.decodeIfPresent(Int32.self, forKey: "previousNeedlePosition")
        self.status = try container.decodeIfPresent(RecordingStatus.self, forKey: "status")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.type = try container.decodeIfPresent(String.self, forKey: "type")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
        self.visibleToClients = try container.decodeIfPresent(Bool.self, forKey: "visibleToClients")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.bucket, forKey: "bucket")
        try container.encodeIfPresent(self.creator, forKey: "creator")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encodeIfPresent(self.enabled, forKey: "enabled")
        try container.encodeIfPresent(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encodeIfPresent(self.lastNeedleColor, forKey: "lastNeedleColor")
        try container.encodeIfPresent(self.lastNeedlePosition, forKey: "lastNeedlePosition")
        try container.encodeIfPresent(self.previousNeedlePosition, forKey: "previousNeedlePosition")
        try container.encodeIfPresent(self.status, forKey: "status")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.type, forKey: "type")
        try container.encodeIfPresent(self.url, forKey: "url")
        try container.encodeIfPresent(self.visibleToClients, forKey: "visibleToClients")
    }
}

extension Gauge {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
