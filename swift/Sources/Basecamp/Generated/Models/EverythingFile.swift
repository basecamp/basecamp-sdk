// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCard
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket

/// A single item in the /files.json feed. An optional-field superset over three
/// wire variants — a full Upload recording, a Basecamp Document recording, and a
/// rich-text attachment wrapped in a recording envelope (distinguished by
/// `attachable_sgid` and blob metadata). Every field is optional; a given
/// instance populates only the fields of the variant it represents. Unknown
/// fields are ignored by every SDK decoder, so the superset need not enumerate
/// every field of the Upload/Document recordings.
public struct EverythingFile: Codable, Sendable {
    public var appDownloadUrl: String?
    public var appUrl: String?
    /// Present on the rich-text attachment variant: signed global id of the
    /// attachment (uploads/documents omit it).
    public var attachableSgid: String?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var bucket: RecordingBucket?
    public var byteSize: Int?
    /// Color label in Docs & Files, on the Upload and Document variants: white,
    /// red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Null
    /// and white both mean no label (BC3 #14775). Attachments omit it.
    public var color: String?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    /// Rich-text body of the Document variant (uploads/attachments omit it).
    public var content: String?
    public var contentAttachments: [RichTextAttachment]?
    public var contentType: String?
    /// Present on a document (BC3 #15108): see `Document.content_version`.
    public var contentVersion: String?
    public var createdAt: Date?
    public var creator: Person?
    /// Rich-text description (upload/document variants).
    public var description: String?
    public var descriptionAttachments: [RichTextAttachment]?
    public var downloadUrl: String?
    public var filename: String?
    /// Pixel height; null for non-image blobs and may be float-spelled (1024.0).
    public var height: Int32?
    /// Recording (Upload/Document) or attachment id.
    public var id: Int?
    public var inheritsStatus: Bool?
    public var parent: RecordingParent?
    public var position: Int32?
    /// URL of a full-size preview image of the file (attachment variant only).
    public var previewUrl: String?
    /// Whether Basecamp can draw a preview of the file. Attachment variant only;
    /// uploads and documents omit it.
    public var previewable: Bool?
    public var status: RecordingStatus?
    public var subscriptionUrl: String?
    /// URL of a thumbnail image of the file, sized for a card (attachment variant
    /// only).
    public var thumbnailUrl: String?
    public var title: String?
    /// "Upload", "Document", or "Attachment".
    public var type: String?
    public var updatedAt: Date?
    public var url: String?
    public var visibleToClients: Bool?
    /// Pixel width; null for non-image blobs and may be float-spelled (1024.0).
    public var width: Int32?

    public init(
        appDownloadUrl: String? = nil,
        appUrl: String? = nil,
        attachableSgid: String? = nil,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        bucket: RecordingBucket? = nil,
        byteSize: Int? = nil,
        color: String? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        content: String? = nil,
        contentAttachments: [RichTextAttachment]? = nil,
        contentType: String? = nil,
        contentVersion: String? = nil,
        createdAt: Date? = nil,
        creator: Person? = nil,
        description: String? = nil,
        descriptionAttachments: [RichTextAttachment]? = nil,
        downloadUrl: String? = nil,
        filename: String? = nil,
        height: Int32? = nil,
        id: Int? = nil,
        inheritsStatus: Bool? = nil,
        parent: RecordingParent? = nil,
        position: Int32? = nil,
        previewUrl: String? = nil,
        previewable: Bool? = nil,
        status: RecordingStatus? = nil,
        subscriptionUrl: String? = nil,
        thumbnailUrl: String? = nil,
        title: String? = nil,
        type: String? = nil,
        updatedAt: Date? = nil,
        url: String? = nil,
        visibleToClients: Bool? = nil,
        width: Int32? = nil
    ) {
        self.appDownloadUrl = appDownloadUrl
        self.appUrl = appUrl
        self.attachableSgid = attachableSgid
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.bucket = bucket
        self.byteSize = byteSize
        self.color = color
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.content = content
        self.contentAttachments = contentAttachments
        self.contentType = contentType
        self.contentVersion = contentVersion
        self.createdAt = createdAt
        self.creator = creator
        self.description = description
        self.descriptionAttachments = descriptionAttachments
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.height = height
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.position = position
        self.previewUrl = previewUrl
        self.previewable = previewable
        self.status = status
        self.subscriptionUrl = subscriptionUrl
        self.thumbnailUrl = thumbnailUrl
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appDownloadUrl = try container.decodeIfPresent(String.self, forKey: "appDownloadUrl")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.attachableSgid = try container.decodeIfPresent(String.self, forKey: "attachableSgid")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.bucket = try container.decodeIfPresent(RecordingBucket.self, forKey: "bucket")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.contentAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "contentAttachments")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.contentVersion = try container.decodeIfPresent(String.self, forKey: "contentVersion")
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: "createdAt")
        self.creator = try container.decodeIfPresent(Person.self, forKey: "creator")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.descriptionAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: "downloadUrl")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.inheritsStatus = try container.decodeIfPresent(Bool.self, forKey: "inheritsStatus")
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: "parent")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.previewUrl = try container.decodeIfPresent(String.self, forKey: "previewUrl")
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: "previewable")
        self.status = try container.decodeIfPresent(RecordingStatus.self, forKey: "status")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.thumbnailUrl = try container.decodeIfPresent(String.self, forKey: "thumbnailUrl")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.type = try container.decodeIfPresent(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstantIfPresent(forKey: "updatedAt")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
        self.visibleToClients = try container.decodeIfPresent(Bool.self, forKey: "visibleToClients")
        self.width = try container.decodeDimensionIfPresent(forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.appDownloadUrl, forKey: "appDownloadUrl")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.attachableSgid, forKey: "attachableSgid")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.bucket, forKey: "bucket")
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.contentAttachments, forKey: "contentAttachments")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.contentVersion, forKey: "contentVersion")
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: "createdAt")
        try container.encodeIfPresent(self.creator, forKey: "creator")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encodeIfPresent(self.downloadUrl, forKey: "downloadUrl")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encodeIfPresent(self.parent, forKey: "parent")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.previewUrl, forKey: "previewUrl")
        try container.encodeIfPresent(self.previewable, forKey: "previewable")
        try container.encodeIfPresent(self.status, forKey: "status")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeIfPresent(self.thumbnailUrl, forKey: "thumbnailUrl")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.type, forKey: "type")
        try container.encodeWireInstantIfPresent(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.url, forKey: "url")
        try container.encodeIfPresent(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}

extension EverythingFile {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
