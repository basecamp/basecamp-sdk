// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingStatus
import BasecampSharedRichTextAttachment
import BasecampSharedTodo
import BasecampSharedTodoBucket

/// A to-do list, or a group inside one. There is only this shape.
///
/// BC3 has no group model: a "group" is a `Todolist` whose parent is another
/// `Todolist` (`Todolist.group?`), there is no `Todolist::Group` class, and
/// `todolists/groups/index.json.jbuilder` and `show.json.jbuilder` both render
/// `todolists/_todolist.json.jbuilder` — the same partial the list routes use.
/// So a group reports `"type": "Todolist"` (the shared recording partial emits
/// `recordable_type`) and carries `description`/`description_attachments` like
/// any other list. Every operation that returns a list or a group returns this
/// structure: the polymorphic GET/PUT, the todoset-scoped list, and the
/// group list, group create and group get.
///
/// Discriminate STRUCTURALLY, never on `type` — which reads `"Todolist"` for
/// both variants. `_todolist.json.jbuilder` branches on `recording.parent.todoset?`
/// and emits exactly one of:
///
/// - `groups_url` — a to-do list; its `parent` is a Todoset.
/// - `group_position_url` — a group; its `parent` is a Todolist.
///
/// The two are mutually exclusive and exactly one is always present.
public struct Todolist: Codable, Sendable {
    public let appUrl: String
    /// URL of the Bubble Up record for this recording (BC5 addition). Required:
    /// `todolists/_todolist.json.jbuilder` renders the shared recording partial
    /// with `bubbleupable: true` unconditionally, and every list, show, and group
    /// path renders that partial — so the key is present on every projection of
    /// this shape.
    public let bubbleUpUrl: String
    public let bucket: TodoBucket
    /// Color of the list or group, one of BC3's `Colored` enum values
    /// (`white red orange yellow green blue aqua purple gray pink brown`). For a
    /// top-level list a hill-chart dot color takes precedence over the recording's
    /// own.
    ///
    /// **Required and nullable.** The key is always present and the value is often
    /// `null`. `_todolist.json.jbuilder` calls `json.color` in both branches of its
    /// `todolist_group?` conditional, so no projection of this shape omits it;
    /// `recordings.color` is a nullable integer column, so the value is JSON `null`
    /// whenever it is unset — which, for a group, is the ordinary case.
    ///
    /// Smithy expresses neither half natively here, so both are layered onto the
    /// OpenAPI projection through `jsonAdd` in `spec/smithy-build.json`: the
    /// `["string", "null"]` union for the value, the same treatment
    /// `SearchResult.content` and `SearchType.key` get, and an append to
    /// `Todolist.required` for the presence.
    ///
    /// The member stays natively optional because `@required` collides with this
    /// shape's `@examples` (`GetTodolistOrGroup`): Smithy cannot express a `null`
    /// in an example for a `String` shape, so requiring the member would force the
    /// group example to advertise a color that uncolored groups do not have —
    /// trading a faithful example for a type the projection can state anyway. The
    /// sibling shapes that carry the same field (`Wormhole`, `Folder`,
    /// `FolderWithProjects`) are natively `@required` because none of them carries
    /// examples. Nullability is not the weaker claim about presence: absence and
    /// `null` are different wire facts, and BC3 only ever sends the second.
    public let color: String?
    /// In-app (non-API) URL for this recording's comments, alongside the API-host
    /// `comments_url`. Required and never null: `_todolist.json.jbuilder` emits
    /// `json.comments_app_url` unconditionally, from the
    /// `bucket_recording_comments_url` route helper — which returns a String or
    /// raises, and has no nil path. Native `@required` is enough here precisely
    /// because the value is never null, so it costs the examples a real URL rather
    /// than a fiction.
    public let commentsAppUrl: String
    public let createdAt: Date
    public let creator: Person
    /// Rich text description (HTML). Required and never null: the shared rich-text
    /// partial emits the key unconditionally, and `format_api_content` funnels a
    /// blank or absent rich text through `call_pipeline`, which returns `""` rather
    /// than nil. A list with no description carries `""`, not `null`, and a group
    /// carries it too — `todolists/groups/{index,show}.json.jbuilder` render the
    /// same partial.
    public let description: String
    /// Downloadable files embedded in `description`. Required and never null:
    /// the partial emits `rich_text&.downloadable_attachments.to_a`, so the value
    /// is `[]` when there is no description and when there are no attachments.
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
    /// In-app (non-API) URL for this record's to-dos, alongside the API-host
    /// `todos_url`.
    public var appTodosUrl: String?
    /// Groups archived in this list. Top-level to-do lists only.
    public var archivedGroupsCount: Int32?
    /// To-dos archived in this list, groups' to-dos included (BC3 #14599).
    /// Top-level to-do lists only: a group has neither archive count.
    public var archivedTodosCount: Int32?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    /// See `can_move`.
    public var canArchiveOrTrash: Bool?
    /// What the current user can do from this recording's menu in Basecamp
    /// (BC3 #14599). Emitted only by the endpoints whose view asks for it
    /// (`permissions: true`), such as this resource's own read. Absent
    /// elsewhere, so absence means "not reported", not "no".
    /// These answer for the user only, not for the recording's `status`.
    /// A to-do list group also carries these three.
    public var canMove: Bool?
    /// See `can_move`.
    public var canSharePublicly: Bool?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var completed: Bool?
    public var completedRatio: String?
    /// API URL for repositioning this group within its parent list. The group half
    /// of the structural discriminator: emitted only when `parent` is a Todolist,
    /// and mutually exclusive with `groups_url`.
    public var groupPositionUrl: String?
    /// The list's groups, each expanded (it carries its own `remaining_todos`
    /// and `plain_text_description`). Expanded reads of a to-do list only: a
    /// group has no groups, since BC3 nests lists one level deep.
    public var groups: [Todolist]?
    /// API URL for this list's groups. The to-do-list half of the structural
    /// discriminator: emitted only when `parent` is a Todoset, and mutually
    /// exclusive with `group_position_url`.
    public var groupsUrl: String?
    /// The list's description as plain text. Expanded reads only
    /// (`GetTodolistOrGroup` with `expanded`), and only when the list has a
    /// description.
    public var plainTextDescription: String?
    public var position: Int32?
    /// Up to three of the most recently completed to-dos in the list and its
    /// groups, most recent first. Expanded reads of a to-do list only.
    public var recentlyCompletedTodos: [Todo]?
    /// The list's own to-dos that are still open, in position order. Expanded
    /// reads only; on a group too.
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

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bubbleUpUrl = try container.decode(String.self, forKey: "bubbleUpUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.color = try container.decode(String?.self, forKey: "color")
        self.commentsAppUrl = try container.decode(String.self, forKey: "commentsAppUrl")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.description = try container.decode(String.self, forKey: "description")
        self.descriptionAttachments = try container.decode([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.name = try container.decode(String.self, forKey: "name")
        self.parent = try container.decode(TodoParent.self, forKey: "parent")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.appTodosUrl = try container.decodeIfPresent(String.self, forKey: "appTodosUrl")
        self.archivedGroupsCount = try container.decodeIfPresent(Int32.self, forKey: "archivedGroupsCount")
        self.archivedTodosCount = try container.decodeIfPresent(Int32.self, forKey: "archivedTodosCount")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.canArchiveOrTrash = try container.decodeIfPresent(Bool.self, forKey: "canArchiveOrTrash")
        self.canMove = try container.decodeIfPresent(Bool.self, forKey: "canMove")
        self.canSharePublicly = try container.decodeIfPresent(Bool.self, forKey: "canSharePublicly")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.completed = try container.decodeIfPresent(Bool.self, forKey: "completed")
        self.completedRatio = try container.decodeIfPresent(String.self, forKey: "completedRatio")
        self.groupPositionUrl = try container.decodeIfPresent(String.self, forKey: "groupPositionUrl")
        self.groups = try container.decodeIfPresent([Todolist].self, forKey: "groups")
        self.groupsUrl = try container.decodeIfPresent(String.self, forKey: "groupsUrl")
        self.plainTextDescription = try container.decodeIfPresent(String.self, forKey: "plainTextDescription")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.recentlyCompletedTodos = try container.decodeIfPresent([Todo].self, forKey: "recentlyCompletedTodos")
        self.remainingTodos = try container.decodeIfPresent([Todo].self, forKey: "remainingTodos")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.todosUrl = try container.decodeIfPresent(String.self, forKey: "todosUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bubbleUpUrl, forKey: "bubbleUpUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.color, forKey: "color")
        try container.encode(self.commentsAppUrl, forKey: "commentsAppUrl")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.description, forKey: "description")
        try container.encode(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.appTodosUrl, forKey: "appTodosUrl")
        try container.encodeIfPresent(self.archivedGroupsCount, forKey: "archivedGroupsCount")
        try container.encodeIfPresent(self.archivedTodosCount, forKey: "archivedTodosCount")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.canArchiveOrTrash, forKey: "canArchiveOrTrash")
        try container.encodeIfPresent(self.canMove, forKey: "canMove")
        try container.encodeIfPresent(self.canSharePublicly, forKey: "canSharePublicly")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.completed, forKey: "completed")
        try container.encodeIfPresent(self.completedRatio, forKey: "completedRatio")
        try container.encodeIfPresent(self.groupPositionUrl, forKey: "groupPositionUrl")
        try container.encodeIfPresent(self.groups, forKey: "groups")
        try container.encodeIfPresent(self.groupsUrl, forKey: "groupsUrl")
        try container.encodeIfPresent(self.plainTextDescription, forKey: "plainTextDescription")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.recentlyCompletedTodos, forKey: "recentlyCompletedTodos")
        try container.encodeIfPresent(self.remainingTodos, forKey: "remainingTodos")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeIfPresent(self.todosUrl, forKey: "todosUrl")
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
