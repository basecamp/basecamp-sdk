// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodoBucket

public struct Card: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let descriptionAttachments: [RichTextAttachment]
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    public var assignees: [Person]?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    /// Comment count of the card: the singular branch-partial key that
    /// kanban/cards/_card.json.jbuilder emits beside the envelope's plural
    /// `comments_count`. The same pair a gauge needle carries.
    public var commentCount: Int32?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var completed: Bool?
    /// Deprecated: This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.created_at instead
    public var completedAt: Date?
    /// Deprecated: This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.creator instead
    public var completer: Person?
    public var completion: RecordingCompletion?
    public var completionSubscribers: [Person]?
    public var completionUrl: String?
    public var content: String?
    public var description: String?
    public var dueOn: CalendarDate?
    public var position: Int32?
    /// The first 100 subtasks, embedded read-only. A card with more than 100
    /// reports the total in `subtasks_count`; fetch the rest from `subtasks_url`.
    public var steps: [Subtask]?
    public var subscriptionUrl: String?
    public var subtasksCompletedCount: Int32?
    /// Subtask accounting (BC3 #12659). `subtasks_count` is the real total,
    /// `subtasks_completed_count` how many are done, and `subtasks_url` the
    /// paginated listing of all of them (`ListSubtasks`).
    public var subtasksCount: Int32?
    public var subtasksUrl: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        descriptionAttachments: [RichTextAttachment],
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        assignees: [Person]? = nil,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        commentCount: Int32? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        completed: Bool? = nil,
        completedAt: Date? = nil,
        completer: Person? = nil,
        completion: RecordingCompletion? = nil,
        completionSubscribers: [Person]? = nil,
        completionUrl: String? = nil,
        content: String? = nil,
        description: String? = nil,
        dueOn: CalendarDate? = nil,
        position: Int32? = nil,
        steps: [Subtask]? = nil,
        subscriptionUrl: String? = nil,
        subtasksCompletedCount: Int32? = nil,
        subtasksCount: Int32? = nil,
        subtasksUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.descriptionAttachments = descriptionAttachments
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.assignees = assignees
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.commentCount = commentCount
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.completed = completed
        self.completedAt = completedAt
        self.completer = completer
        self.completion = completion
        self.completionSubscribers = completionSubscribers
        self.completionUrl = completionUrl
        self.content = content
        self.description = description
        self.dueOn = dueOn
        self.position = position
        self.steps = steps
        self.subscriptionUrl = subscriptionUrl
        self.subtasksCompletedCount = subtasksCompletedCount
        self.subtasksCount = subtasksCount
        self.subtasksUrl = subtasksUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.descriptionAttachments = try container.decode([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.parent = try container.decode(RecordingParent.self, forKey: "parent")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.assignees = try container.decodePeopleIfPresent([Person].self, forKey: "assignees")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.commentCount = try container.decodeIfPresent(Int32.self, forKey: "commentCount")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.completed = try container.decodeIfPresent(Bool.self, forKey: "completed")
        self.completedAt = try container.decodeWireInstantIfPresent(forKey: "completedAt")
        self.completer = try container.decodeIfPresent(Person.self, forKey: "completer")
        self.completion = try container.decodeIfPresent(RecordingCompletion.self, forKey: "completion")
        self.completionSubscribers = try container.decodePeopleIfPresent([Person].self, forKey: "completionSubscribers")
        self.completionUrl = try container.decodeIfPresent(String.self, forKey: "completionUrl")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.dueOn = try container.decodeIfPresent(CalendarDate.self, forKey: "dueOn")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.steps = try container.decodeIfPresent([Subtask].self, forKey: "steps")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.subtasksCompletedCount = try container.decodeIfPresent(Int32.self, forKey: "subtasksCompletedCount")
        self.subtasksCount = try container.decodeIfPresent(Int32.self, forKey: "subtasksCount")
        self.subtasksUrl = try container.decodeIfPresent(String.self, forKey: "subtasksUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.assignees, forKey: "assignees")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.commentCount, forKey: "commentCount")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.completed, forKey: "completed")
        try container.encodeWireInstantIfPresent(self.completedAt, forKey: "completedAt")
        try container.encodeIfPresent(self.completer, forKey: "completer")
        try container.encodeIfPresent(self.completion, forKey: "completion")
        try container.encodeIfPresent(self.completionSubscribers, forKey: "completionSubscribers")
        try container.encodeIfPresent(self.completionUrl, forKey: "completionUrl")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.dueOn, forKey: "dueOn")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.steps, forKey: "steps")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeIfPresent(self.subtasksCompletedCount, forKey: "subtasksCompletedCount")
        try container.encodeIfPresent(self.subtasksCount, forKey: "subtasksCount")
        try container.encodeIfPresent(self.subtasksUrl, forKey: "subtasksUrl")
    }
}

extension Card {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
