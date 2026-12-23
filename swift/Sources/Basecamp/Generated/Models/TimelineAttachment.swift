// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// A single timeline-event attachment. This is an optional-field superset over
/// two wire variants — a full Upload recording (upload-kind recordings, rendered
/// by BC3's uploads/_upload partial: the complete recording projection + rich-
/// text description + the upload body) and a rich-text attachment/blob partial
/// (all other recordings) — so one element type decodes either. Every field is
/// optional; a given instance populates only the fields of the variant it
/// represents. The upload-recording variant enumerates the full documented
/// projection so no documented field is silently dropped on decode.
public struct TimelineAttachment: Codable, Sendable {
    /// Web download URL (upload-recording variant).
    public var appDownloadUrl: String?
    /// Web URL of the upload recording.
    public var appUrl: String?
    /// Signed global id of the attachable (attachment variant).
    public var attachableSgid: String?
    /// Personal bookmark toggle URL for the current user.
    public var bookmarkUrl: String?
    /// Number of boosts on the recording.
    public var boostsCount: Int32?
    /// API URL for the recording's boosts.
    public var boostsUrl: String?
    public var bucket: TodoBucket?
    /// Size of the file in bytes.
    public var byteSize: Int?
    /// Caption text, if any (attachment variant).
    public var caption: String?
    /// Number of comments on the recording.
    public var commentsCount: Int32?
    /// API URL for the recording's comments.
    public var commentsUrl: String?
    /// MIME type of the file.
    public var contentType: String?
    /// When the upload recording was created.
    public var createdAt: Date?
    public var creator: Person?
    /// Rich-text description of the upload (HTML), when present.
    public var description: String?
    /// Rich-text attachments referenced by the description.
    public var descriptionAttachments: [RichTextAttachment]?
    /// Authenticated download URL for the file.
    public var downloadUrl: String?
    /// Original filename.
    public var filename: String?
    /// Pixel height; null for non-image blobs and may be float-spelled (1024.0).
    public var height: Int32?
    /// Attachment or upload-recording id.
    public var id: Int?
    /// Whether the recording inherits its status from its parent.
    public var inheritsStatus: Bool?
    /// Storage key of the underlying blob (attachment variant).
    public var key: String?
    public var parent: RecordingParent?
    /// Position within its parent; present only when the recording is positioned.
    public var position: Int32?
    /// Full-size preview URL (attachment variant).
    public var previewUrl: String?
    /// Whether the blob can be previewed (attachment variant).
    public var previewable: Bool?
    /// Signed global id of the attachment (attachment variant).
    public var sgid: String?
    /// Publication status of the upload recording (e.g. "active").
    public var status: String?
    /// URL to poll attachment processing status (attachment variant).
    public var statusUrl: String?
    /// Subscription URL; present only when the recording is subscribable.
    public var subscriptionUrl: String?
    /// Thumbnail preview URL (attachment variant).
    public var thumbnailUrl: String?
    /// Title of the upload recording.
    public var title: String?
    /// Recording type, e.g. "Upload" (upload-recording variant).
    public var type: String?
    /// When the upload recording was last updated.
    public var updatedAt: Date?
    /// API URL of the upload recording.
    public var url: String?
    /// Whether the upload recording is visible to clients.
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
        bucket: TodoBucket? = nil,
        byteSize: Int? = nil,
        caption: String? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        contentType: String? = nil,
        createdAt: Date? = nil,
        creator: Person? = nil,
        description: String? = nil,
        descriptionAttachments: [RichTextAttachment]? = nil,
        downloadUrl: String? = nil,
        filename: String? = nil,
        height: Int32? = nil,
        id: Int? = nil,
        inheritsStatus: Bool? = nil,
        key: String? = nil,
        parent: RecordingParent? = nil,
        position: Int32? = nil,
        previewUrl: String? = nil,
        previewable: Bool? = nil,
        sgid: String? = nil,
        status: String? = nil,
        statusUrl: String? = nil,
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
        self.caption = caption
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.contentType = contentType
        self.createdAt = createdAt
        self.creator = creator
        self.description = description
        self.descriptionAttachments = descriptionAttachments
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.height = height
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.key = key
        self.parent = parent
        self.position = position
        self.previewUrl = previewUrl
        self.previewable = previewable
        self.sgid = sgid
        self.status = status
        self.statusUrl = statusUrl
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
        self.bucket = try container.decodeIfPresent(TodoBucket.self, forKey: "bucket")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.caption = try container.decodeIfPresent(String.self, forKey: "caption")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: "createdAt")
        self.creator = try container.decodeIfPresent(Person.self, forKey: "creator")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.descriptionAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: "downloadUrl")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.inheritsStatus = try container.decodeIfPresent(Bool.self, forKey: "inheritsStatus")
        self.key = try container.decodeIfPresent(String.self, forKey: "key")
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: "parent")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.previewUrl = try container.decodeIfPresent(String.self, forKey: "previewUrl")
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: "previewable")
        self.sgid = try container.decodeIfPresent(String.self, forKey: "sgid")
        self.status = try container.decodeIfPresent(String.self, forKey: "status")
        self.statusUrl = try container.decodeIfPresent(String.self, forKey: "statusUrl")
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
        try container.encodeIfPresent(self.caption, forKey: "caption")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: "createdAt")
        try container.encodeIfPresent(self.creator, forKey: "creator")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encodeIfPresent(self.downloadUrl, forKey: "downloadUrl")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encodeIfPresent(self.key, forKey: "key")
        try container.encodeIfPresent(self.parent, forKey: "parent")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.previewUrl, forKey: "previewUrl")
        try container.encodeIfPresent(self.previewable, forKey: "previewable")
        try container.encodeIfPresent(self.sgid, forKey: "sgid")
        try container.encodeIfPresent(self.status, forKey: "status")
        try container.encodeIfPresent(self.statusUrl, forKey: "statusUrl")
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

extension TimelineAttachment {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
