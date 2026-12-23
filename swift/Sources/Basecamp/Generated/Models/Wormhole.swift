// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedTodoBucket

/// A wormhole is a standing shortcut from this card table to a column on another
/// card table, usually in another project, and the only way to move a card across
/// projects. It carries the full recording representation
/// plus the destination-linkage fields. The wormhole's own `url`/`app_url`/`parent`
/// point at the *source* board; `destination_url` is the only field identifying
/// the destination column.
public struct Wormhole: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    /// Wormhole color; always emitted on the wire (`json.color recording.color`),
    /// `null` when unset. Like destination_url, `@required` models the presence and
    /// the nullability is layered on in the OpenAPI (smithy-build.json jsonAdd ->
    /// type: ["string","null"]). Go types it *string because the value is nullable,
    /// not because it is optional — the field is @required and carries no omitempty.
    public let color: String?
    public let createdAt: Date
    public let creator: Person
    /// URL of the destination column; always present on the wire, `null` for an
    /// unlinked wormhole. `@required` models the presence; the nullability of the
    /// value is layered on in the OpenAPI (smithy-build.json jsonAdd -> type:
    /// ["string","null"]) since Smithy has no native
    /// required-and-nullable — exactly the SearchType.key treatment. SDKs model it
    /// as required-but-nullable (`string | null`, not `string | null | undefined`).
    public let destinationUrl: String?
    public let id: Int
    public let inheritsStatus: Bool
    /// True only while the destination column, its board, and its bucket are all
    /// active; false once the destination is unlinked. Always emitted.
    public let linked: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        color: String?,
        createdAt: Date,
        creator: Person,
        destinationUrl: String?,
        id: Int,
        inheritsStatus: Bool,
        linked: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.color = color
        self.createdAt = createdAt
        self.creator = creator
        self.destinationUrl = destinationUrl
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.linked = linked
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.color = try container.decode(String?.self, forKey: "color")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.destinationUrl = try container.decode(String?.self, forKey: "destinationUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.linked = try container.decode(Bool.self, forKey: "linked")
        self.parent = try container.decode(RecordingParent.self, forKey: "parent")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.color, forKey: "color")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.destinationUrl, forKey: "destinationUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.linked, forKey: "linked")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
    }
}

extension Wormhole {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
