// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct SearchResult: Codable, Sendable {
    public let content: String?
    public let description: String?
    public var allDay: Bool?
    public var appDownloadUrl: String?
    public var appUrl: String?
    public var archivedCardsCount: Int32?
    public var attachments: [SearchResultAttachment]?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var bubbleUpUrl: String?
    public var bucket: RecordingBucket?
    public var byteSize: Int?
    public var cardsCount: Int32?
    public var cardsUrl: String?
    public var color: String?
    public var commentCount: Int32?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var completed: Bool?
    public var contentAttachments: [RichTextAttachment]?
    public var contentType: String?
    public var createdAt: Date?
    public var creator: Person?
    public var descriptionAttachments: [RichTextAttachment]?
    public var documentsCount: Int32?
    public var downloadUrl: String?
    public var endsAt: FlexibleTime?
    public var filename: String?
    public var height: Int32?
    public var id: Int?
    public var imageUrl: String?
    public var inheritsStatus: Bool?
    public var language: String?
    public var name: String?
    public var onHold: CardColumnOnHold?
    public var original: CampfireLineOriginal?
    public var originalId: Int?
    public var parent: RecordingParent?
    public var plainTextContent: String?
    public var plainTextDescription: String?
    public var position: Int32?
    public var previewUrl: String?
    public var previewable: Bool?
    public var soundUrl: String?
    public var startsAt: FlexibleTime?
    public var status: String?
    public var subject: String?
    public var subscribers: [Person]?
    public var subscriptionUrl: String?
    public var summary: String?
    public var thumbnailUrl: String?
    public var title: String?
    public var type: String?
    public var updatedAt: Date?
    public var uploadsCount: Int32?
    public var url: String?
    public var vaultsCount: Int32?
    public var visibleToClients: Bool?
    public var width: Int32?

    public init(
        content: String?,
        description: String?,
        allDay: Bool? = nil,
        appDownloadUrl: String? = nil,
        appUrl: String? = nil,
        archivedCardsCount: Int32? = nil,
        attachments: [SearchResultAttachment]? = nil,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        bubbleUpUrl: String? = nil,
        bucket: RecordingBucket? = nil,
        byteSize: Int? = nil,
        cardsCount: Int32? = nil,
        cardsUrl: String? = nil,
        color: String? = nil,
        commentCount: Int32? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        completed: Bool? = nil,
        contentAttachments: [RichTextAttachment]? = nil,
        contentType: String? = nil,
        createdAt: Date? = nil,
        creator: Person? = nil,
        descriptionAttachments: [RichTextAttachment]? = nil,
        documentsCount: Int32? = nil,
        downloadUrl: String? = nil,
        endsAt: FlexibleTime? = nil,
        filename: String? = nil,
        height: Int32? = nil,
        id: Int? = nil,
        imageUrl: String? = nil,
        inheritsStatus: Bool? = nil,
        language: String? = nil,
        name: String? = nil,
        onHold: CardColumnOnHold? = nil,
        original: CampfireLineOriginal? = nil,
        originalId: Int? = nil,
        parent: RecordingParent? = nil,
        plainTextContent: String? = nil,
        plainTextDescription: String? = nil,
        position: Int32? = nil,
        previewUrl: String? = nil,
        previewable: Bool? = nil,
        soundUrl: String? = nil,
        startsAt: FlexibleTime? = nil,
        status: String? = nil,
        subject: String? = nil,
        subscribers: [Person]? = nil,
        subscriptionUrl: String? = nil,
        summary: String? = nil,
        thumbnailUrl: String? = nil,
        title: String? = nil,
        type: String? = nil,
        updatedAt: Date? = nil,
        uploadsCount: Int32? = nil,
        url: String? = nil,
        vaultsCount: Int32? = nil,
        visibleToClients: Bool? = nil,
        width: Int32? = nil
    ) {
        self.content = content
        self.description = description
        self.allDay = allDay
        self.appDownloadUrl = appDownloadUrl
        self.appUrl = appUrl
        self.archivedCardsCount = archivedCardsCount
        self.attachments = attachments
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.bubbleUpUrl = bubbleUpUrl
        self.bucket = bucket
        self.byteSize = byteSize
        self.cardsCount = cardsCount
        self.cardsUrl = cardsUrl
        self.color = color
        self.commentCount = commentCount
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.completed = completed
        self.contentAttachments = contentAttachments
        self.contentType = contentType
        self.createdAt = createdAt
        self.creator = creator
        self.descriptionAttachments = descriptionAttachments
        self.documentsCount = documentsCount
        self.downloadUrl = downloadUrl
        self.endsAt = endsAt
        self.filename = filename
        self.height = height
        self.id = id
        self.imageUrl = imageUrl
        self.inheritsStatus = inheritsStatus
        self.language = language
        self.name = name
        self.onHold = onHold
        self.original = original
        self.originalId = originalId
        self.parent = parent
        self.plainTextContent = plainTextContent
        self.plainTextDescription = plainTextDescription
        self.position = position
        self.previewUrl = previewUrl
        self.previewable = previewable
        self.soundUrl = soundUrl
        self.startsAt = startsAt
        self.status = status
        self.subject = subject
        self.subscribers = subscribers
        self.subscriptionUrl = subscriptionUrl
        self.summary = summary
        self.thumbnailUrl = thumbnailUrl
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.uploadsCount = uploadsCount
        self.url = url
        self.vaultsCount = vaultsCount
        self.visibleToClients = visibleToClients
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.content = try container.decode(String?.self, forKey: "content")
        self.description = try container.decode(String?.self, forKey: "description")
        self.allDay = try container.decodeIfPresent(Bool.self, forKey: "allDay")
        self.appDownloadUrl = try container.decodeIfPresent(String.self, forKey: "appDownloadUrl")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.archivedCardsCount = try container.decodeIfPresent(Int32.self, forKey: "archivedCardsCount")
        self.attachments = try container.decodeIfPresent([SearchResultAttachment].self, forKey: "attachments")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.bubbleUpUrl = try container.decodeIfPresent(String.self, forKey: "bubbleUpUrl")
        self.bucket = try container.decodeIfPresent(RecordingBucket.self, forKey: "bucket")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.cardsCount = try container.decodeIfPresent(Int32.self, forKey: "cardsCount")
        self.cardsUrl = try container.decodeIfPresent(String.self, forKey: "cardsUrl")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.commentCount = try container.decodeIfPresent(Int32.self, forKey: "commentCount")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.completed = try container.decodeIfPresent(Bool.self, forKey: "completed")
        self.contentAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "contentAttachments")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: "createdAt")
        self.creator = try container.decodeIfPresent(Person.self, forKey: "creator")
        self.descriptionAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.documentsCount = try container.decodeIfPresent(Int32.self, forKey: "documentsCount")
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: "downloadUrl")
        self.endsAt = try container.decodeIfPresent(FlexibleTime.self, forKey: "endsAt")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
        self.inheritsStatus = try container.decodeIfPresent(Bool.self, forKey: "inheritsStatus")
        self.language = try container.decodeIfPresent(String.self, forKey: "language")
        self.name = try container.decodeIfPresent(String.self, forKey: "name")
        self.onHold = try container.decodeIfPresent(CardColumnOnHold.self, forKey: "onHold")
        self.original = try container.decodeIfPresent(CampfireLineOriginal.self, forKey: "original")
        self.originalId = try container.decodeIfPresent(Int.self, forKey: "originalId")
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: "parent")
        self.plainTextContent = try container.decodeIfPresent(String.self, forKey: "plainTextContent")
        self.plainTextDescription = try container.decodeIfPresent(String.self, forKey: "plainTextDescription")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.previewUrl = try container.decodeIfPresent(String.self, forKey: "previewUrl")
        self.previewable = try container.decodeIfPresent(Bool.self, forKey: "previewable")
        self.soundUrl = try container.decodeIfPresent(String.self, forKey: "soundUrl")
        self.startsAt = try container.decodeIfPresent(FlexibleTime.self, forKey: "startsAt")
        self.status = try container.decodeIfPresent(String.self, forKey: "status")
        self.subject = try container.decodeIfPresent(String.self, forKey: "subject")
        self.subscribers = try container.decodePeopleIfPresent([Person].self, forKey: "subscribers")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.summary = try container.decodeIfPresent(String.self, forKey: "summary")
        self.thumbnailUrl = try container.decodeIfPresent(String.self, forKey: "thumbnailUrl")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.type = try container.decodeIfPresent(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstantIfPresent(forKey: "updatedAt")
        self.uploadsCount = try container.decodeIfPresent(Int32.self, forKey: "uploadsCount")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
        self.vaultsCount = try container.decodeIfPresent(Int32.self, forKey: "vaultsCount")
        self.visibleToClients = try container.decodeIfPresent(Bool.self, forKey: "visibleToClients")
        self.width = try container.decodeDimensionIfPresent(forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.content, forKey: "content")
        try container.encode(self.description, forKey: "description")
        try container.encodeIfPresent(self.allDay, forKey: "allDay")
        try container.encodeIfPresent(self.appDownloadUrl, forKey: "appDownloadUrl")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.archivedCardsCount, forKey: "archivedCardsCount")
        try container.encodeIfPresent(self.attachments, forKey: "attachments")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.bubbleUpUrl, forKey: "bubbleUpUrl")
        try container.encodeIfPresent(self.bucket, forKey: "bucket")
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.cardsCount, forKey: "cardsCount")
        try container.encodeIfPresent(self.cardsUrl, forKey: "cardsUrl")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.commentCount, forKey: "commentCount")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.completed, forKey: "completed")
        try container.encodeIfPresent(self.contentAttachments, forKey: "contentAttachments")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: "createdAt")
        try container.encodeIfPresent(self.creator, forKey: "creator")
        try container.encodeIfPresent(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encodeIfPresent(self.documentsCount, forKey: "documentsCount")
        try container.encodeIfPresent(self.downloadUrl, forKey: "downloadUrl")
        try container.encodeIfPresent(self.endsAt, forKey: "endsAt")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
        try container.encodeIfPresent(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encodeIfPresent(self.language, forKey: "language")
        try container.encodeIfPresent(self.name, forKey: "name")
        try container.encodeIfPresent(self.onHold, forKey: "onHold")
        try container.encodeIfPresent(self.original, forKey: "original")
        try container.encodeIfPresent(self.originalId, forKey: "originalId")
        try container.encodeIfPresent(self.parent, forKey: "parent")
        try container.encodeIfPresent(self.plainTextContent, forKey: "plainTextContent")
        try container.encodeIfPresent(self.plainTextDescription, forKey: "plainTextDescription")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.previewUrl, forKey: "previewUrl")
        try container.encodeIfPresent(self.previewable, forKey: "previewable")
        try container.encodeIfPresent(self.soundUrl, forKey: "soundUrl")
        try container.encodeIfPresent(self.startsAt, forKey: "startsAt")
        try container.encodeIfPresent(self.status, forKey: "status")
        try container.encodeIfPresent(self.subject, forKey: "subject")
        try container.encodeIfPresent(self.subscribers, forKey: "subscribers")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeIfPresent(self.summary, forKey: "summary")
        try container.encodeIfPresent(self.thumbnailUrl, forKey: "thumbnailUrl")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.type, forKey: "type")
        try container.encodeWireInstantIfPresent(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.uploadsCount, forKey: "uploadsCount")
        try container.encodeIfPresent(self.url, forKey: "url")
        try container.encodeIfPresent(self.vaultsCount, forKey: "vaultsCount")
        try container.encodeIfPresent(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}

extension SearchResult {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `bubble_up_url` as a typed `BubbleUpLink` (SPEC §24).
    public var bubbleUpLink: BubbleUpLink? { bubbleUpUrl.map(BubbleUpLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
