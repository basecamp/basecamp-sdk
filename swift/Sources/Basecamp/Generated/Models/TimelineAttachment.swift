// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct TimelineAttachment: Codable, Sendable {
    public var appDownloadUrl: String?
    public var appUrl: String?
    public var attachableSgid: String?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var bucket: TodoBucket?
    public var byteSize: Int?
    public var caption: String?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var contentType: String?
    public var createdAt: Date?
    public var creator: Person?
    public var description: String?
    public var descriptionAttachments: [RichTextAttachment]?
    public var downloadUrl: String?
    public var filename: String?
    public var height: Int32?
    public var id: Int?
    public var inheritsStatus: Bool?
    public var key: String?
    public var parent: RecordingParent?
    public var position: Int32?
    public var previewUrl: String?
    public var previewable: Bool?
    public var sgid: String?
    public var status: String?
    public var statusUrl: String?
    public var subscriptionUrl: String?
    public var thumbnailUrl: String?
    public var title: String?
    public var type: String?
    public var updatedAt: Date?
    public var url: String?
    public var visibleToClients: Bool?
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

    enum CodingKeys: String, CodingKey {
        case appDownloadUrl
        case appUrl
        case attachableSgid
        case bookmarkUrl
        case boostsCount
        case boostsUrl
        case bucket
        case byteSize
        case caption
        case commentsCount
        case commentsUrl
        case contentType
        case createdAt
        case creator
        case description
        case descriptionAttachments
        case downloadUrl
        case filename
        case height
        case id
        case inheritsStatus
        case key
        case parent
        case position
        case previewUrl
        case previewable
        case sgid
        case status
        case statusUrl
        case subscriptionUrl
        case thumbnailUrl
        case title
        case type
        case updatedAt
        case url
        case visibleToClients
        case width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appDownloadUrl = try container.decodeIfPresent(String.self, forKey: .appDownloadUrl)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: .appUrl)
        self.attachableSgid = try container.decodeIfPresent(String.self, forKey: .attachableSgid)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: .boostsCount)
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: .boostsUrl)
        self.bucket = try container.decodeIfPresent(TodoBucket.self, forKey: .bucket)
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: .byteSize)
        self.caption = try container.decodeIfPresent(String.self, forKey: .caption)
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: .commentsCount)
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: .commentsUrl)
        self.contentType = try container.decodeIfPresent(String.self, forKey: .contentType)
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: .createdAt)
        self.creator = try container.decodeIfPresent(Person.self, forKey: .creator)
        self.description = try container.decodeIfPresent(String.self, forKey: .description)
        self.descriptionAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: .descriptionAttachments)
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: .downloadUrl)
        self.filename = try container.decodeIfPresent(String.self, forKey: .filename)
        self.height = try container.decodeIfPresent(Int32.self, forKey: .height)
        self.id = try container.decodeIfPresent(Int.self, forKey: .id)
        self.inheritsStatus = try container.decodeIfPresent(Bool.self, forKey: .inheritsStatus)
        self.key = try container.decodeIfPresent(String.self, forKey: .key)
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: .parent)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
        self.previewUrl = try container.decodeIfPresent(String.self, forKey: .previewUrl)
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: .previewable)
        self.sgid = try container.decodeIfPresent(String.self, forKey: .sgid)
        self.status = try container.decodeIfPresent(String.self, forKey: .status)
        self.statusUrl = try container.decodeIfPresent(String.self, forKey: .statusUrl)
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: .subscriptionUrl)
        self.thumbnailUrl = try container.decodeIfPresent(String.self, forKey: .thumbnailUrl)
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.type = try container.decodeIfPresent(String.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstantIfPresent(forKey: .updatedAt)
        self.url = try container.decodeIfPresent(String.self, forKey: .url)
        self.visibleToClients = try container.decodeIfPresent(Bool.self, forKey: .visibleToClients)
        self.width = try container.decodeIfPresent(Int32.self, forKey: .width)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(self.appDownloadUrl, forKey: .appDownloadUrl)
        try container.encodeIfPresent(self.appUrl, forKey: .appUrl)
        try container.encodeIfPresent(self.attachableSgid, forKey: .attachableSgid)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.boostsCount, forKey: .boostsCount)
        try container.encodeIfPresent(self.boostsUrl, forKey: .boostsUrl)
        try container.encodeIfPresent(self.bucket, forKey: .bucket)
        try container.encodeIfPresent(self.byteSize, forKey: .byteSize)
        try container.encodeIfPresent(self.caption, forKey: .caption)
        try container.encodeIfPresent(self.commentsCount, forKey: .commentsCount)
        try container.encodeIfPresent(self.commentsUrl, forKey: .commentsUrl)
        try container.encodeIfPresent(self.contentType, forKey: .contentType)
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: .createdAt)
        try container.encodeIfPresent(self.creator, forKey: .creator)
        try container.encodeIfPresent(self.description, forKey: .description)
        try container.encodeIfPresent(self.descriptionAttachments, forKey: .descriptionAttachments)
        try container.encodeIfPresent(self.downloadUrl, forKey: .downloadUrl)
        try container.encodeIfPresent(self.filename, forKey: .filename)
        try container.encodeIfPresent(self.height, forKey: .height)
        try container.encodeIfPresent(self.id, forKey: .id)
        try container.encodeIfPresent(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encodeIfPresent(self.key, forKey: .key)
        try container.encodeIfPresent(self.parent, forKey: .parent)
        try container.encodeIfPresent(self.position, forKey: .position)
        try container.encodeIfPresent(self.previewUrl, forKey: .previewUrl)
        try container.encodeIfPresent(self.previewable, forKey: .previewable)
        try container.encodeIfPresent(self.sgid, forKey: .sgid)
        try container.encodeIfPresent(self.status, forKey: .status)
        try container.encodeIfPresent(self.statusUrl, forKey: .statusUrl)
        try container.encodeIfPresent(self.subscriptionUrl, forKey: .subscriptionUrl)
        try container.encodeIfPresent(self.thumbnailUrl, forKey: .thumbnailUrl)
        try container.encodeIfPresent(self.title, forKey: .title)
        try container.encodeIfPresent(self.type, forKey: .type)
        try container.encodeWireInstantIfPresent(self.updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(self.url, forKey: .url)
        try container.encodeIfPresent(self.visibleToClients, forKey: .visibleToClients)
        try container.encodeIfPresent(self.width, forKey: .width)
    }
}

extension TimelineAttachment {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
