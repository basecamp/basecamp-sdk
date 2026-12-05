// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Todolist: Codable, Sendable {
    public let appUrl: String
    public let bubbleUpUrl: String
    public let bucket: TodoBucket
    public let color: String?
    public let commentsAppUrl: String
    public let createdAt: Date
    public let creator: Person
    public let description: String
    public let descriptionAttachments: [RichTextAttachment]
    public let id: Int
    public let inheritsStatus: Bool
    public let name: String
    public let parent: TodoParent
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    public var appTodosUrl: String?
    public var archivedGroupsCount: Int32?
    public var archivedTodosCount: Int32?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var canArchiveOrTrash: Bool?
    public var canMove: Bool?
    public var canSharePublicly: Bool?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var completed: Bool?
    public var completedRatio: String?
    public var groupPositionUrl: String?
    public var groups: [Todolist]?
    public var groupsUrl: String?
    public var plainTextDescription: String?
    public var position: Int32?
    public var recentlyCompletedTodos: [Todo]?
    public var remainingTodos: [Todo]?
    public var subscriptionUrl: String?
    public var todosUrl: String?

    public init(
        appUrl: String,
        bubbleUpUrl: String,
        bucket: TodoBucket,
        color: String?,
        commentsAppUrl: String,
        createdAt: Date,
        creator: Person,
        description: String,
        descriptionAttachments: [RichTextAttachment],
        id: Int,
        inheritsStatus: Bool,
        name: String,
        parent: TodoParent,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        appTodosUrl: String? = nil,
        archivedGroupsCount: Int32? = nil,
        archivedTodosCount: Int32? = nil,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        canArchiveOrTrash: Bool? = nil,
        canMove: Bool? = nil,
        canSharePublicly: Bool? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        completed: Bool? = nil,
        completedRatio: String? = nil,
        groupPositionUrl: String? = nil,
        groups: [Todolist]? = nil,
        groupsUrl: String? = nil,
        plainTextDescription: String? = nil,
        position: Int32? = nil,
        recentlyCompletedTodos: [Todo]? = nil,
        remainingTodos: [Todo]? = nil,
        subscriptionUrl: String? = nil,
        todosUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bubbleUpUrl = bubbleUpUrl
        self.bucket = bucket
        self.color = color
        self.commentsAppUrl = commentsAppUrl
        self.createdAt = createdAt
        self.creator = creator
        self.description = description
        self.descriptionAttachments = descriptionAttachments
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.name = name
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.appTodosUrl = appTodosUrl
        self.archivedGroupsCount = archivedGroupsCount
        self.archivedTodosCount = archivedTodosCount
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.canArchiveOrTrash = canArchiveOrTrash
        self.canMove = canMove
        self.canSharePublicly = canSharePublicly
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.completed = completed
        self.completedRatio = completedRatio
        self.groupPositionUrl = groupPositionUrl
        self.groups = groups
        self.groupsUrl = groupsUrl
        self.plainTextDescription = plainTextDescription
        self.position = position
        self.recentlyCompletedTodos = recentlyCompletedTodos
        self.remainingTodos = remainingTodos
        self.subscriptionUrl = subscriptionUrl
        self.todosUrl = todosUrl
    }

    enum CodingKeys: String, CodingKey {
        case appUrl
        case bubbleUpUrl
        case bucket
        case color
        case commentsAppUrl
        case createdAt
        case creator
        case description
        case descriptionAttachments
        case id
        case inheritsStatus
        case name
        case parent
        case status
        case title
        case type
        case updatedAt
        case url
        case visibleToClients
        case appTodosUrl
        case archivedGroupsCount
        case archivedTodosCount
        case bookmarkUrl
        case boostsCount
        case boostsUrl
        case canArchiveOrTrash
        case canMove
        case canSharePublicly
        case commentsCount
        case commentsUrl
        case completed
        case completedRatio
        case groupPositionUrl
        case groups
        case groupsUrl
        case plainTextDescription
        case position
        case recentlyCompletedTodos
        case remainingTodos
        case subscriptionUrl
        case todosUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.bubbleUpUrl = try container.decode(String.self, forKey: .bubbleUpUrl)
        self.bucket = try container.decode(TodoBucket.self, forKey: .bucket)
        self.color = try container.decode(String?.self, forKey: .color)
        self.commentsAppUrl = try container.decode(String.self, forKey: .commentsAppUrl)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creator = try container.decode(Person.self, forKey: .creator)
        self.description = try container.decode(String.self, forKey: .description)
        self.descriptionAttachments = try container.decode([RichTextAttachment].self, forKey: .descriptionAttachments)
        self.id = try container.decode(Int.self, forKey: .id)
        self.inheritsStatus = try container.decode(Bool.self, forKey: .inheritsStatus)
        self.name = try container.decode(String.self, forKey: .name)
        self.parent = try container.decode(TodoParent.self, forKey: .parent)
        self.status = try container.decode(RecordingStatus.self, forKey: .status)
        self.title = try container.decode(String.self, forKey: .title)
        self.type = try container.decode(String.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.url = try container.decode(String.self, forKey: .url)
        self.visibleToClients = try container.decode(Bool.self, forKey: .visibleToClients)
        self.appTodosUrl = try container.decodeIfPresent(String.self, forKey: .appTodosUrl)
        self.archivedGroupsCount = try container.decodeIfPresent(Int32.self, forKey: .archivedGroupsCount)
        self.archivedTodosCount = try container.decodeIfPresent(Int32.self, forKey: .archivedTodosCount)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: .boostsCount)
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: .boostsUrl)
        self.canArchiveOrTrash = try container.decodeIfPresent(Bool.self, forKey: .canArchiveOrTrash)
        self.canMove = try container.decodeIfPresent(Bool.self, forKey: .canMove)
        self.canSharePublicly = try container.decodeIfPresent(Bool.self, forKey: .canSharePublicly)
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: .commentsCount)
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: .commentsUrl)
        self.completed = try container.decodeIfPresent(Bool.self, forKey: .completed)
        self.completedRatio = try container.decodeIfPresent(String.self, forKey: .completedRatio)
        self.groupPositionUrl = try container.decodeIfPresent(String.self, forKey: .groupPositionUrl)
        self.groups = try container.decodeIfPresent([Todolist].self, forKey: .groups)
        self.groupsUrl = try container.decodeIfPresent(String.self, forKey: .groupsUrl)
        self.plainTextDescription = try container.decodeIfPresent(String.self, forKey: .plainTextDescription)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
        self.recentlyCompletedTodos = try container.decodeIfPresent([Todo].self, forKey: .recentlyCompletedTodos)
        self.remainingTodos = try container.decodeIfPresent([Todo].self, forKey: .remainingTodos)
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: .subscriptionUrl)
        self.todosUrl = try container.decodeIfPresent(String.self, forKey: .todosUrl)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.appUrl, forKey: .appUrl)
        try container.encode(self.bubbleUpUrl, forKey: .bubbleUpUrl)
        try container.encode(self.bucket, forKey: .bucket)
        try container.encode(self.color, forKey: .color)
        try container.encode(self.commentsAppUrl, forKey: .commentsAppUrl)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.creator, forKey: .creator)
        try container.encode(self.description, forKey: .description)
        try container.encode(self.descriptionAttachments, forKey: .descriptionAttachments)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encode(self.name, forKey: .name)
        try container.encode(self.parent, forKey: .parent)
        try container.encode(self.status, forKey: .status)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.type, forKey: .type)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encode(self.url, forKey: .url)
        try container.encode(self.visibleToClients, forKey: .visibleToClients)
        try container.encodeIfPresent(self.appTodosUrl, forKey: .appTodosUrl)
        try container.encodeIfPresent(self.archivedGroupsCount, forKey: .archivedGroupsCount)
        try container.encodeIfPresent(self.archivedTodosCount, forKey: .archivedTodosCount)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.boostsCount, forKey: .boostsCount)
        try container.encodeIfPresent(self.boostsUrl, forKey: .boostsUrl)
        try container.encodeIfPresent(self.canArchiveOrTrash, forKey: .canArchiveOrTrash)
        try container.encodeIfPresent(self.canMove, forKey: .canMove)
        try container.encodeIfPresent(self.canSharePublicly, forKey: .canSharePublicly)
        try container.encodeIfPresent(self.commentsCount, forKey: .commentsCount)
        try container.encodeIfPresent(self.commentsUrl, forKey: .commentsUrl)
        try container.encodeIfPresent(self.completed, forKey: .completed)
        try container.encodeIfPresent(self.completedRatio, forKey: .completedRatio)
        try container.encodeIfPresent(self.groupPositionUrl, forKey: .groupPositionUrl)
        try container.encodeIfPresent(self.groups, forKey: .groups)
        try container.encodeIfPresent(self.groupsUrl, forKey: .groupsUrl)
        try container.encodeIfPresent(self.plainTextDescription, forKey: .plainTextDescription)
        try container.encodeIfPresent(self.position, forKey: .position)
        try container.encodeIfPresent(self.recentlyCompletedTodos, forKey: .recentlyCompletedTodos)
        try container.encodeIfPresent(self.remainingTodos, forKey: .remainingTodos)
        try container.encodeIfPresent(self.subscriptionUrl, forKey: .subscriptionUrl)
        try container.encodeIfPresent(self.todosUrl, forKey: .todosUrl)
    }
}

extension Todolist {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `bubble_up_url` as a typed `BubbleUpLink` (SPEC §24).
    public var bubbleUpLink: BubbleUpLink { BubbleUpLink(bubbleUpUrl) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
