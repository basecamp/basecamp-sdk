# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from enum import StrEnum
from typing import Any, Literal, NewType, NotRequired, Optional, TypeAlias, TypedDict


DateTimeString: TypeAlias = str
"""An instant: RFC 3339 date-time (format: date-time), e.g. 2022-10-28T08:23:58.169Z."""

DateString: TypeAlias = str
"""A calendar date: RFC 3339 full-date (format: date), e.g. 2024-02-29. Not an instant."""

DateOrDateTimeString: TypeAlias = str
"""A schedule-entry bound: a bare date for an all-day entry, an instant otherwise. Kept verbatim."""


class AdmissionsPolicy(StrEnum):
    """Who may join a project without an invitation. Values from bc3
    app/models/project/admissible.rb (`enum :admissions`).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    INVITE = "invite"
    EMPLOYEE = "employee"
    TEAM = "team"


class DevicePlatform(StrEnum):
    """The push service a device's token belongs to. Values from bc3
    app/models/device.rb (`validates :platform, inclusion:`).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    IOS = "ios"
    ANDROID = "android"


class EmbedStatus(StrEnum):
    """Whether an embed's preview has been fetched. Values from bc3
    app/models/embed.rb (`enum :status`).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    PENDING = "pending"
    ACTIVE = "active"
    NOT_FOUND = "not_found"


class FilingStatus(StrEnum):
    """Progress of an asynchronous move, copy, template-library copy or
    templatification: each answers with its Filing. Values from bc3
    app/models/filing.rb (`enum :status`).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    PENDING = "pending"
    PROCESSING = "processing"
    COMPLETED = "completed"
    FAILED = "failed"


class FirstWeekDay(StrEnum):
    """FirstWeekDay (open enum)."""

    SUNDAY = "Sunday"
    MONDAY = "Monday"
    TUESDAY = "Tuesday"
    WEDNESDAY = "Wednesday"
    THURSDAY = "Thursday"
    FRIDAY = "Friday"
    SATURDAY = "Saturday"


class GoogleDocumentType(StrEnum):
    """One of "doc", "sheet", "slide", "other". Values from bc3
    app/models/google_document.rb (`enum :document_type`). On the way in an
    unrecognized value is rejected up front with a field-keyed 422
    ({"errors": {"document_type": ["is not a valid document type"]}}) rather
    than reaching validation.
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    DOC = "doc"
    SHEET = "sheet"
    SLIDE = "slide"
    OTHER = "other"


class NotificationSettingsState(StrEnum):
    """Whether a person's notifications are on, and if not, why. Values from bc3
    app/models/user/notifications_setting.rb (`#state`).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    ON = "on"
    SNOOZED = "snoozed"
    OFF_BY_CHOICE = "off_by_choice"
    OFF_BY_SCHEDULE = "off_by_schedule"
    OFF_DE_FACTO = "off_de_facto"


class ProjectConstructionStatus(StrEnum):
    """Progress of a project built from a template. Values from bc3
    app/models/template/project_construction.rb (`enum :status`).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    PENDING = "pending"
    PROCESSING = "processing"
    COMPLETED = "completed"
    FAILED = "failed"


class ProjectPurpose(StrEnum):
    """What a project is for. Values from bc3 app/models/project/purpose.rb
    (`enum_with_change_tracking :purpose`).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    TOPIC = "topic"
    TEAM = "team"
    COMPANY_HQ = "company_hq"
    GUIDE = "guide"


class ProjectStatus(StrEnum):
    """A project's (or template's) status: BC3's bucket status. Values from bc3
    app/models/bucket/status.rb (`enum_with_change_tracking :status`). The list
    filter takes a narrower set (ProjectStatusFilter).
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    ACTIVE = "active"
    DRAFTED = "drafted"
    ARCHIVED = "archived"
    TRASHED = "trashed"
    PLAYGROUNDED = "playgrounded"
    DELETED = "deleted"
    IMPORTING = "importing"


class RecordingStatus(StrEnum):
    """A recording's status. Values from bc3 app/models/recording/status.rb
    (`enum_with_change_tracking :status`). Every recording type shares it; the
    list filters take a narrower set.
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    ACTIVE = "active"
    DRAFTED = "drafted"
    ARCHIVED = "archived"
    TRASHED = "trashed"
    DELETED = "deleted"
    COPYING = "copying"


class RecordingType(StrEnum):
    """A recording's recordable type, as BC3 spells it (`recording.recordable_type`).
    Values from bc3 app/models/concerns/recordable.rb (`Recordable::CORE_TYPES`);
    `Recordable::TYPES` adds any configured `extra_types`, which is one more
    reason the set is open.
    Open: Basecamp can add a value. A value this SDK does not list still decodes,
    keeps its exact string, and is sent back unchanged."""

    ATTACHMENT = "Attachment"
    AUTOLINKED_IMAGE = "AutolinkedImage"
    CHAT_TRANSCRIPT = "Chat::Transcript"
    CHAT_LINES_CODE = "Chat::Lines::Code"
    CHAT_LINES_INTEGRATION = "Chat::Lines::Integration"
    CHAT_LINES_MEMBERSHIP_CHANGE = "Chat::Lines::MembershipChange"
    CHAT_LINES_PLAY = "Chat::Lines::Play"
    CHAT_LINES_REIMAGING = "Chat::Lines::Reimaging"
    CHAT_LINES_RENAMING = "Chat::Lines::Renaming"
    CHAT_LINES_RICH_TEXT = "Chat::Lines::RichText"
    CHAT_LINES_TEXT = "Chat::Lines::Text"
    CHAT_LINES_UPLOAD = "Chat::Lines::Upload"
    CLIENT_BOARD = "Client::Board"
    CLIENT_INTRODUCTION = "Client::Introduction"
    CLIENT_CORRESPONDENCE = "Client::Correspondence"
    CLIENT_FORWARD = "Client::Forward"
    CLIENT_REPLY = "Client::Reply"
    CLIENT_APPROVAL = "Client::Approval"
    CLIENT_APPROVAL_RESPONSE = "Client::Approval::Response"
    CLOUD_FILE = "CloudFile"
    COMMENT = "Comment"
    DOCK = "Dock"
    DOCUMENT = "Document"
    DOOR = "Door"
    EMBED = "Embed"
    GALLERY = "Gallery"
    GAUGE = "Gauge"
    GAUGE_NEEDLE = "Gauge::Needle"
    GOOGLE_DOCUMENT = "GoogleDocument"
    HILL_DOT = "Hill::Dot"
    HILL_VERSION = "Hill::Version"
    INBOX = "Inbox"
    INBOX_FORWARD = "Inbox::Forward"
    INBOX_REPLY = "Inbox::Reply"
    JOURNAL = "Journal"
    JOURNAL_ENTRY = "Journal::Entry"
    KANBAN_BOARDSET = "Kanban::Boardset"
    KANBAN_BOARD = "Kanban::Board"
    KANBAN_CARD = "Kanban::Card"
    KANBAN_COLUMN = "Kanban::Column"
    KANBAN_DONE_COLUMN = "Kanban::DoneColumn"
    KANBAN_NOT_NOW_COLUMN = "Kanban::NotNowColumn"
    KANBAN_ON_HOLD = "Kanban::OnHold"
    KANBAN_STEP = "Kanban::Step"
    KANBAN_TRIAGE = "Kanban::Triage"
    KANBAN_WORMHOLE = "Kanban::Wormhole"
    MESSAGE = "Message"
    MESSAGE_BOARD = "Message::Board"
    NOTEBOOK_NOTE = "Notebook::Note"
    PRINTOUT = "Printout"
    QUESTIONNAIRE = "Questionnaire"
    QUESTION = "Question"
    QUESTION_ANSWER = "Question::Answer"
    RELAY = "Relay"
    SCHEDULE = "Schedule"
    SCHEDULE_ENTRY = "Schedule::Entry"
    SCHEDULE_ENTRY_OCCURRENCE = "Schedule::Entry::Occurrence"
    TIMELINE = "Timeline"
    TIMESHEET = "Timesheet"
    TIMESHEET_ENTRY = "Timesheet::Entry"
    TODOSET = "Todoset"
    TODOLIST = "Todolist"
    TODO = "Todo"
    UPLOAD = "Upload"
    VAULT = "Vault"


class RecurrenceFrequency(StrEnum):
    """How often a recurring schedule entry or repeating to-do repeats: the nine
    values BC3's `RecurrenceSchedule` validates frequency against."""

    EVERY_DAY = "every_day"
    EVERY_WEEKDAY = "every_weekday"
    EVERY_WEEK = "every_week"
    EVERY_OTHER_WEEK = "every_other_week"
    EVERY_MONTH = "every_month"
    EVERY_DAY_OF_MONTH = "every_day_of_month"
    EVERY_YEAR = "every_year"
    CUSTOM_WEEK = "custom_week"
    CUSTOM_MONTH = "custom_month"


# Server-provided links (SPEC section 24): one type per kind, the URL string
# exactly as received. Construct one from a persisted string with
# `BookmarkLink("https://...")`.
BookmarkLink = NewType("BookmarkLink", str)
BubbleUpLink = NewType("BubbleUpLink", str)
StarLink = NewType("StarLink", str)
SubscriptionLink = NewType("SubscriptionLink", str)
SubtaskCompletionLink = NewType("SubtaskCompletionLink", str)
TodoCompletionLink = NewType("TodoCompletionLink", str)
UnreadLink = NewType("UnreadLink", str)

# Every link type by its kind, as the spec names it.
LINK_TYPES: dict[str, Any] = {
    "Bookmark": BookmarkLink,
    "BubbleUp": BubbleUpLink,
    "Star": StarLink,
    "Subscription": SubscriptionLink,
    "SubtaskCompletion": SubtaskCompletionLink,
    "TodoCompletion": TodoCompletionLink,
    "Unread": UnreadLink,
}

DirectUploadHeaders = dict[str, str]

FieldErrorMap = dict[str, list[str]]

WebhookHeadersMap = dict[str, str]


class Account(TypedDict):
    active: NotRequired[bool]
    created_at: DateTimeString
    frozen: NotRequired[bool]
    id: int
    limits: NotRequired[AccountLimits]
    logo: NotRequired[AccountLogo]
    name: str
    owner_name: NotRequired[str]
    paused: NotRequired[bool]
    settings: NotRequired[AccountSettings]
    subscription: NotRequired[AccountSubscription]
    trial: NotRequired[bool]
    trial_ends_on: NotRequired[DateString]
    updated_at: DateTimeString


class AccountLimits(TypedDict):
    can_archive_and_trash_projects: NotRequired[bool]
    can_create_projects: NotRequired[bool]
    can_create_users: NotRequired[bool]
    can_pin_projects: NotRequired[bool]
    can_upload_files: NotRequired[bool]


class AccountLogo(TypedDict):
    url: NotRequired[str]


class AccountSettings(TypedDict):
    company_hq_enabled: NotRequired[bool]
    projects_enabled: NotRequired[bool]
    teams_enabled: NotRequired[bool]


class AccountSubscription(TypedDict):
    clients: NotRequired[bool]
    logo: NotRequired[bool]
    project_limit: NotRequired[int]
    proper_name: NotRequired[str]
    short_name: NotRequired[str]
    teams: NotRequired[bool]
    templates: NotRequired[bool]
    timesheet: NotRequired[bool]


class AssignCardRequestContent(TypedDict):
    assignee_id: str


class BadRequestErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class Bookmark(TypedDict):
    created_at: DateTimeString
    id: int
    recording: Recording
    updated_at: DateTimeString


class BookmarkStatus(TypedDict):
    bookmarked: bool


class Boost(TypedDict):
    booster: NotRequired[Person]
    content: NotRequired[str]
    created_at: DateTimeString
    id: int
    recording: NotRequired[RecordingParent]


class BubbleUpStatus(TypedDict):
    bubble_up_at: DateTimeString | None
    bubbled: bool


class BucketCardsGroup(TypedDict):
    bucket: RecordingBucket
    cards: list[Card]


class BucketTodosGroup(TypedDict):
    bucket: RecordingBucket
    todos: list[Todo]


class Calendar(TypedDict):
    app_url: str
    color: str | None
    created_at: DateTimeString
    id: int
    name: str
    schedule_url: str
    type: str
    updated_at: DateTimeString
    url: str


class CalendarAttributes(TypedDict):
    color: str


class Campfire(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    created_at: DateTimeString
    creator: Person
    files_url: NotRequired[str]
    id: int
    inherits_status: bool
    lines_url: NotRequired[str]
    position: NotRequired[int]
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    topic: NotRequired[str]
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class CampfireLine(TypedDict):
    app_url: str
    attachments: NotRequired[list[CampfireLineAttachment]]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    content: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    id: int
    image_url: NotRequired[str]
    inherits_status: bool
    language: NotRequired[str]
    original: NotRequired[CampfireLineOriginal]
    original_id: NotRequired[int]
    parent: RecordingParent
    sound_url: NotRequired[str]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    uuid: NotRequired[Optional[str]]
    visible_to_clients: bool


class CampfireLineAttachment(TypedDict):
    byte_size: NotRequired[int]
    content_type: NotRequired[str]
    download_url: NotRequired[str]
    filename: NotRequired[str]
    height: NotRequired[Optional[int | float]]
    key: NotRequired[str]
    preview_url: NotRequired[str]
    previewable: NotRequired[bool]
    processing_preview: NotRequired[bool]
    thumbnail_url: NotRequired[str]
    title: NotRequired[str]
    url: NotRequired[str]
    width: NotRequired[Optional[int | float]]


class CampfireLineOriginal(TypedDict):
    app_url: str
    attachments: NotRequired[list[CampfireLineAttachment]]
    content: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    excerpt: NotRequired[str]
    id: int
    image_url: NotRequired[str]
    language: NotRequired[str]
    plain_text_content: NotRequired[str]
    sound_url: NotRequired[str]
    status: RecordingStatus | str
    title: str
    type: RecordingType | str
    url: str


class Card(TypedDict):
    app_url: str
    assignees: NotRequired[list[Person]]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    comment_count: NotRequired[int]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    completed: NotRequired[bool]
    # deprecated (source-only): This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.created_at instead
    completed_at: NotRequired[DateTimeString]
    # deprecated (source-only): This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.creator instead
    completer: NotRequired[Person]
    completion: NotRequired[RecordingCompletion]
    completion_subscribers: NotRequired[list[Person]]
    completion_url: NotRequired[str]
    content: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    due_on: NotRequired[Optional[DateString]]
    id: int
    inherits_status: bool
    parent: RecordingParent
    position: NotRequired[int]
    status: RecordingStatus | str
    steps: NotRequired[list[Subtask]]
    subscription_url: NotRequired[SubscriptionLink]
    subtasks_completed_count: NotRequired[int]
    subtasks_count: NotRequired[int]
    subtasks_url: NotRequired[str]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class CardColumn(TypedDict):
    app_url: str
    archived_cards_count: NotRequired[int]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    can_archive_or_trash: NotRequired[bool]
    can_move: NotRequired[bool]
    cards_count: NotRequired[int]
    cards_url: NotRequired[str]
    color: NotRequired[str]
    comment_count: NotRequired[int]
    # deprecated (source-only): This shape is deprecated since 2026-12: Never sent by Basecamp for a card column; read comment_count instead
    comments_count: NotRequired[int]
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    id: int
    inherits_status: bool
    on_hold: NotRequired[CardColumnOnHold]
    parent: RecordingParent
    position: NotRequired[int]
    status: RecordingStatus | str
    subscribers: NotRequired[list[Person]]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class CardColumnOnHold(TypedDict):
    cards_count: int
    cards_url: str
    created_at: DateTimeString
    id: int
    inherits_status: bool
    status: RecordingStatus | str
    title: str
    updated_at: DateTimeString


class CardTable(TypedDict):
    app_url: str
    archived_columns_count: NotRequired[int]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    can_move: NotRequired[bool]
    can_share_publicly: NotRequired[bool]
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    lists: NotRequired[list[CardColumn]]
    parent: NotRequired[RecordingParent]
    position: NotRequired[int]
    public_link_url: NotRequired[str]
    signed_stream_name: NotRequired[str]
    status: RecordingStatus | str
    subscribers: NotRequired[list[Person]]
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool
    wormholes: NotRequired[list[Wormhole]]


class Chatbot(TypedDict):
    app_url: NotRequired[str]
    command_url: NotRequired[str]
    created_at: DateTimeString
    id: int
    lines_url: NotRequired[str]
    service_name: str
    updated_at: DateTimeString
    url: NotRequired[str]


class ClientApproval(TypedDict):
    app_url: str
    approval_status: NotRequired[str]
    approver: NotRequired[Person]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: RecordingBucket
    content: NotRequired[str]
    content_attachments: list[RichTextAttachment]
    created_at: DateTimeString
    creator: Person
    due_on: NotRequired[DateString]
    id: int
    inherits_status: bool
    parent: RecordingParent
    replies_count: NotRequired[int]
    replies_url: NotRequired[str]
    responses: NotRequired[list[ClientApprovalResponse]]
    status: RecordingStatus | str
    subject: NotRequired[str]
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class ClientApprovalResponse(TypedDict):
    app_url: NotRequired[str]
    approved: NotRequired[bool]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: NotRequired[RecordingBucket]
    content: NotRequired[str]
    created_at: NotRequired[DateTimeString]
    creator: NotRequired[Person]
    id: NotRequired[int]
    inherits_status: NotRequired[bool]
    parent: NotRequired[RecordingParent]
    status: NotRequired[RecordingStatus | str]
    title: NotRequired[str]
    type: NotRequired[str]
    updated_at: NotRequired[DateTimeString]
    visible_to_clients: NotRequired[bool]


class ClientCompany(TypedDict):
    id: int
    name: str


class ClientCorrespondence(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: RecordingBucket
    content: NotRequired[str]
    content_attachments: list[RichTextAttachment]
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    parent: RecordingParent
    replies_count: NotRequired[int]
    replies_url: NotRequired[str]
    status: RecordingStatus | str
    subject: str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class ClientInvitationError(TypedDict):
    email_address: str | None
    messages: list[str]


class ClientInvitationErrors(TypedDict):
    errors: list[ClientInvitationError]


class ClientReply(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: RecordingBucket
    content: str
    content_attachments: list[RichTextAttachment]
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    parent: RecordingParent
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class ClientSide(TypedDict):
    """Deprecated: This shape is deprecated since 2024-01: Use Client Visibility feature instead"""

    app_url: NotRequired[str]
    url: NotRequired[str]


class CloudFile(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    color: NotRequired[Optional[str]]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    id: int
    inherits_status: bool
    parent: RecordingParent
    position: NotRequired[int]
    service: CloudFileService
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class CloudFileService(TypedDict):
    code: str
    example_url: str
    name: str
    supporting_text: NotRequired[str]
    valid_patterns: list[str]


class Comment(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts: NotRequired[list[Boost]]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    content: str
    content_attachments: list[RichTextAttachment]
    content_version: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    excerpt: NotRequired[str]
    id: int
    inherits_status: bool
    original: NotRequired[CommentOriginal]
    original_id: NotRequired[int]
    parent: RecordingParent
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class CommentOriginal(TypedDict):
    app_url: str
    content: str
    content_attachments: list[RichTextAttachment]
    created_at: DateTimeString
    creator: Person
    id: int
    status: RecordingStatus | str
    title: NotRequired[str]
    type: NotRequired[RecordingType | str]
    url: str


class ContentVersionConflictErrorResponseContent(TypedDict):
    content_version: str
    error: str


class CopyRecordingRequestContent(TypedDict):
    destination_project_id: NotRequired[int]
    filing_destination_id: NotRequired[int]
    include_comments: NotRequired[bool]
    parent_id: NotRequired[int]


class CreateAttachmentResponseContent(TypedDict):
    attachable_sgid: NotRequired[str]
    byte_size: NotRequired[int]
    caption: NotRequired[Optional[str]]
    content_type: NotRequired[str]
    download_url: NotRequired[str]
    filename: NotRequired[str]
    height: NotRequired[Optional[int | float]]
    id: NotRequired[int]
    key: NotRequired[str]
    preview_url: NotRequired[str]
    previewable: NotRequired[bool]
    processing_preview: NotRequired[bool]
    sgid: NotRequired[str]
    status_url: NotRequired[str]
    thumbnail_url: NotRequired[str]
    width: NotRequired[Optional[int | float]]


class CreateBubbleUpRequestContent(TypedDict):
    at: NotRequired[str]


class CreateCampfireLineRequestContent(TypedDict):
    command: NotRequired[str]
    content: NotRequired[str]
    content_type: NotRequired[str]
    excerpt: NotRequired[str]
    name: NotRequired[str]
    original_id: NotRequired[int]
    service_name: NotRequired[str]
    sgid: NotRequired[list[str]]
    type: NotRequired[str]
    uuid: NotRequired[str]


class CreateCardColumnRequestContent(TypedDict):
    description: NotRequired[str]
    title: str


class CreateCardRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    content: NotRequired[str]
    due_on: NotRequired[DateString]
    notify: NotRequired[bool]
    title: str


class CreateCardStepRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    due_on: NotRequired[DateString]
    title: str


class CreateChatbotRequestContent(TypedDict):
    command_url: NotRequired[str]
    service_name: str


class CreateClientRequest(TypedDict):
    company_name: NotRequired[str]
    email_address: str
    name: NotRequired[str]
    title: NotRequired[str]


class CreateCloudFileRequestContent(TypedDict):
    description: NotRequired[str]
    service: str
    subscriptions: NotRequired[list[int]]
    title: NotRequired[str]
    url: str
    visible_to_clients: NotRequired[bool]


class CreateCommentRequestContent(TypedDict):
    content: str
    excerpt: NotRequired[str]
    original_id: NotRequired[int]


class CreateDeviceRequestContent(TypedDict):
    name: str
    platform: DevicePlatform | str
    token: str
    uuid: str


class CreateDirectUploadRequestContent(TypedDict):
    blob: DirectUploadBlob


class CreateDirectUploadResponseContent(TypedDict):
    attachable_sgid: str
    byte_size: NotRequired[int]
    content_type: NotRequired[str]
    direct_upload: DirectUploadTarget
    filename: NotRequired[str]
    id: int
    preview_status_url: NotRequired[str]
    previewable: NotRequired[bool]


class CreateDocumentRequestContent(TypedDict):
    content: NotRequired[str]
    status: NotRequired[str]
    subscriptions: NotRequired[list[int]]
    title: str
    visible_to_clients: NotRequired[bool]


class CreateDoorPayload(TypedDict):
    description: NotRequired[str]
    service: str
    title: NotRequired[str]
    url: str


class CreateDoorRequestContent(TypedDict):
    door: CreateDoorPayload
    visible_to_clients: NotRequired[bool]


class CreateEmbedRequestContent(TypedDict):
    url: str


class CreateEventBoostRequestContent(TypedDict):
    content: str


class CreateFolderRequestContent(TypedDict):
    name: NotRequired[str]
    project_ids: NotRequired[list[int]]


class CreateGaugeNeedleRequestContent(TypedDict):
    gauge_needle: GaugeNeedlePayload
    notify: NotRequired[str]
    subscriptions: NotRequired[list[int]]


class CreateGoogleDocumentRequestContent(TypedDict):
    description: NotRequired[str]
    document_type: GoogleDocumentType | str
    status: NotRequired[str]
    subscriptions: NotRequired[list[int]]
    title: NotRequired[str]
    url: str
    visible_to_clients: NotRequired[bool]


class CreateHillChartVersionRequestContent(TypedDict):
    description: NotRequired[str]
    dots: NotRequired[list[HillChartDotPosition]]
    subscriptions: NotRequired[list[int]]


class CreateLineupMarkerRequestContent(TypedDict):
    date: DateString
    name: str


class CreateLinkPreviewRequestContent(TypedDict):
    url: str


class CreateMessageRequestContent(TypedDict):
    category_id: NotRequired[int]
    content: NotRequired[str]
    status: NotRequired[str]
    subject: str
    subscriptions: NotRequired[list[int]]
    visible_to_clients: NotRequired[bool]


class CreateMessageTypeRequestContent(TypedDict):
    icon: str
    name: str


class CreatePersonRequest(TypedDict):
    company_name: NotRequired[str]
    email_address: str
    name: str
    title: NotRequired[str]


class CreatePingRequestContent(TypedDict):
    new_group: NotRequired[bool]
    user_ids: list[int]


class CreateProjectFromTemplateRequestContent(TypedDict):
    project: ProjectConstructionAttributes


class CreateProjectRequestContent(TypedDict):
    admissions: NotRequired[AdmissionsPolicy | str]
    color: NotRequired[str]
    description: NotRequired[str]
    name: str
    purpose: NotRequired[ProjectPurpose | str]
    timesheet_enabled: NotRequired[bool]
    wallpaper_mode: NotRequired[str]


class CreateQuestionRequestContent(TypedDict):
    schedule: QuestionScheduleInput
    title: str
    visible_to_clients: NotRequired[bool]


class CreateRecordingBoostRequestContent(TypedDict):
    content: str


class CreateReplyRequestContent(TypedDict):
    content: str


class CreateScheduleEntryRequestContent(TypedDict):
    all_day: NotRequired[bool]
    description: NotRequired[str]
    ends_at: DateOrDateTimeString
    highlighted: NotRequired[bool]
    notify: NotRequired[bool]
    participant_ids: NotRequired[list[int]]
    recurrence_schedule: NotRequired[ScheduleEntryRecurrence]
    recurs_until: NotRequired[DateString]
    starts_at: DateOrDateTimeString
    status: NotRequired[str]
    subscriptions: NotRequired[list[int]]
    summary: str
    time_zone_name: NotRequired[str]
    url: NotRequired[str]
    visible_to_clients: NotRequired[bool]


class CreateStreamTicketResponseContent(TypedDict):
    expires_in: int
    ticket: str
    url: str


class CreateSubtaskRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    due_on: NotRequired[DateString]
    title: str


class CreateTemplateLibraryCardTableRequestContent(TypedDict):
    name: str


class CreateTemplateLibraryCopyRequestContent(TypedDict):
    adding_people_confirmed: NotRequired[bool]
    destination_parent_id: NotRequired[int]
    destination_project_id: NotRequired[int]
    template_recording_id: int


class CreateTemplateLibraryTodolistRequestContent(TypedDict):
    description: NotRequired[str]
    name: str


class CreateTemplateRequestContent(TypedDict):
    description: NotRequired[str]
    name: str


class CreateTemplatificationRequestContent(TypedDict):
    copy_assignments: NotRequired[bool]
    copy_comments: NotRequired[bool]
    move_cards_to_triage: NotRequired[bool]
    template_name: NotRequired[str]


class CreateTimesheetEntryRequestContent(TypedDict):
    date: DateString
    description: NotRequired[str]
    hours: str
    person_id: NotRequired[int]


class CreateTodoRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    completion_subscriber_ids: NotRequired[list[int]]
    content: str
    description: NotRequired[str]
    due_on: NotRequired[DateString]
    notify: NotRequired[bool]
    repetition_schedule_attributes: NotRequired[TodoRepetitionScheduleAttributes]
    starts_on: NotRequired[DateString]


class CreateTodolistGroupRequestContent(TypedDict):
    color: NotRequired[str]
    name: str


class CreateTodolistRequestContent(TypedDict):
    description: NotRequired[str]
    name: str
    track_todolist: NotRequired[bool]
    visible_to_clients: NotRequired[bool]


class CreateTodosetTodoRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    completion_subscriber_ids: NotRequired[list[int]]
    content: str
    description: NotRequired[str]
    due_on: NotRequired[DateString]
    notify: NotRequired[bool]
    repetition_schedule_attributes: NotRequired[TodoRepetitionScheduleAttributes]
    starts_on: NotRequired[DateString]


class CreateToolRequestContent(TypedDict):
    title: NotRequired[str]
    tool_type: str
    visible_to_clients: NotRequired[bool]


class CreateUploadRequestContent(TypedDict):
    attachable_sgid: str
    base_name: NotRequired[str]
    description: NotRequired[str]
    notify: NotRequired[str]
    subscriptions: NotRequired[list[int]]
    visible_to_clients: NotRequired[bool]


class CreateUploadVersionRequestContent(TypedDict):
    attachable_sgid: str
    base_name: NotRequired[str]
    description: NotRequired[str]
    notify: NotRequired[str]
    subscriptions: NotRequired[list[int]]


class CreateVaultRequestContent(TypedDict):
    title: str


class CreateWebhookRequestContent(TypedDict):
    active: NotRequired[bool]
    payload_url: str
    types: list[str]


class CreateWormholeRequestContent(TypedDict):
    destination_recording_id: int


class Device(TypedDict):
    created_at: DateTimeString
    id: int
    name: str
    platform: NotRequired[DevicePlatform | str | None]
    token: str
    updated_at: DateTimeString
    user_id: int
    uuid: NotRequired[str | None]


class DirectUploadBlob(TypedDict):
    byte_size: int
    content_type: str
    filename: str


class DirectUploadTarget(TypedDict):
    headers: DirectUploadHeaders
    url: str


class DockItem(TypedDict):
    app_url: str
    enabled: bool
    id: int
    name: str
    position: NotRequired[Optional[int]]
    title: str
    url: str


class Document(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    color: NotRequired[Optional[str]]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    content: NotRequired[str]
    content_attachments: list[RichTextAttachment]
    content_version: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    parent: RecordingParent
    position: NotRequired[int]
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class Door(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: RecordingBucket
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    id: int
    inherits_status: bool
    position: NotRequired[int]
    service: DoorService
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class DoorService(TypedDict):
    code: NotRequired[str]
    example_url: NotRequired[str]
    name: NotRequired[str]
    supporting_text: NotRequired[str]
    valid_patterns: NotRequired[list[str]]


class Draft(TypedDict):
    app_url: str
    bucket: DraftBucket
    created_at: DateTimeString
    excerpt: str
    id: int
    parent: DraftParent | None
    scheduled_posting_at: DateTimeString | None
    title: str
    type: str
    updated_at: DateTimeString


class DraftBucket(TypedDict):
    app_url: str
    id: int
    name: str


class DraftParent(TypedDict):
    app_url: str
    id: int
    title: str


class Embed(TypedDict):
    content: NotRequired[str]
    content_type: NotRequired[str]
    image_url: NotRequired[Optional[str]]
    sgid: str
    status: EmbedStatus | str
    type: NotRequired[str]
    url: str


class EnableOutOfOfficeRequestContent(TypedDict):
    out_of_office: OutOfOfficePayload


class Event(TypedDict):
    action: str
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    details: NotRequired[EventDetails]
    id: int
    performed_by: NotRequired[Person]
    recording_id: int


class EventDetails(TypedDict):
    added_person_ids: NotRequired[list[int]]
    notified_recipient_ids: NotRequired[list[int]]
    removed_person_ids: NotRequired[list[int]]


class EverythingFile(TypedDict):
    app_download_url: NotRequired[str]
    app_url: NotRequired[str]
    attachable_sgid: NotRequired[str]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: NotRequired[RecordingBucket]
    byte_size: NotRequired[int]
    color: NotRequired[Optional[str]]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    content: NotRequired[str]
    content_attachments: NotRequired[list[RichTextAttachment]]
    content_type: NotRequired[str]
    content_version: NotRequired[str]
    created_at: NotRequired[DateTimeString]
    creator: NotRequired[Person]
    description: NotRequired[str]
    description_attachments: NotRequired[list[RichTextAttachment]]
    download_url: NotRequired[str]
    filename: NotRequired[str]
    height: NotRequired[Optional[int | float]]
    id: NotRequired[int]
    inherits_status: NotRequired[bool]
    parent: NotRequired[RecordingParent]
    position: NotRequired[int]
    preview_url: NotRequired[str]
    previewable: NotRequired[bool]
    status: NotRequired[RecordingStatus | str]
    subscription_url: NotRequired[SubscriptionLink]
    thumbnail_url: NotRequired[str]
    title: NotRequired[str]
    type: NotRequired[str]
    updated_at: NotRequired[DateTimeString]
    url: NotRequired[str]
    visible_to_clients: NotRequired[bool]
    width: NotRequired[Optional[int | float]]


class FeedEvent(TypedDict):
    action: str
    bucket_id: int
    created_at: DateTimeString
    creator_id: int
    details: NotRequired[Any]
    event_type: str
    id: int
    kind: str
    performed_by_id: NotRequired[int | None]
    recording_id: int


class FeedFilterMismatchErrorResponseContent(TypedDict):
    error: str
    filters_digest: str
    position_digest: str


class FeedPositionGoneErrorResponseContent(TypedDict):
    epoch_after_id: int
    error: str
    resume: str


class FeedRequestErrorResponseContent(TypedDict):
    error: str
    reason: NotRequired[str]


class FieldKeyedErrors(TypedDict):
    errors: FieldErrorMap


class Filing(TypedDict):
    destination_recording: NotRequired[FilingDestinationRecording]
    id: int
    source_recording_id: int
    status: FilingStatus | str
    type: str
    url: str


class FilingDestinationRecording(TypedDict):
    app_url: str
    id: int
    type: RecordingType | str
    url: str


class Folder(TypedDict):
    bookmarked: NotRequired[bool]
    bucket_ids: list[int]
    color: str | None
    created_at: DateTimeString
    gauges_app_url: NotRequired[Optional[str]]
    gauges_url: str | None
    id: int
    image_url: str | None
    is_emoji_only_name: bool
    name: str
    star_url: StarLink
    type: str
    updated_at: DateTimeString
    url: str


class FolderWithProjects(TypedDict):
    bucket_ids: list[int]
    color: str | None
    created_at: DateTimeString
    gauges_app_url: NotRequired[Optional[str]]
    gauges_url: str | None
    id: int
    image_url: str | None
    is_emoji_only_name: bool
    name: str
    projects: list[Project]
    star_url: StarLink
    type: str
    updated_at: DateTimeString
    url: str


class ForbiddenErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


Forward = TypedDict(
    "Forward",
    {
        "app_url": str,
        "bookmark_url": NotRequired[BookmarkLink],
        "bucket": "TodoBucket",
        "content": NotRequired[str],
        "content_attachments": list["RichTextAttachment"],
        "created_at": DateTimeString,
        "creator": "Person",
        "from": NotRequired[Optional[str]],
        "id": int,
        "inherits_status": bool,
        "parent": "RecordingParent",
        "replies_count": NotRequired[int],
        "replies_url": NotRequired[str],
        "status": RecordingStatus | str,
        "subject": str,
        "subscription_url": NotRequired[SubscriptionLink],
        "title": str,
        "type": str,
        "updated_at": DateTimeString,
        "url": str,
        "visible_to_clients": bool,
    },
)


class ForwardReply(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    content: str
    content_attachments: list[RichTextAttachment]
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    parent: RecordingParent
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class Gauge(TypedDict):
    app_url: NotRequired[str]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: NotRequired[RecordingBucket]
    created_at: DateTimeString
    creator: NotRequired[Person]
    description: NotRequired[str]
    description_attachments: NotRequired[list[RichTextAttachment]]
    enabled: NotRequired[bool]
    id: int
    inherits_status: NotRequired[bool]
    last_needle_color: NotRequired[str]
    last_needle_position: NotRequired[int]
    previous_needle_position: NotRequired[Optional[int]]
    status: NotRequired[RecordingStatus | str]
    title: NotRequired[str]
    type: NotRequired[str]
    updated_at: DateTimeString
    url: NotRequired[str]
    visible_to_clients: NotRequired[bool]


class GaugeNeedle(TypedDict):
    app_url: NotRequired[str]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: NotRequired[RecordingBucket]
    color: NotRequired[str]
    comment_count: int
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    created_at: DateTimeString
    creator: NotRequired[Person]
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    id: int
    inherits_status: NotRequired[bool]
    parent: NotRequired[RecordingParent]
    position: NotRequired[int]
    status: NotRequired[RecordingStatus | str]
    subscription_url: NotRequired[SubscriptionLink]
    title: NotRequired[str]
    type: NotRequired[str]
    updated_at: DateTimeString
    url: NotRequired[str]
    visible_to_clients: NotRequired[bool]


class GaugeNeedlePayload(TypedDict):
    color: NotRequired[str]
    description: NotRequired[str]
    position: int


class GaugeNeedleUpdatePayload(TypedDict):
    description: str


class GaugeTogglePayload(TypedDict):
    enabled: bool


class GetAssignedTodosResponseContent(TypedDict):
    grouped_by: NotRequired[str]
    person: NotRequired[Person]
    todos: NotRequired[list[Todo]]


class GetHomeResponseContent(TypedDict):
    ordered_root_bucket_ids: list[int]
    projects: list[Project]
    stacks: list[Folder]


class GetMatchingPingGroupsResponseContent(TypedDict):
    forkable: bool
    matches: list[PingGroupMatch]


class GetMyAssignmentsResponseContent(TypedDict):
    non_priorities: list[MyAssignment]
    priorities: list[MyAssignment]


class GetMyNotificationsResponseContent(TypedDict):
    bubble_ups: list[Notification]
    bubble_ups_count: int
    memories: list[Notification]
    reads: list[Notification]
    scheduled_bubble_ups: NotRequired[list[Notification]]
    scheduled_bubble_ups_count: int
    unreads: list[Notification]


class GetMyUpcomingScheduleResponseContent(TypedDict):
    assignables: list[UpcomingAssignable]
    recurring_schedule_entry_occurrences: list[UpcomingScheduleEntry]
    schedule_entries: list[UpcomingScheduleEntry]


class GetNavigationAssignmentsResponseContent(TypedDict):
    non_priorities: list[MyAssignment]
    priorities: list[MyAssignment]


class GetNavigationPingsResponseContent(TypedDict):
    recents: NotRequired[list[NavigationPingRecent]]
    unreads: list[NavigationPingUnread]


class GetOverdueTodosResponseContent(TypedDict):
    over_a_month_late: NotRequired[list[Todo]]
    over_a_week_late: NotRequired[list[Todo]]
    over_three_months_late: NotRequired[list[Todo]]
    under_a_week_late: NotRequired[list[Todo]]


class GetPersonProgressResponseContent(TypedDict):
    events: list[TimelineEvent]
    person: Person


class GetUpcomingScheduleResponseContent(TypedDict):
    assignables: list[UpcomingAssignable]
    recurring_schedule_entry_occurrences: list[UpcomingScheduleEntry]
    schedule_entries: list[UpcomingScheduleEntry]


class GoogleDocument(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    color: NotRequired[Optional[str]]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    document_type: GoogleDocumentType | str
    id: int
    inherits_status: bool
    parent: RecordingParent
    position: NotRequired[int]
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class HillChart(TypedDict):
    app_update_url: NotRequired[str]
    app_versions_url: NotRequired[str]
    dots: NotRequired[list[HillChartDot]]
    enabled: bool
    stale: bool
    updated_at: NotRequired[DateTimeString]
    versions_url: NotRequired[str]


class HillChartDot(TypedDict):
    app_url: NotRequired[str]
    color: str
    id: int
    label: str
    position: int
    url: NotRequired[str]


class HillChartDotPosition(TypedDict):
    id: int
    position: int


class HillChartVersion(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    dots: list[HillChartVersionDot]
    id: int
    inherits_status: bool
    parent: RecordingParent
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class HillChartVersionDot(TypedDict):
    app_url: NotRequired[str]
    color: str
    id: NotRequired[int | None]
    label: str
    position: int
    url: NotRequired[str]


class Inbox(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    created_at: DateTimeString
    creator: Person
    forwards_count: NotRequired[int]
    forwards_url: NotRequired[str]
    id: int
    inherits_status: bool
    position: NotRequired[int]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class InboxItem(TypedDict):
    addressed_at: DateTimeString
    addressing_id: int
    event: FeedEvent
    reason: str


class InboxPositionGoneErrorResponseContent(TypedDict):
    error: str
    resume: str


class InternalServerErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class LineupMarker(TypedDict):
    created_at: DateTimeString
    date: DateString
    id: int
    name: str
    updated_at: DateTimeString


class LinkPreview(TypedDict):
    description: str
    image: NotRequired[Optional[str]]
    title: str
    url: str


class MarkAsReadRequestContent(TypedDict):
    readables: list[str]


class Message(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    category: NotRequired[RecordingCategory]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    content: str
    content_attachments: list[RichTextAttachment]
    content_version: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    parent: RecordingParent
    status: RecordingStatus | str
    subject: str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class MessageBoard(TypedDict):
    app_messages_url: NotRequired[str]
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    messages_count: NotRequired[int]
    messages_url: NotRequired[str]
    position: NotRequired[int]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class MessageType(TypedDict):
    created_at: DateTimeString
    icon: str
    id: int
    name: str
    updated_at: DateTimeString


class MoveCardColumnRequestContent(TypedDict):
    position: NotRequired[int]
    source_id: int
    target_id: int


class MoveCardRequestContent(TypedDict):
    column_id: int
    position: NotRequired[int]


class MoveRecordingRequestContent(TypedDict):
    destination_project_id: NotRequired[int]
    filing_destination_id: NotRequired[int]
    parent_id: NotRequired[int]


class MoveRecordingToVaultRequestContent(TypedDict):
    parent_id: int
    position: NotRequired[int]


class MyAssignment(TypedDict):
    app_url: str
    assignees: list[MyAssignmentAssignee]
    bucket: MyAssignmentBucket
    children: list[MyAssignment]
    comments_count: int
    completed: bool
    content: str
    due_on: NotRequired[Optional[DateString]]
    has_description: bool
    id: int
    parent: MyAssignmentParent
    priority_recording_id: NotRequired[int]
    starts_on: NotRequired[Optional[DateString]]
    type: str


class MyAssignmentAssignee(TypedDict):
    avatar_url: str
    id: int
    name: str


class MyAssignmentBucket(TypedDict):
    app_url: str
    id: int
    name: str


class MyAssignmentParent(TypedDict):
    app_url: str
    id: int
    title: str


class MyAssignmentProject(TypedDict):
    app_url: str
    id: int
    lists: list[MyAssignmentProjectList]
    name: str
    starred: bool


class MyAssignmentProjectList(TypedDict):
    app_url: str
    assignments: list[MyAssignment]
    id: int
    title: str
    type: RecordingType | str


class MyNote(TypedDict):
    app_url: str
    content: str
    content_attachments: list[RichTextAttachment]
    created_at: DateTimeString | None
    id: int | None
    type: str
    updated_at: DateTimeString | None
    url: str


class MyNoteAttributes(TypedDict):
    content: str


class NavigationPingRecent(TypedDict):
    app_url: str
    avatar_url: str
    bookmark_url: BookmarkLink
    created_at: DateTimeString
    edit_title_url: NotRequired[str]
    id: int
    image_url: NotRequired[str]
    links: PingLinks
    named: bool
    people: list[Person]
    room_url: str
    text_excerpt: NotRequired[str]
    text_excerpt_author: NotRequired[Person]
    title: str
    unread_url: NotRequired[UnreadLink]
    updated_at: DateTimeString
    url: str


class NavigationPingUnread(TypedDict):
    app_url: str
    avatar_url: str
    bookmark_url: BookmarkLink
    created_at: DateTimeString
    edit_title_url: NotRequired[str]
    id: int
    image_url: NotRequired[str]
    links: PingLinks
    named: bool
    people: list[Person]
    read_at: NotRequired[DateTimeString]
    room_url: str
    text_excerpt: NotRequired[str]
    text_excerpt_author: NotRequired[Person]
    title: str
    unread_at: NotRequired[DateTimeString]
    unread_count: NotRequired[int]
    unread_url: NotRequired[UnreadLink]
    updated_at: DateTimeString
    url: str


class NotFoundErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class Notification(TypedDict):
    app_url: str
    avatar_url: NotRequired[str]
    bookmark_url: BookmarkLink
    bubble_up_at: NotRequired[DateTimeString]
    bubble_up_url: NotRequired[BubbleUpLink]
    bucket_name: str
    content_excerpt: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    external_url: NotRequired[Optional[str]]
    icon_type: str
    id: int
    image_url: NotRequired[str]
    memory_url: NotRequired[str]
    named: NotRequired[bool]
    participants: NotRequired[list[Person]]
    previewable_attachments: NotRequired[list[PreviewableAttachment]]
    read_at: NotRequired[Optional[DateTimeString]]
    readable_identifier: str
    readable_sgid: str
    section: str
    subscribed: bool
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    unread_at: NotRequired[Optional[DateTimeString]]
    unread_count: int
    unread_url: UnreadLink
    updated_at: DateTimeString


class NotificationSettings(TypedDict):
    hide_badge_counts: bool
    refresh_at: NotRequired[DateTimeString]
    refresh_in: NotRequired[int]
    sort_pings_first: bool
    state: NotificationSettingsState | str


class OutOfOffice(TypedDict):
    back_on_date: NotRequired[DateString]
    enabled: NotRequired[bool]
    end_date: NotRequired[DateString]
    ongoing: NotRequired[bool]
    person: NotRequired[OutOfOfficePerson]
    start_date: NotRequired[DateString]


class OutOfOfficePayload(TypedDict):
    end_date: DateString
    start_date: DateString


class OutOfOfficePerson(TypedDict):
    avatar_url: str
    id: int
    name: str


class PauseQuestionResponseContent(TypedDict):
    paused: NotRequired[bool]


class PeopleConfirmationRequiredErrorResponseContent(TypedDict):
    error: str
    people: list[TemplateLibraryConfirmationPerson]


class Person(TypedDict):
    admin: NotRequired[bool]
    attachable_sgid: NotRequired[Optional[str]]
    avatar_url: NotRequired[str]
    bio: NotRequired[str | None]
    boss: NotRequired[PersonBoss]
    can_access_hill_charts: NotRequired[bool]
    can_access_timesheet: NotRequired[bool]
    can_manage_people: NotRequired[bool]
    can_manage_projects: NotRequired[bool]
    can_ping: NotRequired[bool]
    client: NotRequired[bool]
    company: NotRequired[PersonCompany]
    created_at: NotRequired[DateTimeString]
    email_address: NotRequired[str | None]
    employee: NotRequired[bool]
    id: int
    system_label: NotRequired[str]
    location: NotRequired[str | None]
    name: str
    out_of_office: NotRequired[PersonOutOfOffice]
    owner: NotRequired[bool]
    personable_type: NotRequired[str]
    tagline: NotRequired[str | None]
    time_zone: NotRequired[str]
    title: NotRequired[str | None]
    tombstoned_at: NotRequired[DateTimeString]
    updated_at: NotRequired[DateTimeString]


class PersonBoss(TypedDict):
    id: int
    name: str


class PersonCompany(TypedDict):
    id: int
    name: str


class PersonOutOfOffice(TypedDict):
    back_on_date: NotRequired[str]
    end_date: NotRequired[str]
    start_date: NotRequired[str]


class Ping(TypedDict):
    app_url: str
    avatar_url: str
    bookmark_url: BookmarkLink
    created_at: DateTimeString
    edit_title_url: NotRequired[str]
    id: int
    image_url: NotRequired[str]
    links: PingLinks
    named: bool
    people: list[Person]
    room_url: str
    title: str
    updated_at: DateTimeString
    url: str


class PingAutocompletable(TypedDict):
    agent: NotRequired[bool]
    avatar_url: str
    client: NotRequired[bool]
    company_id: NotRequired[int | None]
    company_name: NotRequired[str | None]
    description: NotRequired[str]
    employee: NotRequired[bool]
    mentionable: NotRequired[PingAutocompletableMentionable]
    name: str
    out_of_office: NotRequired[PingAutocompletableOutOfOffice]
    rank: NotRequired[int]
    status: NotRequired[str]
    type: str
    url: NotRequired[str]
    value: Any


class PingAutocompletableMentionable(TypedDict):
    gid: str
    name: str
    sgid: str
    type: str


class PingAutocompletableOutOfOffice(TypedDict):
    back_on_date: str
    end_date: str
    start_date: str


class PingGroupMatch(TypedDict):
    app_url: str
    avatar_url: str
    created_at: DateTimeString
    id: int
    image_url: NotRequired[str]
    named: bool
    people: list[Person]
    title: str
    updated_at: DateTimeString
    url: str


class PingLinks(TypedDict):
    files: str
    lines: str


class PollEventsResponseContent(TypedDict):
    events: list[FeedEvent]
    next: NotRequired[str]
    position: str


class PollInboxResponseContent(TypedDict):
    items: list[InboxItem]
    next: NotRequired[str]
    position: str


class Preferences(TypedDict):
    app_url: NotRequired[str]
    first_week_day: NotRequired[str]
    time_format: NotRequired[str]
    time_zone_name: NotRequired[str]
    url: NotRequired[str]


class PreferencesPayload(TypedDict):
    first_week_day: NotRequired[str]
    time_format: NotRequired[str]
    time_zone_name: NotRequired[str]


class PreviewableAttachment(TypedDict):
    # deprecated (source-only): This shape is deprecated since 2026-12: Never sent by Basecamp; read the notification's app_url instead
    app_url: NotRequired[str]
    attachable_sgid: NotRequired[str]
    byte_size: NotRequired[int]
    caption: NotRequired[Optional[str]]
    content_type: NotRequired[str]
    download_url: NotRequired[str]
    filename: NotRequired[str]
    # deprecated (source-only): This shape is deprecated since 2026-12: Never sent by Basecamp; read byte_size instead
    filesize: NotRequired[int]
    height: NotRequired[int]
    id: NotRequired[int]
    key: NotRequired[str]
    preview_url: NotRequired[str]
    previewable: NotRequired[bool]
    processing_preview: NotRequired[bool]
    sgid: NotRequired[str]
    status_url: NotRequired[str]
    thumbnail_url: NotRequired[str]
    # deprecated (source-only): This shape is deprecated since 2026-12: Never sent by Basecamp; read download_url for the file, or preview_url for an image of it
    url: NotRequired[str]
    width: NotRequired[int]


class PrioritizeAssignmentRequestContent(TypedDict):
    id: int


class Project(TypedDict):
    all_access: NotRequired[bool]
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bookmarked: NotRequired[bool]
    client_company: NotRequired[ClientCompany]
    clients_enabled: NotRequired[bool]
    # deprecated (source-only): This shape is deprecated since 2024-01: Use Client Visibility feature instead
    clientside: NotRequired[ClientSide]
    color: NotRequired[Optional[str]]
    created_at: DateTimeString
    description: NotRequired[Optional[str]]
    dock: NotRequired[list[DockItem]]
    end_date: NotRequired[DateString]
    id: int
    logo: NotRequired[ProjectLogo]
    name: str
    people: ProjectPeople
    purpose: NotRequired[ProjectPurpose | str]
    star_url: NotRequired[StarLink]
    starred: NotRequired[bool]
    start_date: NotRequired[DateString]
    status: ProjectStatus | str
    timesheet_enabled: NotRequired[bool]
    updated_at: DateTimeString
    url: str
    wallpaper: NotRequired[ProjectWallpaper]


class ProjectAccessResult(TypedDict):
    granted: NotRequired[list[Person]]
    revoked: NotRequired[list[Person]]


class ProjectClientEnablement(TypedDict):
    clients_enabled: bool


class ProjectConstruction(TypedDict):
    id: int
    project: NotRequired[Project]
    status: ProjectConstructionStatus | str
    url: NotRequired[str]


class ProjectConstructionAttributes(TypedDict):
    admissions: NotRequired[AdmissionsPolicy | str]
    description: NotRequired[str]
    name: str
    start_date: NotRequired[DateString]
    timesheet_enabled: NotRequired[bool]


class ProjectDirectoryEntry(TypedDict):
    app_url: str
    bookmark_url: BookmarkLink
    bookmarked: bool
    can_join: bool
    client_name: NotRequired[str]
    clients_enabled: NotRequired[bool]
    color: str | None
    description: NotRequired[str]
    id: int
    name: str
    purpose: NotRequired[ProjectPurpose | str]
    star_url: StarLink
    status: ProjectStatus | str


class ProjectLimitErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class ProjectLogo(TypedDict):
    url: str


class ProjectPeople(TypedDict):
    team: ProjectTeam


class ProjectTeam(TypedDict):
    count: int
    sample: list[ProjectTeamPerson]


class ProjectTeamPerson(TypedDict):
    avatar_url: str
    id: int
    name: str


class ProjectWallpaper(TypedDict):
    mode: str
    url: str


class Question(TypedDict):
    answers_count: NotRequired[int]
    answers_url: NotRequired[str]
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: RecordingBucket
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    parent: RecordingParent
    paused: NotRequired[bool]
    schedule: NotRequired[QuestionSchedule]
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class QuestionAnswer(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: RecordingBucket
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    content: str
    content_attachments: list[RichTextAttachment]
    created_at: DateTimeString
    creator: Person
    group_on: NotRequired[DateString]
    id: int
    inherits_status: bool
    parent: RecordingParent
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class QuestionAnswerPayload(TypedDict):
    content: str
    group_on: NotRequired[DateString]


class QuestionAnswerUpdatePayload(TypedDict):
    content: str
    group_on: NotRequired[DateString]


class QuestionReminder(TypedDict):
    group_on: NotRequired[DateString]
    question: NotRequired[Question]
    remind_at: NotRequired[DateTimeString]
    reminder_id: NotRequired[int]


class QuestionSchedule(TypedDict):
    days: NotRequired[list[int]]
    end_date: NotRequired[DateString]
    frequency: NotRequired[str]
    hour: NotRequired[int]
    minute: NotRequired[int]
    month_interval: NotRequired[int]
    start_date: NotRequired[DateString]
    week_instance: NotRequired[int]
    week_interval: NotRequired[int]


class QuestionScheduleInput(TypedDict):
    days: NotRequired[list[int]]
    frequency: NotRequired[str]
    start_date: NotRequired[DateString]
    time_of_day: NotRequired[str]
    week_instance: NotRequired[int]


class Questionnaire(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: RecordingBucket
    created_at: DateTimeString
    creator: Person
    id: int
    inherits_status: bool
    name: str
    questions_count: NotRequired[int]
    questions_url: NotRequired[str]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class RateLimitErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]
    retry_after: NotRequired[int]


Recording = TypedDict(
    "Recording",
    {
        "app_url": str,
        "bookmark_url": NotRequired[BookmarkLink],
        "boosts_count": NotRequired[int],
        "boosts_url": NotRequired[str],
        "bubble_up_url": NotRequired[BubbleUpLink],
        "bucket": "RecordingBucket",
        "category": NotRequired["RecordingCategory"],
        "comments_count": NotRequired[int],
        "comments_url": NotRequired[str],
        "content": NotRequired[str],
        "content_attachments": NotRequired[list["RichTextAttachment"]],
        "content_version": NotRequired[str],
        "created_at": DateTimeString,
        "creator": "Person",
        "description": NotRequired[Optional[str]],
        "description_attachments": NotRequired[list["RichTextAttachment"]],
        "excerpt": NotRequired[Optional[str]],
        "excerpt_highlight": NotRequired[Optional[str]],
        "from": NotRequired[str],
        "group_on": NotRequired[DateString],
        "id": int,
        "inherits_status": bool,
        "parent": NotRequired["RecordingParent"],
        "ping_title": NotRequired[str],
        "position": NotRequired[int],
        "referenced_at": NotRequired[DateTimeString],
        "replies_count": NotRequired[int],
        "replies_url": NotRequired[str],
        "service": NotRequired["DoorService"],
        "status": RecordingStatus | str,
        "subject": NotRequired[str],
        "subscription_url": NotRequired[SubscriptionLink],
        "subtasks_completed_count": NotRequired[int],
        "subtasks_count": NotRequired[int],
        "subtasks_url": NotRequired[str],
        "title": str,
        "type": RecordingType | str,
        "updated_at": DateTimeString,
        "url": str,
        "visible_to_clients": bool,
    },
)


class RecordingBucket(TypedDict):
    app_url: NotRequired[str]
    id: int
    name: str
    type: str


class RecordingCategory(TypedDict):
    icon: NotRequired[str]
    id: int
    name: str


class RecordingCompletion(TypedDict):
    created_at: DateTimeString
    creator: Person


class RecordingParent(TypedDict):
    app_url: str
    bucket: NotRequired[RecordingBucket]
    id: int
    title: str
    type: RecordingType | str
    url: str


class RecurrenceSchedule(TypedDict):
    days: NotRequired[Optional[list[int]]]
    duration: NotRequired[Optional[int]]
    end_date: NotRequired[Optional[DateString]]
    frequency: RecurrenceFrequency | str
    hour: int
    minute: int
    month_interval: NotRequired[Optional[int]]
    start_date: DateString
    week_instance: NotRequired[Optional[int]]
    week_interval: NotRequired[Optional[int]]


class ReorderUpNextRequestContent(TypedDict):
    position: int
    source_id: int


class ReplaceDocumentRequestContent(TypedDict):
    content: NotRequired[str]
    content_version: NotRequired[str]
    title: NotRequired[str]


class ReplaceScheduleEntryOccurrenceRequestContent(TypedDict):
    all_day: NotRequired[bool]
    apply_edits_to_future: NotRequired[bool]
    description: NotRequired[str]
    ends_at: DateOrDateTimeString
    highlighted: NotRequired[bool]
    participant_ids: NotRequired[list[int]]
    recurrence_schedule: NotRequired[ScheduleEntryRecurrence]
    recurs_until: NotRequired[DateString]
    starts_at: DateOrDateTimeString
    summary: NotRequired[str]
    url: NotRequired[str]


class ReplaceScheduleEntryRequestContent(TypedDict):
    all_day: NotRequired[bool]
    description: NotRequired[str]
    ends_at: DateOrDateTimeString
    highlighted: NotRequired[bool]
    notify: NotRequired[bool]
    participant_ids: NotRequired[list[int]]
    starts_at: DateOrDateTimeString
    summary: NotRequired[str]
    url: NotRequired[str]


class ReplaceTodoRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    completion_subscriber_ids: NotRequired[list[int]]
    content: str
    description: NotRequired[str]
    due_on: NotRequired[DateString]
    notify: NotRequired[bool]
    repetition_schedule_attributes: NotRequired[TodoRepetitionScheduleAttributes]
    starts_on: NotRequired[DateString]


class RepositionCardStepRequestContent(TypedDict):
    position: int
    source_id: int


class RepositionSubtaskRequestContent(TypedDict):
    position: int


class RepositionTodoRequestContent(TypedDict):
    parent_id: NotRequired[int]
    position: int


class RepositionTodolistGroupRequestContent(TypedDict):
    parent_id: NotRequired[int]
    position: int


class RepositionTodolistRequestContent(TypedDict):
    parent_id: NotRequired[int]
    position: int
    show_completed: NotRequired[bool]


class RepositionToolRequestContent(TypedDict):
    position: int


class ResumeQuestionResponseContent(TypedDict):
    paused: NotRequired[bool]


class RichTextAttachment(TypedDict):
    byte_size: int
    caption: NotRequired[Optional[str]]
    content_type: str
    download_url: str
    filename: str
    height: NotRequired[Optional[int | float]]
    id: int
    preview_url: str
    previewable: bool
    sgid: str
    thumbnail_url: str
    width: NotRequired[Optional[int | float]]


class Schedule(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    created_at: DateTimeString
    creator: Person
    entries_count: NotRequired[int]
    entries_url: NotRequired[str]
    id: int
    include_due_assignments: NotRequired[bool]
    inherits_status: bool
    position: NotRequired[int]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class ScheduleAttributes(TypedDict):
    end_date: NotRequired[DateString]
    start_date: NotRequired[DateString]


class ScheduleEntry(TypedDict):
    all_day: bool
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    ends_at: DateOrDateTimeString
    highlighted: NotRequired[bool]
    id: int
    inherits_status: bool
    join_url: NotRequired[str]
    parent: RecordingParent
    participants: NotRequired[list[Person]]
    recurrence_schedule: NotRequired[RecurrenceSchedule]
    starts_at: DateOrDateTimeString
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    summary: str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class ScheduleEntryRecurrence(TypedDict):
    days: NotRequired[list[int]]
    frequency: RecurrenceFrequency | str
    month_interval: NotRequired[int]
    week_instance: NotRequired[int]
    week_interval: NotRequired[int]


class SearchMetadata(TypedDict):
    default_bucket_label: str
    default_circle_label: str
    default_creator_label: str
    default_file_type_label: str
    default_type_label: str
    file_search_types: list[SearchType]
    recording_search_types: list[SearchType]


class SearchResult(TypedDict):
    all_day: NotRequired[bool]
    app_download_url: NotRequired[str]
    app_url: NotRequired[str]
    archived_cards_count: NotRequired[int]
    attachments: NotRequired[list[SearchResultAttachment]]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bubble_up_url: NotRequired[BubbleUpLink]
    bucket: NotRequired[RecordingBucket]
    byte_size: NotRequired[int]
    cards_count: NotRequired[int]
    cards_url: NotRequired[str]
    category: NotRequired[RecordingCategory]
    color: NotRequired[Optional[str]]
    comment_count: NotRequired[int]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    completed: NotRequired[bool]
    content: str | None
    content_attachments: NotRequired[list[RichTextAttachment]]
    content_type: NotRequired[str]
    created_at: NotRequired[DateTimeString]
    creator: NotRequired[Person]
    description: str | None
    description_attachments: NotRequired[list[RichTextAttachment]]
    documents_count: NotRequired[int]
    download_url: NotRequired[str]
    ends_at: NotRequired[DateOrDateTimeString]
    filename: NotRequired[str]
    height: NotRequired[Optional[int | float]]
    id: NotRequired[int]
    image_url: NotRequired[str]
    inherits_status: NotRequired[bool]
    language: NotRequired[str]
    name: NotRequired[str]
    on_hold: NotRequired[CardColumnOnHold]
    original: NotRequired[CampfireLineOriginal]
    original_id: NotRequired[int]
    parent: NotRequired[RecordingParent]
    plain_text_content: NotRequired[str]
    plain_text_description: NotRequired[str]
    position: NotRequired[int]
    preview_url: NotRequired[str]
    previewable: NotRequired[bool]
    sound_url: NotRequired[str]
    starts_at: NotRequired[DateOrDateTimeString]
    status: NotRequired[str]
    subject: NotRequired[str]
    subscribers: NotRequired[list[Person]]
    subscription_url: NotRequired[SubscriptionLink]
    summary: NotRequired[Optional[str]]
    thumbnail_url: NotRequired[str]
    title: NotRequired[str]
    type: NotRequired[str]
    updated_at: NotRequired[DateTimeString]
    uploads_count: NotRequired[int]
    url: NotRequired[str]
    vaults_count: NotRequired[int]
    visible_to_clients: NotRequired[bool]
    width: NotRequired[Optional[int | float]]


class SearchResultAttachment(TypedDict):
    byte_size: int
    caption: NotRequired[Optional[str]]
    content_type: str
    download_url: str
    filename: str
    height: NotRequired[Optional[int | float]]
    id: NotRequired[int]
    preview_url: NotRequired[str]
    previewable: NotRequired[bool]
    sgid: NotRequired[str]
    thumbnail_url: NotRequired[str]
    title: NotRequired[str]
    url: NotRequired[str]
    width: NotRequired[Optional[int | float]]


class SearchType(TypedDict):
    key: str | None
    value: str


class SetCardColumnColorRequestContent(TypedDict):
    color: str


class SetCardStepCompletionRequestContent(TypedDict):
    completion: str


class SetClientVisibilityRequestContent(TypedDict):
    visible_to_clients: bool


class SnoozeMyNotificationsRequestContent(TypedDict):
    duration: int


class StorageLimitErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class Subscription(TypedDict):
    count: int
    subscribed: bool
    subscribers: NotRequired[list[Person]]
    url: SubscriptionLink


class Subtask(TypedDict):
    app_url: str
    assignees: NotRequired[list[Person]]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    completed: NotRequired[bool]
    # deprecated (source-only): This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.created_at instead
    completed_at: NotRequired[DateTimeString]
    # deprecated (source-only): This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.creator instead
    completer: NotRequired[Person]
    completion: NotRequired[RecordingCompletion]
    completion_url: NotRequired[SubtaskCompletionLink]
    created_at: DateTimeString
    creator: Person
    due_on: NotRequired[DateString]
    id: int
    inherits_status: bool
    parent: RecordingParent
    position: NotRequired[int]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class Template(TypedDict):
    app_url: NotRequired[str]
    created_at: DateTimeString
    description: NotRequired[str]
    dock: NotRequired[list[DockItem]]
    id: int
    name: str
    status: NotRequired[ProjectStatus | str]
    updated_at: DateTimeString
    url: NotRequired[str]


class TemplateLibraryCardTables(TypedDict):
    bucket: RecordingBucket
    card_tables: list[Recording]
    kanban_boardset: RecordingParent | None


class TemplateLibraryConfirmationPerson(TypedDict):
    avatar_url: str
    id: int
    name: str


class TemplateLibraryCopy(TypedDict):
    destination_card_table: NotRequired[CardTable]
    destination_parent_id: int
    destination_todolist: NotRequired[Todolist]
    id: int
    source_recording_id: int
    status: FilingStatus | str
    url: str


class TemplateLibraryTodolists(TypedDict):
    bucket: RecordingBucket
    todolists: list[Todolist]
    todoset: RecordingParent


class Templatification(TypedDict):
    destination_card_table: NotRequired[CardTable]
    destination_todolist: NotRequired[Todolist]
    id: int
    source_recording_id: int
    status: FilingStatus | str
    url: str


class TimeZoneSuggestion(TypedDict):
    current_time_zone_label: str
    difference: NotRequired[Optional[int]]
    parts_on: NotRequired[Optional[DateString]]
    time_zone_label: str
    time_zone_name: str


class TimelineAttachment(TypedDict):
    app_download_url: NotRequired[str]
    app_url: NotRequired[str]
    attachable_sgid: NotRequired[str]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: NotRequired[TodoBucket]
    byte_size: NotRequired[int]
    caption: NotRequired[str]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    content_type: NotRequired[str]
    created_at: NotRequired[DateTimeString]
    creator: NotRequired[Person]
    description: NotRequired[str]
    description_attachments: NotRequired[list[RichTextAttachment]]
    download_url: NotRequired[str]
    filename: NotRequired[str]
    height: NotRequired[Optional[int | float]]
    id: NotRequired[int]
    inherits_status: NotRequired[bool]
    key: NotRequired[str]
    parent: NotRequired[RecordingParent]
    position: NotRequired[int]
    preview_url: NotRequired[str]
    previewable: NotRequired[bool]
    sgid: NotRequired[str]
    status: NotRequired[str]
    status_url: NotRequired[str]
    subscription_url: NotRequired[SubscriptionLink]
    thumbnail_url: NotRequired[str]
    title: NotRequired[str]
    type: NotRequired[str]
    updated_at: NotRequired[DateTimeString]
    url: NotRequired[str]
    visible_to_clients: NotRequired[bool]
    width: NotRequired[Optional[int | float]]


class TimelineBucket(TypedDict):
    app_url: NotRequired[str]
    id: int
    name: str
    url: NotRequired[str]


class TimelineEvent(TypedDict):
    action: NotRequired[str]
    app_url: NotRequired[str]
    attachments: NotRequired[list[TimelineAttachment]]
    avatars_sample: NotRequired[list[str]]
    bucket: NotRequired[TimelineBucket]
    created_at: NotRequired[DateTimeString]
    creator: NotRequired[Person]
    data: NotRequired[TimelineEventData]
    id: NotRequired[int]
    kind: NotRequired[str]
    parent_recording_id: NotRequired[int]
    summary_excerpt: NotRequired[Optional[str]]
    target: NotRequired[Optional[str]]
    title: NotRequired[str]
    url: NotRequired[str]


class TimelineEventData(TypedDict):
    all_day: bool
    ends_at: DateOrDateTimeString | None
    starts_at: DateOrDateTimeString | None


class TimesheetEntry(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    created_at: DateTimeString
    creator: Person
    date: NotRequired[DateString]
    description: NotRequired[str]
    hours: NotRequired[str]
    id: int
    inherits_status: bool
    parent: RecordingParent
    person: NotRequired[Person]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class Todo(TypedDict):
    app_url: str
    assignees: NotRequired[list[Person]]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    can_archive_or_trash: NotRequired[bool]
    can_move: NotRequired[bool]
    can_share_publicly: NotRequired[bool]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    completed: NotRequired[bool]
    completion: NotRequired[RecordingCompletion]
    completion_subscribers: NotRequired[list[Person]]
    completion_url: NotRequired[TodoCompletionLink]
    content: str
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    due_on: NotRequired[Optional[DateString]]
    id: int
    inherits_status: bool
    parent: TodoParent
    position: NotRequired[int]
    repetition_schedule: NotRequired[RecurrenceSchedule]
    starts_on: NotRequired[Optional[DateString]]
    status: RecordingStatus | str
    steps: NotRequired[list[Subtask]]
    subscription_url: NotRequired[SubscriptionLink]
    subtasks_completed_count: NotRequired[int]
    subtasks_count: NotRequired[int]
    subtasks_url: NotRequired[str]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class TodoBucket(TypedDict):
    app_url: NotRequired[str]
    id: int
    name: str
    type: str


class TodoParent(TypedDict):
    app_url: str
    id: int
    title: str
    type: RecordingType | str
    url: str


class TodoRepetitionPattern(TypedDict):
    days: NotRequired[list[int]]
    frequency: RecurrenceFrequency | str
    month_interval: NotRequired[int]
    week_instance: NotRequired[int]
    week_interval: NotRequired[int]


class TodoRepetitionScheduleAttributes(TypedDict):
    repeats_until: NotRequired[DateString]
    schedule: TodoRepetitionPattern


class Todolist(TypedDict):
    app_todos_url: NotRequired[str]
    app_url: str
    archived_groups_count: NotRequired[int]
    archived_todos_count: NotRequired[int]
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bubble_up_url: BubbleUpLink
    bucket: TodoBucket
    can_archive_or_trash: NotRequired[bool]
    can_move: NotRequired[bool]
    can_share_publicly: NotRequired[bool]
    color: str | None
    comments_app_url: str
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    completed: NotRequired[bool]
    completed_ratio: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    description: str
    description_attachments: list[RichTextAttachment]
    group_position_url: NotRequired[str]
    groups: NotRequired[list[Todolist]]
    groups_url: NotRequired[str]
    id: int
    inherits_status: bool
    name: str
    parent: TodoParent
    plain_text_description: NotRequired[str]
    position: NotRequired[int]
    recently_completed_todos: NotRequired[list[Todo]]
    remaining_todos: NotRequired[list[Todo]]
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    todos_url: NotRequired[str]
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class Todoset(TypedDict):
    # deprecated (source-only): This shape is deprecated since 2026-12: Never sent by Basecamp, which spells the key app_todoslists_url; read that instead
    app_todolists_url: NotRequired[str]
    app_todos_url: NotRequired[str]
    app_todoslists_url: NotRequired[str]
    app_url: str
    archived_todolists_count: NotRequired[int]
    archived_todos_count: NotRequired[int]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    can_move: NotRequired[bool]
    can_share_publicly: NotRequired[bool]
    completed: NotRequired[bool]
    completed_loose_todos_count: NotRequired[int]
    completed_ratio: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    hill_chart_url: NotRequired[str]
    id: int
    inherits_status: bool
    name: str
    position: NotRequired[int]
    status: RecordingStatus | str
    title: str
    todolists: NotRequired[list[TodosetTodolist]]
    todolists_count: NotRequired[int]
    todolists_url: NotRequired[str]
    todos_count: NotRequired[int]
    todos_url: NotRequired[str]
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


class TodosetTodolist(TypedDict):
    app_url: str
    completed: bool
    completed_ratio: str
    description: str | None
    id: int
    title: str
    url: str


class ToggleGaugeRequestContent(TypedDict):
    gauge: GaugeTogglePayload


class Tool(TypedDict):
    app_url: NotRequired[str]
    bookmark_url: NotRequired[BookmarkLink]
    bucket: NotRequired[RecordingBucket]
    created_at: DateTimeString
    creator: Person
    enabled: NotRequired[bool]
    id: int
    inherits_status: bool
    name: NotRequired[str]
    parent: NotRequired[RecordingParent]
    position: NotRequired[int]
    status: NotRequired[RecordingStatus | str]
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: NotRequired[str]
    visible_to_clients: bool


class UnauthorizedErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class Unread(TypedDict):
    identifier: str
    readable: str
    section: str


class UpcomingAssignable(TypedDict):
    app_url: str
    assignees: list[UpcomingSchedulePerson]
    bucket: UpcomingScheduleBucket
    comments_count: int
    completed: bool
    completion: NotRequired[UpcomingAssignableCompletion]
    completion_url: str
    content: str
    due_on: NotRequired[Optional[DateString]]
    id: int
    parent: UpcomingAssignableParent
    repeating: bool
    starts_on: NotRequired[Optional[DateString]]
    status: RecordingStatus | str
    type: str
    url: str
    visible_to_clients: bool


class UpcomingAssignableCompletion(TypedDict):
    created_at: DateTimeString
    creator: UpcomingSchedulePerson


class UpcomingAssignableParent(TypedDict):
    id: int
    title: str


class UpcomingScheduleBucket(TypedDict):
    id: int
    name: str


class UpcomingScheduleEntry(TypedDict):
    all_day: bool
    app_url: str
    bucket: UpcomingScheduleBucket
    comments_count: int
    creator: UpcomingSchedulePerson
    ends_at: DateOrDateTimeString
    highlighted: NotRequired[bool]
    id: int
    parent: UpcomingAssignableParent
    participants: list[UpcomingSchedulePerson]
    recurring: bool
    starts_at: DateOrDateTimeString
    status: RecordingStatus | str
    summary: str
    type: str
    url: str
    visible_to_clients: bool


class UpcomingSchedulePerson(TypedDict):
    avatar_url: str
    id: int
    name: str


class UpdateAccountNameRequestContent(TypedDict):
    name: str


class UpdateBoostRequestContent(TypedDict):
    content: str


class UpdateCalendarRequestContent(TypedDict):
    calendar: CalendarAttributes


class UpdateCampfireLineRequestContent(TypedDict):
    content: str


class UpdateCardColumnRequestContent(TypedDict):
    description: NotRequired[str]
    title: NotRequired[str]


class UpdateCardRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    content: NotRequired[str]
    due_on: NotRequired[DateString]
    notify: NotRequired[bool]
    title: NotRequired[str]


class UpdateCardStepRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    due_on: NotRequired[DateString]
    title: NotRequired[str]


class UpdateChatbotRequestContent(TypedDict):
    command_url: NotRequired[str]
    service_name: str


class UpdateCloudFileRequestContent(TypedDict):
    description: NotRequired[str]
    service: str
    subscriptions: NotRequired[list[int]]
    title: NotRequired[str]
    url: str


class UpdateCommentRequestContent(TypedDict):
    content: str
    content_version: NotRequired[str]


class UpdateDeviceRequestContent(TypedDict):
    name: NotRequired[str]
    platform: NotRequired[DevicePlatform | str]
    token: NotRequired[str]
    uuid: NotRequired[str]


class UpdateDoorPayload(TypedDict):
    description: NotRequired[str]
    service: NotRequired[str]
    title: NotRequired[str]
    url: NotRequired[str]


class UpdateDoorRequestContent(TypedDict):
    door: NotRequired[UpdateDoorPayload]
    visible_to_clients: NotRequired[bool]


class UpdateFolderRequestContent(TypedDict):
    name: str


class UpdateGaugeNeedleRequestContent(TypedDict):
    gauge_needle: GaugeNeedleUpdatePayload


class UpdateGoogleDocumentRequestContent(TypedDict):
    description: NotRequired[str]
    document_type: GoogleDocumentType | str
    status: NotRequired[str]
    subscriptions: NotRequired[list[int]]
    title: NotRequired[str]
    url: str


class UpdateHillChartSettingsRequestContent(TypedDict):
    tracked: NotRequired[list[int]]
    untracked: NotRequired[list[int]]


class UpdateLineupMarkerRequestContent(TypedDict):
    date: NotRequired[DateString]
    name: NotRequired[str]


class UpdateMessageRequestContent(TypedDict):
    category_id: NotRequired[int | Literal[""]]
    content: NotRequired[str]
    content_version: NotRequired[str]
    status: NotRequired[str]
    subject: NotRequired[str]


class UpdateMessageTypeRequestContent(TypedDict):
    icon: NotRequired[str]
    name: NotRequired[str]


class UpdateMyNoteRequestContent(TypedDict):
    note: MyNoteAttributes


class UpdateMyNotificationSettingsRequestContent(TypedDict):
    sort_pings_first: bool


class UpdateMyPreferencesRequestContent(TypedDict):
    person: PreferencesPayload


class UpdateMyProfileRequestContent(TypedDict):
    bio: NotRequired[str]
    email_address: NotRequired[str]
    first_week_day: NotRequired[FirstWeekDay | str]
    location: NotRequired[str]
    name: NotRequired[str]
    time_format: NotRequired[str]
    time_zone_name: NotRequired[str]
    title: NotRequired[str]


class UpdateProjectAccessRequestContent(TypedDict):
    create: NotRequired[list[CreatePersonRequest]]
    grant: NotRequired[list[int]]
    revoke: NotRequired[list[int]]


class UpdateProjectClientAccessRequestContent(TypedDict):
    create: NotRequired[list[CreateClientRequest]]
    grant: NotRequired[list[int]]
    revoke: NotRequired[list[int]]


class UpdateProjectRequestContent(TypedDict):
    admissions: NotRequired[AdmissionsPolicy | str]
    color: NotRequired[str]
    description: NotRequired[str]
    name: str
    purpose: NotRequired[ProjectPurpose | str]
    schedule_attributes: NotRequired[ScheduleAttributes]
    timesheet_enabled: NotRequired[bool]
    wallpaper_mode: NotRequired[str]


class UpdateQuestionNotificationSettingsRequestContent(TypedDict):
    responding: NotRequired[bool]
    subscribed: NotRequired[bool]


class UpdateQuestionNotificationSettingsResponseContent(TypedDict):
    responding: NotRequired[bool]
    subscribed: NotRequired[bool]


class UpdateQuestionRequestContent(TypedDict):
    schedule: NotRequired[QuestionScheduleInput]
    title: NotRequired[str]


class UpdateScheduleSettingsRequestContent(TypedDict):
    include_due_assignments: bool


class UpdateSubscriptionRequestContent(TypedDict):
    subscriptions: NotRequired[list[int]]
    unsubscriptions: NotRequired[list[int]]


class UpdateSubtaskRequestContent(TypedDict):
    assignee_ids: NotRequired[list[int]]
    due_on: NotRequired[DateString]
    title: NotRequired[str]


class UpdateTemplateRequestContent(TypedDict):
    description: NotRequired[str]
    name: NotRequired[str]


class UpdateTimesheetEntryRequestContent(TypedDict):
    date: NotRequired[DateString]
    description: NotRequired[str]
    hours: NotRequired[str]
    person_id: NotRequired[int]


class UpdateTodolistGroupRequestContent(TypedDict):
    color: str
    name: NotRequired[str]


class UpdateTodolistOrGroupRequestContent(TypedDict):
    description: NotRequired[str]
    name: str
    track_todolist: NotRequired[bool]


class UpdateToolRequestContent(TypedDict):
    title: str


class UpdateUploadRequestContent(TypedDict):
    base_name: NotRequired[str]
    description: NotRequired[str]


class UpdateVaultRequestContent(TypedDict):
    title: NotRequired[str]


class UpdateWebhookRequestContent(TypedDict):
    active: NotRequired[bool]
    payload_url: NotRequired[str]
    types: NotRequired[list[str]]


class UpdateWormholeRequestContent(TypedDict):
    destination_recording_id: int


class Upload(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    bucket: TodoBucket
    byte_size: NotRequired[int]
    color: NotRequired[Optional[str]]
    comments_count: NotRequired[int]
    comments_url: NotRequired[str]
    content_type: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    description: NotRequired[str]
    description_attachments: list[RichTextAttachment]
    download_url: NotRequired[str]
    filename: NotRequired[str]
    height: NotRequired[int | float]
    id: int
    inherits_status: bool
    parent: RecordingParent
    position: NotRequired[int]
    status: RecordingStatus | str
    subscription_url: NotRequired[SubscriptionLink]
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool
    width: NotRequired[int | float]


class UploadVersion(TypedDict):
    action: str
    boosts_count: NotRequired[int]
    boosts_url: NotRequired[str]
    created_at: DateTimeString
    creator: Person
    details: NotRequired[EventDetails]
    id: int
    recording_id: int
    upload: NotRequired[UploadVersionFile]


class UploadVersionFile(TypedDict):
    app_download_url: str
    byte_size: NotRequired[int]
    content_type: NotRequired[str]
    current: bool
    download_url: str
    filename: str


class ValidationErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class Vault(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    color: NotRequired[Optional[str]]
    created_at: DateTimeString
    creator: Person
    documents_count: NotRequired[int]
    documents_url: NotRequired[str]
    id: int
    inherits_status: bool
    parent: NotRequired[RecordingParent]
    position: NotRequired[int]
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    uploads_count: NotRequired[int]
    uploads_url: NotRequired[str]
    url: str
    vaults_count: NotRequired[int]
    vaults_url: NotRequired[str]
    visible_to_clients: bool


class Webhook(TypedDict):
    active: NotRequired[bool]
    app_url: str
    created_at: DateTimeString
    id: int
    payload_url: str
    recent_deliveries: NotRequired[list[WebhookDelivery]]
    types: NotRequired[list[str]]
    updated_at: DateTimeString
    url: str


class WebhookCopy(TypedDict):
    app_url: NotRequired[str]
    bucket: NotRequired[WebhookCopyBucket]
    id: NotRequired[int]
    url: NotRequired[str]


class WebhookCopyBucket(TypedDict):
    id: NotRequired[int]


class WebhookDelivery(TypedDict):
    created_at: NotRequired[DateTimeString]
    id: NotRequired[int]
    request: NotRequired[WebhookDeliveryRequest]
    response: NotRequired[WebhookDeliveryResponse]


class WebhookDeliveryRequest(TypedDict):
    body: NotRequired[WebhookEvent]
    headers: NotRequired[WebhookHeadersMap]


class WebhookDeliveryResponse(TypedDict):
    code: NotRequired[int]
    headers: NotRequired[WebhookHeadersMap]
    message: NotRequired[str]


class WebhookEvent(TypedDict):
    copy: NotRequired[WebhookCopy]
    created_at: NotRequired[DateTimeString]
    creator: NotRequired[Person]
    details: NotRequired[Any]
    id: NotRequired[int]
    kind: NotRequired[str]
    performed_by: NotRequired[Person]
    recording: NotRequired[Recording]


class WebhookLimitErrorResponseContent(TypedDict):
    error: str
    message: NotRequired[str]


class Wormhole(TypedDict):
    app_url: str
    bookmark_url: NotRequired[BookmarkLink]
    bucket: TodoBucket
    color: str | None
    created_at: DateTimeString
    creator: Person
    destination_url: str | None
    id: int
    inherits_status: bool
    linked: bool
    parent: RecordingParent
    status: RecordingStatus | str
    title: str
    type: str
    updated_at: DateTimeString
    url: str
    visible_to_clients: bool


# Deprecated: renamed to Subtask, the same Kanban::Step record.
CardStep = Subtask
