// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct Todoset: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let name: String
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    /// Deprecated: This shape is deprecated since 2026-12: Never sent by Basecamp, which spells the key app_todoslists_url; read that instead
    public var appTodolistsUrl: String?
    public var appTodosUrl: String?
    public var appTodoslistsUrl: String?
    public var archivedTodolistsCount: Int32?
    public var archivedTodosCount: Int32?
    public var bookmarkUrl: String?
    public var canMove: Bool?
    public var canSharePublicly: Bool?
    public var completed: Bool?
    public var completedLooseTodosCount: Int32?
    public var completedRatio: String?
    public var hillChartUrl: String?
    public var position: Int32?
    public var todolists: [TodosetTodolist]?
    public var todolistsCount: Int32?
    public var todolistsUrl: String?
    public var todosCount: Int32?
    public var todosUrl: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        name: String,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        appTodolistsUrl: String? = nil,
        appTodosUrl: String? = nil,
        appTodoslistsUrl: String? = nil,
        archivedTodolistsCount: Int32? = nil,
        archivedTodosCount: Int32? = nil,
        bookmarkUrl: String? = nil,
        canMove: Bool? = nil,
        canSharePublicly: Bool? = nil,
        completed: Bool? = nil,
        completedLooseTodosCount: Int32? = nil,
        completedRatio: String? = nil,
        hillChartUrl: String? = nil,
        position: Int32? = nil,
        todolists: [TodosetTodolist]? = nil,
        todolistsCount: Int32? = nil,
        todolistsUrl: String? = nil,
        todosCount: Int32? = nil,
        todosUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.name = name
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.appTodolistsUrl = appTodolistsUrl
        self.appTodosUrl = appTodosUrl
        self.appTodoslistsUrl = appTodoslistsUrl
        self.archivedTodolistsCount = archivedTodolistsCount
        self.archivedTodosCount = archivedTodosCount
        self.bookmarkUrl = bookmarkUrl
        self.canMove = canMove
        self.canSharePublicly = canSharePublicly
        self.completed = completed
        self.completedLooseTodosCount = completedLooseTodosCount
        self.completedRatio = completedRatio
        self.hillChartUrl = hillChartUrl
        self.position = position
        self.todolists = todolists
        self.todolistsCount = todolistsCount
        self.todolistsUrl = todolistsUrl
        self.todosCount = todosCount
        self.todosUrl = todosUrl
    }

    enum CodingKeys: String, CodingKey {
        case appUrl
        case bucket
        case createdAt
        case creator
        case id
        case inheritsStatus
        case name
        case status
        case title
        case type
        case updatedAt
        case url
        case visibleToClients
        case appTodolistsUrl
        case appTodosUrl
        case appTodoslistsUrl
        case archivedTodolistsCount
        case archivedTodosCount
        case bookmarkUrl
        case canMove
        case canSharePublicly
        case completed
        case completedLooseTodosCount
        case completedRatio
        case hillChartUrl
        case position
        case todolists
        case todolistsCount
        case todolistsUrl
        case todosCount
        case todosUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.bucket = try container.decode(TodoBucket.self, forKey: .bucket)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creator = try container.decode(Person.self, forKey: .creator)
        self.id = try container.decode(Int.self, forKey: .id)
        self.inheritsStatus = try container.decode(Bool.self, forKey: .inheritsStatus)
        self.name = try container.decode(String.self, forKey: .name)
        self.status = try container.decode(RecordingStatus.self, forKey: .status)
        self.title = try container.decode(String.self, forKey: .title)
        self.type = try container.decode(String.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.url = try container.decode(String.self, forKey: .url)
        self.visibleToClients = try container.decode(Bool.self, forKey: .visibleToClients)
        self.appTodolistsUrl = try container.decodeIfPresent(String.self, forKey: .appTodolistsUrl)
        self.appTodosUrl = try container.decodeIfPresent(String.self, forKey: .appTodosUrl)
        self.appTodoslistsUrl = try container.decodeIfPresent(String.self, forKey: .appTodoslistsUrl)
        self.archivedTodolistsCount = try container.decodeIfPresent(Int32.self, forKey: .archivedTodolistsCount)
        self.archivedTodosCount = try container.decodeIfPresent(Int32.self, forKey: .archivedTodosCount)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.canMove = try container.decodeIfPresent(Bool.self, forKey: .canMove)
        self.canSharePublicly = try container.decodeIfPresent(Bool.self, forKey: .canSharePublicly)
        self.completed = try container.decodeIfPresent(Bool.self, forKey: .completed)
        self.completedLooseTodosCount = try container.decodeIfPresent(Int32.self, forKey: .completedLooseTodosCount)
        self.completedRatio = try container.decodeIfPresent(String.self, forKey: .completedRatio)
        self.hillChartUrl = try container.decodeIfPresent(String.self, forKey: .hillChartUrl)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
        self.todolists = try container.decodeIfPresent([TodosetTodolist].self, forKey: .todolists)
        self.todolistsCount = try container.decodeIfPresent(Int32.self, forKey: .todolistsCount)
        self.todolistsUrl = try container.decodeIfPresent(String.self, forKey: .todolistsUrl)
        self.todosCount = try container.decodeIfPresent(Int32.self, forKey: .todosCount)
        self.todosUrl = try container.decodeIfPresent(String.self, forKey: .todosUrl)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.appUrl, forKey: .appUrl)
        try container.encode(self.bucket, forKey: .bucket)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.creator, forKey: .creator)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encode(self.name, forKey: .name)
        try container.encode(self.status, forKey: .status)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.type, forKey: .type)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encode(self.url, forKey: .url)
        try container.encode(self.visibleToClients, forKey: .visibleToClients)
        try container.encodeIfPresent(self.appTodolistsUrl, forKey: .appTodolistsUrl)
        try container.encodeIfPresent(self.appTodosUrl, forKey: .appTodosUrl)
        try container.encodeIfPresent(self.appTodoslistsUrl, forKey: .appTodoslistsUrl)
        try container.encodeIfPresent(self.archivedTodolistsCount, forKey: .archivedTodolistsCount)
        try container.encodeIfPresent(self.archivedTodosCount, forKey: .archivedTodosCount)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.canMove, forKey: .canMove)
        try container.encodeIfPresent(self.canSharePublicly, forKey: .canSharePublicly)
        try container.encodeIfPresent(self.completed, forKey: .completed)
        try container.encodeIfPresent(self.completedLooseTodosCount, forKey: .completedLooseTodosCount)
        try container.encodeIfPresent(self.completedRatio, forKey: .completedRatio)
        try container.encodeIfPresent(self.hillChartUrl, forKey: .hillChartUrl)
        try container.encodeIfPresent(self.position, forKey: .position)
        try container.encodeIfPresent(self.todolists, forKey: .todolists)
        try container.encodeIfPresent(self.todolistsCount, forKey: .todolistsCount)
        try container.encodeIfPresent(self.todolistsUrl, forKey: .todolistsUrl)
        try container.encodeIfPresent(self.todosCount, forKey: .todosCount)
        try container.encodeIfPresent(self.todosUrl, forKey: .todosUrl)
    }
}

extension Todoset {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
