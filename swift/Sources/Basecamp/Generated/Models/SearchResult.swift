// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// One hit from account-wide search — a polymorphic projection over every
/// searchable recording type.
///
/// Most result types render the common recording envelope
/// (`recordings/_recording.json.jbuilder`) plus their own recordable partial,
/// but `api_search_result_template_path` special-cases four branches — chat
/// lines, kanban (card table) lists, file attachments and gauge needles — and
/// the file-attachment branch writes its own projection from scratch instead
/// of the envelope. Members are therefore optional unless every branch emits
/// them; the doc comments name the branches that carry each optional member.
public struct SearchResult: Codable, Sendable {
    /// Always present, always null. `api/searches/show.json.jbuilder` renders the
    /// recording's own partial and then unconditionally overwrites `content` with
    /// `nil` to strip the large HTML body out of the search payload. The key is
    /// therefore guaranteed present on every result — required — and its value is
    /// guaranteed null. Read `plain_text_content` instead.
    ///
    /// BC3 also renders `content_version` on a message or document result. It is
    /// left out here on purpose: a version vouches for the content read with it,
    /// and a result carries none. Read the message or document before updating it.
    public let content: String?
    /// Always present, always null — the description-attribute counterpart to
    /// `content`. Read `plain_text_description` instead.
    public let description: String?
    /// Whether a schedule entry is all-day. Absent on every other type of result.
    public var allDay: Bool?
    /// Web (app-host) download URL of a file-attachment hit.
    public var appDownloadUrl: String?
    /// See `id` — omitted by the file-attachment branch, emitted by every other
    /// branch.
    public var appUrl: String?
    /// Number of cards archived in the kanban list, on hold included
    /// (BC3 #14599).
    public var archivedCardsCount: Int32?
    /// File attachments on the result, in either of two wire shapes — see
    /// `SearchResultAttachment`.
    ///
    /// For a result whose recordable carries downloadable rich-text
    /// attachments, `searches/show.json.jbuilder` emits this key through the
    /// same `attachments/_attachment` partial that builds the rich-text
    /// companion array above, so it repeats that array's elements. For a chat
    /// *upload* line, `chats/lines/_upload.json.jbuilder` instead builds a
    /// aggregate inline (a `title` and `url` over the blob's own fields) — and because upload lines have no
    /// rich-text attribute, the show template never overwrites it, so that
    /// distinct shape survives to the wire.
    public var attachments: [SearchResultAttachment]?
    public var bookmarkUrl: String?
    /// Boost count, emitted by the recording envelope when the branch passes
    /// `boostable` — chat lines and gauge needles.
    public var boostsCount: Int32?
    /// See `boosts_count` — the companion URL.
    public var boostsUrl: String?
    /// URL of the Bubble Up record for this recording (BC5 addition). Optional
    /// here because this is a polymorphic projection:
    /// `recordings/_recording.json.jbuilder` emits the key only when the caller
    /// passes `local_assigns[:bubbleupable]`, and `todolists/_todolist` is the
    /// only partial that does. So a Todolist-shaped instance carries it and the
    /// other recording types do not.
    public var bubbleUpUrl: String?
    public var bucket: RecordingBucket?
    /// Size in bytes of a file-attachment hit.
    public var byteSize: Int?
    /// Number of cards in the kanban list.
    public var cardsCount: Int32?
    /// API URL of the kanban list's cards.
    public var cardsUrl: String?
    public var category: RecordingCategory?
    /// Color of a kanban list, gauge needle, to-do list or Docs & Files item.
    /// Emitted unconditionally by those partials with a null value when unset, so
    /// it is nullable (the enhance pass layers `nullable: true` onto the OpenAPI).
    public var color: String?
    /// Comment count of a kanban list, card or gauge needle (branch-partial key,
    /// singular `comment_count` — distinct from the envelope's
    /// `comments_count`, which a card and a needle also carry).
    public var commentCount: Int32?
    /// Comment count, emitted by the recording envelope when the branch passes
    /// `commentable` — gauge needles among the special branches, plus
    /// commentable generic-branch types.
    public var commentsCount: Int32?
    /// See `comments_count` — the companion URL.
    public var commentsUrl: String?
    /// Whether a to-do, card or subtask is done, or every to-do in a to-do list
    /// is. Absent on every other type of result.
    public var completed: Bool?
    /// Rich-text companion arrays carried through the polymorphic search
    /// projection. A given result is one recording type, so it carries only
    /// the array matching its rich-text attribute (`content_attachments` for a
    /// Comment/Message, `description_attachments` for a Todo); a webhook-sourced
    /// result carries neither. Optional (no `@required`), non-nullable.
    public var contentAttachments: [RichTextAttachment]?
    /// MIME type of a file-attachment hit.
    public var contentType: String?
    public var createdAt: Date?
    public var creator: Person?
    /// See `content_attachments` — the description-attribute companion array.
    public var descriptionAttachments: [RichTextAttachment]?
    /// Number of documents directly in a folder. Absent on every other type of
    /// result, like the two counts below. The three are not everything in the
    /// folder: Google documents and cloud files have no count of their own.
    public var documentsCount: Int32?
    /// Authenticated download URL of a file-attachment hit.
    public var downloadUrl: String?
    /// When a schedule entry ends. See `starts_at`.
    public var endsAt: FlexibleTime?
    /// Filename of a file-attachment hit. This and the following file keys are
    /// emitted only by the file-attachment branch — the one branch that omits
    /// the id/title/type/url/app_url envelope keys.
    public var filename: String?
    /// See `width` — same conditional emission and nullable/float-spelled
    /// behavior.
    public var height: Int32?
    /// The recording id. Optional only because the file-attachment branch
    /// (`searches/_attachment.json.jbuilder`) skips the recording envelope and
    /// emits none of the top-level id/title/type/url/app_url keys; every other
    /// branch emits all five.
    public var id: Int?
    /// Image URL of a soundtracked (play-kind) chat line whose sound carries an
    /// image; such a line emits `image_url` in place of `content`.
    public var imageUrl: String?
    public var inheritsStatus: Bool?
    /// Language of a code chat line (`chats/lines/_code.json.jbuilder`);
    /// validated present on the model, so never null when the key is emitted.
    public var language: String?
    /// A to-do list's name, the same text as its `title`. Absent on every other
    /// type of result.
    public var name: String?
    public var onHold: CardColumnOnHold?
    public var original: CampfireLineOriginal?
    /// The ID of the line a chat-line reply quotes (BC3 #14407).
    public var originalId: Int?
    public var parent: RecordingParent?
    /// A highlighted, truncated excerpt of the recording's content — **not** plain
    /// text despite the name. `excerpt_and_highlight_matches` converts the rich
    /// text with `to_plain_text`, escapes it with `html_escape_once`, then wraps
    /// each query match in `<mark class="circled-text"><span></span>…</mark>` and
    /// truncates the result to 300 characters. Treat it as an HTML fragment.
    ///
    /// Optional and non-nullable: emitted only when the underlying recordable
    /// responds to `content`, so a result whose type has no content attribute
    /// omits the key entirely rather than sending null.
    public var plainTextContent: String?
    /// The description-attribute counterpart to `plain_text_content`, with the
    /// same highlighting, escaping, and 300-character truncation. Optional and
    /// non-nullable — omitted when the recordable has no description attribute.
    public var plainTextDescription: String?
    /// Position of the result. Two emitters share the key: the recording
    /// envelope emits list position for positioned recordings (kanban lists
    /// among the special branches), and the gauge-needle branch overwrites it
    /// with the needle's own 0–100 gauge position.
    public var position: Int32?
    /// Full-size preview URL of a file-attachment hit.
    public var previewUrl: String?
    /// Whether the file can be previewed.
    public var previewable: Bool?
    /// Sound URL of a play-kind chat line; always emitted for that kind.
    public var soundUrl: String?
    /// When a schedule entry starts: a date for an all-day entry, else a
    /// timestamp, as ScheduleEntry's `starts_at` describes. Absent on every other
    /// type of result.
    public var startsAt: FlexibleTime?
    public var status: String?
    public var subject: String?
    /// Everyone subscribed to the kanban list, as full Person projections.
    public var subscribers: [Person]?
    /// Subscription URL, emitted by the common recording envelope for any
    /// subscribable result — kanban lists and gauge needles among the special
    /// branches, plus subscribable generic-branch types (messages, todos, …).
    public var subscriptionUrl: String?
    /// A schedule entry's title, as ScheduleEntry's `summary`; null when the entry
    /// has none. Absent on every other type of result.
    public var summary: String?
    /// Thumbnail URL of a file-attachment hit.
    public var thumbnailUrl: String?
    /// See `id` — omitted by the file-attachment branch, emitted by every other
    /// branch.
    public var title: String?
    /// See `id` — omitted by the file-attachment branch, emitted by every other
    /// branch. A file-attachment hit is therefore recognizable by the absence
    /// of this key (its file keys, `filename` through `app_download_url`, are
    /// the positive signal).
    public var type: String?
    public var updatedAt: Date?
    /// Number of uploads directly in a folder. See `documents_count`.
    public var uploadsCount: Int32?
    /// See `id` — omitted by the file-attachment branch, emitted by every other
    /// branch.
    public var url: String?
    /// Number of folders directly in a folder. See `documents_count`.
    public var vaultsCount: Int32?
    public var visibleToClients: Bool?
    /// Pixel width, emitted only when the file is previewable. May be
    /// float-spelled (`1024.0`) and nullable, like every other blob dimension —
    /// see `RichTextAttachment.width` for the cross-SDK typing note.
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
        category: RecordingCategory? = nil,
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
        self.category = category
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
        self.category = try container.decodeIfPresent(RecordingCategory.self, forKey: "category")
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
        try container.encodeIfPresent(self.category, forKey: "category")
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
