// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTimelineEvent
import BasecampSharedTodo
import BasecampSharedTodoBucket

/// A dated to-do, card or step as the upcoming-schedule report renders it.
///
/// Rendered by `app/views/api/schedules/calendar/_assignable.json.jbuilder`,
/// which — like the calendar entry partial — writes its own keys instead of
/// rendering `recordings/_recording`. Nothing else in the API returns this
/// shape.
///
/// The member that bites: BC3 emits the item's text under `content`, not
/// `title`. The previous model of this report declared `title`, so the field
/// callers most wanted was permanently absent while a key that was always
/// present went unmodelled.
public struct UpcomingAssignable: Codable, Sendable {
    public let appUrl: String
    /// Present and possibly empty, never absent.
    public let assignees: [UpcomingSchedulePerson]
    public let bucket: UpcomingScheduleBucket
    public let commentsCount: Int32
    public let completed: Bool
    /// Where to POST/PUT the item's completion.
    ///
    /// Only the to-do branch is an absolute URL: BC3 renders
    /// `completion_bucket_todo_url` for a to-do and
    /// `bucket_step_completions_path` for everything else, and a `_path` helper
    /// emits no host. Resolve this against the account base rather than assuming
    /// it is absolute.
    public let completionUrl: String
    /// The item's text — `recordable.title`. Spelled `content`, not `title`:
    /// this partial names it after the Todo/Card content attribute rather than
    /// the recording's title.
    public let content: String
    public let id: Int
    public let parent: UpcomingAssignableParent
    /// Whether the item repeats.
    public let repeating: Bool
    public let status: RecordingStatus
    /// The item's kind, LOWERCASE and singular: "todo", "card" or "step".
    /// `short_recordable_name` demodulizes and downcases the recordable class,
    /// so this does not match the CamelCase `type` other recording projections
    /// carry.
    public let type: String
    /// The item's own Basecamp API URL.
    public let url: String
    public let visibleToClients: Bool
    public var completion: UpcomingAssignableCompletion?
    /// The item's due date, `null` when it has none. Optional-and-nullable for
    /// the same reason as starts_on.
    public var dueOn: CalendarDate?
    /// The item's start date, `null` unless this is a to-do that has one:
    /// Kanban cards and steps both define `starts_on` as a literal nil to
    /// duck-type Todo, and the partial reads it unconditionally.
    ///
    /// The key is in fact always present. It is modeled optional-and-nullable
    /// anyway, matching the deliberate treatment of `Todo.starts_on` and
    /// `Todo`/`Card.due_on` (see the fifth-g pass in
    /// `scripts/enhance-openapi-go-types.sh`): the static SDKs then type it
    /// `string | null | undefined`, which accepts the null this really sends and
    /// also tolerates a partial payload. Nullability rides that same pass, which
    /// is what keeps the Go type `types.Date` rather than a bare string.
    public var startsOn: CalendarDate?

    public init(
        appUrl: String,
        assignees: [UpcomingSchedulePerson],
        bucket: UpcomingScheduleBucket,
        commentsCount: Int32,
        completed: Bool,
        completionUrl: String,
        content: String,
        id: Int,
        parent: UpcomingAssignableParent,
        repeating: Bool,
        status: RecordingStatus,
        type: String,
        url: String,
        visibleToClients: Bool,
        completion: UpcomingAssignableCompletion? = nil,
        dueOn: CalendarDate? = nil,
        startsOn: CalendarDate? = nil
    ) {
        self.appUrl = appUrl
        self.assignees = assignees
        self.bucket = bucket
        self.commentsCount = commentsCount
        self.completed = completed
        self.completionUrl = completionUrl
        self.content = content
        self.id = id
        self.parent = parent
        self.repeating = repeating
        self.status = status
        self.type = type
        self.url = url
        self.visibleToClients = visibleToClients
        self.completion = completion
        self.dueOn = dueOn
        self.startsOn = startsOn
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.assignees = try container.decode([UpcomingSchedulePerson].self, forKey: "assignees")
        self.bucket = try container.decode(UpcomingScheduleBucket.self, forKey: "bucket")
        self.commentsCount = try container.decode(Int32.self, forKey: "commentsCount")
        self.completed = try container.decode(Bool.self, forKey: "completed")
        self.completionUrl = try container.decode(String.self, forKey: "completionUrl")
        self.content = try container.decode(String.self, forKey: "content")
        self.id = try container.decode(Int.self, forKey: "id")
        self.parent = try container.decode(UpcomingAssignableParent.self, forKey: "parent")
        self.repeating = try container.decode(Bool.self, forKey: "repeating")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.type = try container.decode(String.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.completion = try container.decodeIfPresent(UpcomingAssignableCompletion.self, forKey: "completion")
        self.dueOn = try container.decodeIfPresent(CalendarDate.self, forKey: "dueOn")
        self.startsOn = try container.decodeIfPresent(CalendarDate.self, forKey: "startsOn")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.assignees, forKey: "assignees")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.commentsCount, forKey: "commentsCount")
        try container.encode(self.completed, forKey: "completed")
        try container.encode(self.completionUrl, forKey: "completionUrl")
        try container.encode(self.content, forKey: "content")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.repeating, forKey: "repeating")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.completion, forKey: "completion")
        try container.encodeIfPresent(self.dueOn, forKey: "dueOn")
        try container.encodeIfPresent(self.startsOn, forKey: "startsOn")
    }
}
