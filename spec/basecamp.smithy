$version: "2"

// =============================================================================
// ARCHITECTURAL NOTE: Response Format Mappers
// =============================================================================
// The BC3 API returns bare values—arrays for list endpoints and objects for
// single-entity endpoints. Smithy's AWS restJson1 protocol requires outputs to
// be modeled as wrapped structures because @httpPayload only supports string,
// blob, structure, union, and document types—not arrays or bare references.
//
// As a result:
//   - This Smithy model uses wrapped outputs (e.g., ListProjectsOutput.projects,
//     GetProjectOutput.project)
//   - Two custom OpenApiMappers transform schemas during OpenAPI generation:
//     * BareArrayResponseMapper: List*ResponseContent → bare arrays
//     * BareObjectResponseMapper: Get*ResponseContent (single property, non-array) → bare $ref
//   - Generated SDK clients correctly handle bare responses
//
// Multi-field Get responses (e.g., GetAssignedTodosOutput) are left wrapped
// because the API genuinely returns an object with multiple top-level keys.
//
// This is a known protocol limitation, not a modeling error.
//
// The same limit applies to URIs: an @http label must fill its whole path
// segment, so a URI ending in a label is written here without the .json that
// BC3 documents ("/{accountId}/todos/{todoId}"). JsonExtensionPathMapper adds
// it in the OpenAPI projection, so openapi.json and every SDK send
// /{accountId}/todos/{todoId}.json. A literal query stays after the extension
// (".../groups/{groupId}?ungroup=true" projects as
// ".../groups/{groupId}.json?ungroup=true"). Don't add .json after a label
// here: Smithy rejects it.
// =============================================================================

namespace basecamp

use smithy.api#documentation
use basecamp.traits#wireFormat
use smithy.api#http
use smithy.api#httpLabel
use smithy.api#httpQuery
use smithy.api#httpPayload
use smithy.api#required
use smithy.api#readonly
use smithy.api#idempotent
use smithy.api#error
use smithy.api#httpError
use smithy.api#retryable
use smithy.api#sensitive
use smithy.api#deprecated
use aws.protocols#restJson1

// Bridge traits for OpenAPI x-basecamp-* extensions
use basecamp.traits#basecampRetry
use basecamp.traits#basecampPagination
use basecamp.traits#basecampIdempotent
use basecamp.traits#basecampWriteSemantics
use basecamp.traits#basecampMultipart
use basecamp.traits#basecampSensitive
use basecamp.traits#basecampAuthRoutableUrl
use basecamp.traits#basecampClearable
use basecamp.traits#basecampVisibility
use basecamp.traits#basecampLink
use basecamp.traits#basecampEmptyAnswer
use basecamp.traits#basecampLinkAction
use basecamp.traits#basecampResourceRoute

/// Basecamp API
@restJson1
service Basecamp {
  version: "2026-11-29"
  rename: {
    "smithy.api#Document": "JsonDocument"
  }
  operations: [
    ListProjects,
    GetProject,
    CreateProject,
    UpdateProject,
    TrashProject,
    ArchiveProject,
    UnarchiveProject,
    ListRecentProjects,
    RecordProjectVisit,
    JoinProject,
    ListProjectsDirectory,
    GetHome,
    UpdateProjectWallpaper,
    RemoveProjectWallpaper,
    UpdateProjectLogo,
    RemoveProjectLogo,
    ListTodos,
    GetTodo,
    CreateTodo,
    CreateTodosetTodo,
    ListTodosetTodos,
    ReplaceTodo,
    CompleteTodo,
    UncompleteTodo,
    RepositionTodo,
    GetTodoset,
    GetHillChart,
    UpdateHillChartSettings,
    ListHillChartVersions,
    GetHillChartVersion,
    CreateHillChartVersion,
    ListTodolists,
    GetTodolistOrGroup,
    CreateTodolist,
    UpdateTodolistOrGroup,
    RepositionTodolist,
    ListTodolistGroups,
    CreateTodolistGroup,
    UpdateTodolistGroup,
    RepositionTodolistGroup,
    UngroupTodolistGroup,

    // Batch 1 - Comments, Messages, MessageBoards, MessageTypes
    ListComments,
    GetComment,
    CreateComment,
    UpdateComment,
    ListMessages,
    GetMessage,
    CreateMessage,
    UpdateMessage,
    PinMessage,
    UnpinMessage,
    GetMessageBoard,
    ListMessageTypes,
    GetMessageType,
    CreateMessageType,
    UpdateMessageType,
    DeleteMessageType,

    // Batch 2 - Vaults, Documents, Uploads, Attachments
    ListVaults,
    GetVault,
    CreateVault,
    UpdateVault,
    ListDocuments,
    GetDocument,
    CreateDocument,
    ReplaceDocument,
    ListUploads,
    GetUpload,
    CreateUpload,
    UpdateUpload,
    ListUploadVersions,
    CreateUploadVersion,
    GetCloudFile,
    ListCloudFiles,
    CreateCloudFile,
    UpdateCloudFile,
    GetGoogleDocument,
    ListGoogleDocuments,
    CreateGoogleDocument,
    UpdateGoogleDocument,
    CreateAttachment,
    CreateDirectUpload,
    UploadDirectUpload,

    // Batch 3 - Schedules, Timesheets
    GetSchedule,
    UpdateScheduleSettings,
    ListScheduleEntries,
    GetScheduleEntry,
    GetScheduleEntryOccurrence,
    ReplaceScheduleEntryOccurrence,
    CreateScheduleEntry,
    ReplaceScheduleEntry,
    GetTimesheetReport,
    GetProjectTimesheet,
    GetRecordingTimesheet,
    GetTimesheetEntry,
    CreateTimesheetEntry,
    UpdateTimesheetEntry,
    DestroyTimesheetEntry,

    // Batch 4 - Campfires, Chatbots, Forwards/Inboxes (Real-time)
    ListCampfires,
    GetCampfire,
    ListCampfireLines,
    GetCampfireLine,
    CreateCampfireLine,
    UpdateCampfireLine,
    DeleteCampfireLine,
    ListCampfireUploads,
    CreateCampfireUpload,
    ListChatbots,
    GetChatbot,
    CreateChatbot,
    UpdateChatbot,
    DeleteChatbot,
    GetInbox,
    ListForwards,
    GetForward,
    ListForwardReplies,
    GetForwardReply,

    // Batch 5 - CardTables, Cards, CardColumns, CardSteps (Kanban)
    GetCardTable,
    ListCards,
    GetCard,
    CreateCard,
    UpdateCard,
    MoveCard,
    AssignCard,
    GetCardColumn,
    CreateCardColumn,
    UpdateCardColumn,
    MoveCardColumn,
    SetCardColumnColor,
    EnableCardColumnOnHold,
    DisableCardColumnOnHold,
    SubscribeToCardColumn,
    UnsubscribeFromCardColumn,
    GetCardStep,
    CreateCardStep,
    UpdateCardStep,
    SetCardStepCompletion,
    RepositionCardStep,
    CreateWormhole,
    UpdateWormhole,
    DeleteWormhole,

    // Batch 6 - People, Subscriptions (People & Access)
    ListPeople,
    GetPerson,
    GetMyProfile,
    ListProjectPeople,
    ListPingablePeople,
    ListProjectAutocompletables,
    UpdateProjectAccess,
    UpdateProjectClientAccess,
    EnableProjectClients,
    DisableProjectClients,
    GetSubscription,
    Subscribe,
    Unsubscribe,
    UpdateSubscription,

    // Batch 7 - ClientApprovals, ClientCorrespondences, ClientReplies (Client Features)
    ListClientApprovals,
    GetClientApproval,
    ListClientCorrespondences,
    GetClientCorrespondence,
    ListClientReplies,
    GetClientReply,

    // Batch 8 - Webhooks, Events, Recordings (Automation & Lifecycle)
    // Note: TrashRecording/ArchiveRecording/UnarchiveRecording are generic operations
    // that work on any recording type (comments, messages, documents, cards, etc.)
    ListWebhooks,
    GetWebhook,
    CreateWebhook,
    UpdateWebhook,
    DeleteWebhook,
    ListEvents,
    ListBacklinks,
    ListRecordings,
    GetRecording,
    SpotlightRecording,
    UnspotlightRecording,
    TrashRecording,
    ArchiveRecording,
    UnarchiveRecording,
    MoveRecordingToVault,
    MoveRecording,
    CopyRecording,
    GetFiling,
    SetClientVisibility,

    // Batch 9 - Questionnaires, Questions, Answers (Checkins)
    GetQuestionnaire,
    ListQuestions,
    GetQuestion,
    CreateQuestion,
    UpdateQuestion,
    PauseQuestion,
    ResumeQuestion,
    UpdateQuestionNotificationSettings,
    ListAnswers,
    GetAnswer,
    CreateAnswer,
    UpdateAnswer,
    ListQuestionAnswerers,
    GetAnswersByPerson,
    GetQuestionReminders,

    // Batch 10 - Search, Templates, Tools, Lineup (Utilities)
    Search,
    GetSearchMetadata,
    ListTemplates,
    GetTemplate,
    CreateTemplate,
    UpdateTemplate,
    DeleteTemplate,
    CreateProjectFromTemplate,
    GetProjectConstruction,
    GetTemplateLibraryTodolists,
    GetTemplateLibraryCardTables,
    CreateTemplateLibraryTodolist,
    CreateTemplateLibraryCardTable,
    CreateTemplatification,
    GetTemplatification,
    CreateTemplateLibraryCopy,
    GetTemplateLibraryCopy,
    GetTool,
    CreateTool,
    UpdateTool,
    DeleteTool,
    EnableTool,
    DisableTool,
    RepositionTool,
    ListDoors,
    GetDoor,
    CreateDoor,
    UpdateDoor,
    DeleteDoor,
    ListLineupMarkers,
    CreateLineupMarker,
    UpdateLineupMarker,
    DeleteLineupMarker,

    // Batch 11 - Timeline, Reports (Activity & Reports)
    GetProgressReport,
    GetProjectTimeline,
    GetPersonProgress,
    ListAssignablePeople,
    GetAssignedTodos,
    GetOverdueTodos,
    GetUpcomingSchedule,
    GetMyUpcomingSchedule,

    // Batch 12 - Boosts
    ListRecordingBoosts,
    ListEventBoosts,
    GetBoost,
    CreateRecordingBoost,
    CreateEventBoost,
    UpdateBoost,
    DeleteBoost,

    // Batch 13 - Account
    GetAccount,
    UpdateAccountName,
    UpdateAccountLogo,
    RemoveAccountLogo,

    // Batch 14 - Gauges
    ListGauges,
    ListGaugeNeedles,
    GetGaugeNeedle,
    CreateGaugeNeedle,
    UpdateGaugeNeedle,
    DestroyGaugeNeedle,
    ToggleGauge,

    // Batch 15 - My Assignments
    GetMyAssignments,
    PrioritizeAssignment,
    DeprioritizeAssignment,
    ReorderUpNext,
    GetMyCompletedAssignments,
    GetMyDueAssignments,
    ListMyAssignmentsByProject,
    ListMyAssigningsByProject,
    ListMyOverdueAssignings,
    ListMyCompletedAssignings,
    ListMyCompletedAssignments,

    // Internal (first-party clients only)
    GetNavigationPings,
    GetNavigationAssignments,
    GetTimeZoneSuggestion,
    CreateDevice,
    GetDevice,
    UpdateDevice,
    DeleteDevice,
    CreateReply,

    // Batch 15b - Everything Aggregates (flat family)
    GetEverythingMessages,
    GetEverythingComments,
    GetEverythingCheckins,
    GetEverythingForwards,
    GetEverythingFiles,
    GetEverythingOverdueTodos,
    GetEverythingOverdueCards,

    // Batch 15c - Everything Aggregates (bucket-grouped todo/card family)
    GetEverythingOpenTodos,
    GetEverythingCompletedTodos,
    GetEverythingUnassignedTodos,
    GetEverythingNoDueDateTodos,
    GetEverythingOpenCards,
    GetEverythingCompletedCards,
    GetEverythingUnassignedCards,
    GetEverythingNoDueDateCards,
    GetEverythingNotNowCards,

    // Batch 16 - My Notifications
    GetMyNotifications,
    GetMyUnreads,
    GetBubbleUps,
    MarkAsRead,
    GetCalendar,
    UpdateCalendar,
    GetMyNote,
    UpdateMyNote,
    ListMyDrafts,
    ListMyBookmarks,
    GetBookmark,
    CreateBookmark,
    DeleteBookmark,
    GetBubbleUp,
    CreateBubbleUp,
    DeleteBubbleUp,
    BookmarkReadable,
    MarkReadableUnread,
    MarkReadableRead,
    GetMyNotificationSettings,
    UpdateMyNotificationSettings,
    EnableMyNotifications,
    DisableMyNotifications,
    SnoozeMyNotifications,
    StarBucket,
    UnstarBucket,

    // Batch 17 - Out of Office
    GetOutOfOffice,
    EnableOutOfOffice,
    DisableOutOfOffice,

    // Batch 18 - People (Profile & Preferences)
    UpdateMyProfile,
    UpdateMyAvatar,
    DeleteMyAvatar,
    GetMyPreferences,
    UpdateMyPreferences,

    // Batch 19 - Folders (wire type "Stack")
    ListFolders,
    GetFolder,
    CreateFolder,
    UpdateFolder,
    DeleteFolder,

    // Batch 20 - Event feed (account-wide feed, agent inbox, stream tickets)
    PollEvents,
    PollInbox,
    CreateStreamTicket,
    // Batch 21 - Subtasks (wire type "Kanban::Step")
    ListSubtasks,
    GetSubtask,
    CreateSubtask,
    UpdateSubtask,
    CompleteSubtask,
    UncompleteSubtask,
    RepositionSubtask,
    DeleteSubtask,
    // Batch 22 - Pings (wire path and bucket type "Circle")
    ListPings,
    GetPing,
    ListPingAutocompletables,
    GetMatchingPingGroups,
    CreatePing,
    CreateEmbed,
    CreateLinkPreview,
    GetEmbed
  ]
}

// ===== Error Shapes =====

@error("client")
@httpError(404)
structure NotFoundError {
  @required
  error: String
  message: String
}

@error("client")
@httpError(422)
structure ValidationError {
  @required
  error: String
  message: String
}

/// 404 with no response body — the bare `head :not_found` rendering. Used by
/// operations whose controllers emit no JSON payload on 404, so the generated
/// OpenAPI does not advertise a decodable body that the server never sends.
@error("client")
@httpError(404)
structure BareNotFoundError {}

/// 422 with no response body — the bare `head :unprocessable_entity`
/// rendering, the treatment BareNotFoundError gets at 404.
@error("client")
@httpError(422)
structure BareValidationError {}

/// 422 whose body is keyed by field ({"errors": {"color": ["is not a valid
/// color"]}}) — the Rails RecordInvalid rendering. Used by operations whose
/// controllers emit the field-keyed shape instead of the flat {error} body.
@error("client")
@httpError(422)
structure FieldValidationError {
  /// Single member so the OpenAPI unwrap resolves to FieldKeyedErrors — the
  /// {"errors": {...}} wire shape (the BookmarkStatus treatment; a direct map
  /// member would unwrap to the bare map and lose the errors key).
  @required
  field_errors: FieldKeyedErrors
}

/// The field-keyed 422 body: {"errors": {"color": ["is not a valid color"]}}.
structure FieldKeyedErrors {
  @required
  errors: FieldErrorMap
}

map FieldErrorMap {
  key: String
  value: FieldErrorMessages
}

list FieldErrorMessages {
  member: String
}

/// 400 whose body is a *bare* field map ({"payload_url": ["must be HTTPS"]}) —
/// `render json: record.errors` with no wrapper at all. Distinct from
/// BadRequestError, whose body is the flat {error} string, and from
/// FieldValidationError, which wraps the same map in an "errors" key at 422.
/// Emitted by WebhooksController#create/#update and CategoryActions#create/
/// #update (bc3 renders these at :bad_request, not :unprocessable_entity).
@error("client")
@httpError(400)
structure BareFieldBadRequestError {
  /// Single member that is itself a *map*, so the OpenAPI unwrap resolves to
  /// FieldErrorMap — the bare wire shape. Contrast FieldValidationError, whose
  /// single member is a structure and therefore keeps the "errors" wrapper.
  @required
  field_errors: FieldErrorMap
}

/// 422 whose body is a *bare* field map ({"date": ["There's already a marker on
/// that date"]}) — the same wrapperless `record.errors` rendering as
/// BareFieldBadRequestError, at the validation status. Emitted by
/// Lineup::MarkersController#create/#update.
@error("client")
@httpError(422)
structure BareFieldValidationError {
  /// Single map member — unwraps to the bare FieldErrorMap. See
  /// BareFieldBadRequestError.
  @required
  field_errors: FieldErrorMap
}

@error("client")
@retryable(throttling: true)
@httpError(429)
structure RateLimitError {
  @required
  error: String
  message: String
  retry_after: Integer
}

@error("client")
@httpError(401)
structure UnauthorizedError {
  @required
  error: String
  message: String
}

/// 401 with no response body: the bare `head :unauthorized` rendering, the
/// treatment BareForbiddenError gets at 403. Used by operations whose own guard
/// emits no JSON payload on 401 (device registration's
/// ensure_trusted_oauth_client). A 401 that authentication raises ahead of that
/// guard may still carry a body; every SDK maps 401 to its auth error by status
/// and parses whatever body arrives opportunistically.
@error("client")
@httpError(401)
structure BareUnauthorizedError {}

@error("client")
@httpError(403)
structure ForbiddenError {
  @required
  error: String
  message: String
}

/// 403 with no response body — the bare `head :forbidden` rendering, the
/// treatment BareNotFoundError already gets at 404. Used by operations whose
/// own guard emits no JSON payload on 403, so the generated OpenAPI does not
/// advertise a decodable body for what that guard answers.
///
/// Scoped to the operation's own guard on purpose. A cross-cutting 403 raised
/// ahead of it can still carry a body — ApplicationController's 2FA
/// enforcement renders a flat one, and being registered on the superclass it
/// runs first — but that 403 is reachable on every operation in this spec and
/// is modeled on none of them. Every SDK maps 403 to its forbidden error by
/// status and parses whatever body arrives opportunistically, so nothing is
/// lost by leaving it unmodeled here.
@error("client")
@httpError(403)
structure BareForbiddenError {}

@error("client")
@httpError(400)
structure BadRequestError {
  @required
  error: String
  message: String
}

/// 409 from UpdateMessage, ReplaceDocument and UpdateComment: the message,
/// document or comment was edited after the read whose `content_version` the
/// update carried, and nothing was saved (BC3 #15108, #15264). Read it again, reapply the change to what is there
/// now, and send that read's version. Resending the same body with the version
/// below overwrites the edit the conflict protected.
@error("client")
@httpError(409)
structure ContentVersionConflictError {
  @required
  error: String
  /// The version Basecamp holds now.
  @required
  content_version: String
}

/// 409 from the event feed's poll lanes (PollEvents, PollInbox): the held
/// `position` was minted for a different filter set than the request presented.
/// Positions are bound to their filter set; re-enter with `since=<id>` or
/// `since=now` to acknowledge the filter change. Both digests are the bare
/// 16-lowercase-hex `srv2` filter digest BC3 publishes in
/// doc/api/sections/event_feed.md ("Filter digests").
@error("client")
@httpError(409)
structure FeedFilterMismatchError {
  @required
  error: String
  /// The digest of the filter set the position was minted for.
  @required
  position_digest: String
  /// The digest of the filter set this request presented.
  @required
  filters_digest: String
}

/// 400 from the event feed's poll lanes (PollEvents, PollInbox). Two distinct
/// cases share the status: a malformed `position` (recover by re-entering with
/// `since=`) and a malformed filter (fix the filters; a position reset will not
/// help). `reason` tells them apart — `invalid_position` or `invalid_filter`
/// (bc3 #13362) — and is OPTIONAL: a server that has not shipped it answers the
/// flat `{error}` body, and a consumer that finds `reason` absent must treat the
/// 400 as undifferentiated and surface it rather than guess between recovering
/// and stopping.
@error("client")
@httpError(400)
structure FeedRequestError {
  @required
  error: String
  /// `invalid_position` (re-enter with `since=`) or `invalid_filter` (fix the
  /// filters). Absent from servers that predate bc3 #13362: then the 400 is
  /// undifferentiated.
  reason: String
}

/// 410 from PollEvents: the held `position` predates the feed's epoch — an
/// operational fence that can be raised. `epoch_after_id` names the epoch and
/// `resume` is an absolute URL that re-enters the feed AT THE EPOCH
/// (`since=<epoch_after_id>`) with the request's canonical filters preserved,
/// so the servable history above the fence is not skipped. Not interchangeable
/// with the inbox's InboxPositionGoneError, whose recovery re-enters at
/// `since=0`. Consumers validate the URL (same origin as the API base, no scheme
/// downgrade) before following it — SPEC.md §23 "Continuation and Resume URL
/// Validation".
@error("client")
@httpError(410)
structure FeedPositionGoneError {
  @required
  error: String
  /// The feed's epoch: the event id after which history is servable.
  @required
  epoch_after_id: Long
  /// Absolute re-entry URL for the feed, at the epoch, filters preserved.
  @required
  resume: String
}

/// 410 from PollInbox: the held `position` fell behind the inbox's 30-day
/// retention window. There is no epoch; `resume` is an absolute URL that
/// re-enters the inbox at `since=0`, the earliest retained item — exactly-once
/// continuation, since a stale position has seen none of the retained backlog.
/// A distinct shape from the feed's FeedPositionGoneError on purpose: the two
/// recoveries are not interchangeable, and a consumer must not handle one lane's
/// 410 with the other's arm. Validate the URL before following it, as for the
/// feed.
@error("client")
@httpError(410)
structure InboxPositionGoneError {
  @required
  error: String
  /// Absolute re-entry URL for the inbox, at `since=0`, filters preserved.
  @required
  resume: String
}

@error("server")
@httpError(507)
structure WebhookLimitError {
  @required
  error: String
  message: String
}

/// The account has reached its file storage limit.
///
/// Raised by ResourceLimits#ensure_account_can_upload_files ahead of any operation
/// that stores new bytes. No retry can satisfy it: the account needs more storage,
/// so this maps to `limit_exceeded` rather than a retryable server error.
@error("server")
@httpError(507)
structure StorageLimitError {
  @required
  error: String
  message: String
}

/// The account has reached its project limit. Raised by CreateProject and by
/// UnarchiveProject, both of which add to the active project count.
@error("server")
@httpError(507)
structure ProjectLimitError {
  @required
  error: String
  message: String
}

@error("server")
@retryable
@httpError(500)
structure InternalServerError {
  @required
  error: String
  message: String
}

/// Basecamp account ID (numeric string)
@pattern("^[0-9]+$")
string AccountId

/// List projects (active by default; optionally archived/trashed)
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/projects.json")
operation ListProjects {
  input: ListProjectsInput
  output: ListProjectsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListProjectsInput {
  @required
  @httpLabel
  accountId: AccountId

  @httpQuery("status")
  status: ProjectStatusFilter

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListProjectsOutput {

  projects: ProjectList
}

/// Get a single project by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/projects/{projectId}")
@basecampResourceRoute(kind: "Project")
operation GetProject {
  input: GetProjectInput
  output: GetProjectOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetProjectInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure GetProjectOutput {

  project: Project
}

/// Create a new project
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/projects.json", code: 201)
operation CreateProject {
  input: CreateProjectInput
  output: CreateProjectOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, ProjectLimitError, InternalServerError]
}

structure CreateProjectInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  name: ProjectName
  description: ProjectDescription
  /// The project's color, used for it on calendars: white, red, orange,
  /// yellow, green, blue, aqua, purple, gray, pink or brown. Omitted, Basecamp
  /// derives one from the project's name. Basecamp answers a value outside the enum
  /// with a server error, not a validation error.
  color: ProjectColor
  /// What kind of project it is: `topic` (a regular project, the default),
  /// `team`, or `company_hq` (the account's Company HQ, at most one per
  /// account; a second answers 422). BC3's enum also has `guide`, which marks
  /// a project as a sample nobody can edit afterwards, so it isn't offered.
  purpose: ProjectPurpose
  admissions: AdmissionsPolicy
  /// Turn on the project's timesheet. Basecamp ignores this when the caller
  /// can't use timesheets (the account lacks them, or the caller is a client).
  timesheet_enabled: Boolean
  /// How a wallpaper uploaded later is laid out. UpdateProjectWallpaper
  /// uploads one.
  wallpaper_mode: WallpaperMode
}

structure CreateProjectOutput {

  project: Project
}

/// Update an existing project
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}")
operation UpdateProject {
  input: UpdateProjectInput
  output: UpdateProjectOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateProjectInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  @required
  name: ProjectName
  description: ProjectDescription
  admissions: AdmissionsPolicy
  schedule_attributes: ScheduleAttributes
  /// How the project's wallpaper is laid out. Changes only the layout of a
  /// wallpaper already attached; UpdateProjectWallpaper uploads one.
  wallpaper_mode: WallpaperMode
  /// The project's color, used for it on calendars: white, red, orange,
  /// yellow, green, blue, aqua, purple, gray, pink or brown. An empty string clears
  /// it, and Basecamp derives one from the project's name again. A value
  /// outside the enum answers a server error, not a validation error. The
  /// `color` a project read returns is something else: the caller's own color
  /// for the project on their home screen, null unless they set one.
  color: ProjectColor
  /// What kind of project it is: `topic` (a regular project), `team`, or
  /// `company_hq` (the account's Company HQ). Changing a `topic` to anything
  /// else deletes the project's start and end dates. An account has at most
  /// one `company_hq`; asking for a second answers 422. BC3's enum also has
  /// `guide`, which marks a project as a sample nobody can edit afterwards,
  /// so it isn't offered.
  purpose: ProjectPurpose
  /// Turn the project's timesheet on or off. Basecamp ignores this when the
  /// caller can't use timesheets (the account lacks them, or the caller is a
  /// client).
  timesheet_enabled: Boolean
}

structure UpdateProjectOutput {

  project: Project
}

/// Trash a project (returns 204 No Content)
///
/// On a plan without archiving and trashing, this deletes the project
/// permanently instead: it can't be restored from the trash. Check
/// `limits.can_archive_and_trash_projects` with GetAccount first.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/projects/{projectId}", code: 204)
operation TrashProject {
  input: TrashProjectInput
  output: TrashProjectOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure TrashProjectInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure TrashProjectOutput {}

/// Archive a project, removing it from the active project list (returns 204 No Content).
/// Accounts on the admin pro pack may restrict archiving to admins and the project's
/// creator, which answers 403. So does a plan without archiving: see
/// `limits.can_archive_and_trash_projects` in GetAccount.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}/status/archived.json", code: 204)
operation ArchiveProject {
  input: ArchiveProjectInput
  output: ArchiveProjectOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ArchiveProjectInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure ArchiveProjectOutput {}

/// Restore a project to active status from trash as well as from the archive (returns 204 No Content).
/// This is the inverse of both ArchiveProject and TrashProject. Restoring counts against
/// the account's project limit, so it answers 507 when that limit is already reached.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}/status/active.json", code: 204)
operation UnarchiveProject {
  input: UnarchiveProjectInput
  output: UnarchiveProjectOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, ProjectLimitError, InternalServerError]
}

structure UnarchiveProjectInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure UnarchiveProjectOutput {}

/// List the projects the current user has most recently visited, most recent visit first.
/// Reads the per-user visit log — capped at the 50 most recent visits, keeping
/// only active projects the user can still access — not the home grid's
/// pinned-exclusion and padding. This endpoint is not paginated. Each entry is
/// the standard project projection plus the current user's bookmarked flag. A
/// visit is recorded when the user opens a project in Basecamp, when they
/// create one, and by RecordProjectVisit.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/recent_projects.json")
@basecampResourceRoute(kind: "RecentProjects", queryFilters: true)
operation ListRecentProjects {
  input: ListRecentProjectsInput
  output: ListRecentProjectsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListRecentProjectsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListRecentProjectsOutput {
  projects: ProjectList
}

/// Record that the current user visited a project, moving it to the front of ListRecentProjects (returns 204 No Content).
/// Idempotent: re-recording a visit refreshes the same entry. Visits to
/// archived or trashed projects are accepted but not recorded, and an
/// inaccessible project answers 404.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/projects/{projectId}/recent_visit.json", code: 204)
operation RecordProjectVisit {
  input: RecordProjectVisitInput
  output: RecordProjectVisitOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure RecordProjectVisitInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure RecordProjectVisitOutput {}

/// Join the current person to an all-access project. A 302 error means they're already on it.
///
/// Returns 201 Created with no body. The API counterpart of opening an
/// all-access project in the web app and joining it; UpdateProjectAccess, by
/// contrast, grants or revokes access for the people it names.
///
/// The project's `admissions` policy decides who may join: `team` admits the
/// account's team (not clients) and its agents, `employee` the team members and
/// agents who belong to the account's own company, and `invite` only account
/// owners. An agent's own token joins as a person does, and a personal agent
/// joins only a project its boss is already on; a token a person delegated to
/// an agent acts as that person.
///
/// A project that doesn't exist, or whose policy doesn't admit the current
/// person, answers 404. The policy is checked first, so that includes people
/// who already have access but aren't admitted by it, such as a client. When
/// the policy admits the person and they already have access, nothing changes
/// and Basecamp answers `302 Found` to the project instead of 201. No SDK
/// follows a write's redirect, so every SDK raises an API error carrying 302
/// (in a browser, TypeScript's carries no status: the browser hides it). Read
/// that 302 as already joined: the person is on the project.
///
/// ListProjects lists only projects the person already has access to. Find one
/// to join with ListProjectsDirectory, whose `can_join` marks them. An owner
/// who isn't yet on an `invite` project gets 403 from GetProject, with
/// `admission_url` and `admission_method` in the body naming this operation.
/// Reading a project, or most resources in one, that the person could join
/// joins them as this operation does, without subscribing them.
///
/// Not retried on 429 or 503: after a join whose 201 was lost, a replay
/// answers the 302, so it would report a join that worked as an error.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{projectId}/admissions.json", code: 201)
operation JoinProject {
  input: JoinProjectInput
  output: JoinProjectOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure JoinProjectInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure JoinProjectOutput {}

/// List the project directory: every project the current user can see in the
/// account, including all-access projects they have not joined, alphabetical
/// by name, 100 per page. Each entry says whether the user can join it
/// (`can_join`) and whether they have starred it, which pins it to their
/// home screen (`bookmarked`).
/// Active and playground projects by default; `show_archived_and_trashed`
/// adds archived and trashed ones, and `view: inactive` lists only archived
/// and trashed ones (the apps' Archived & Trashed tab).
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", maxPageSize: 100)
@http(method: "GET", uri: "/{accountId}/projects/directory.json")
operation ListProjectsDirectory {
  input: ListProjectsDirectoryInput
  output: ListProjectsDirectoryOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListProjectsDirectoryInput {
  @required
  @httpLabel
  accountId: AccountId

  // BC3 falls back to the web session's last filter when these are absent;
  // an OAuth request has no session, so absent means no filter there.

  /// Only projects whose name contains this fragment.
  @httpQuery("name_filter")
  name_filter: String

  /// Include archived and trashed projects alongside active ones. Ignored
  /// when `view` is `inactive`.
  @httpQuery("show_archived_and_trashed")
  show_archived_and_trashed: Boolean

  /// `inactive` lists only archived and trashed projects, whatever
  /// `show_archived_and_trashed` says. Omit it for the default listing.
  @httpQuery("view")
  view: ProjectDirectoryView

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

// Which projects the directory lists. bc3 reads one value, `inactive`; any
// other is the default listing. A documented string like SortDirection, not a
// Smithy enum: no service generator takes an enum-typed query parameter yet.
@documentation("inactive")
string ProjectDirectoryView

structure ListProjectsDirectoryOutput {
  projects: ProjectDirectoryEntryList
}

list ProjectDirectoryEntryList {
  member: ProjectDirectoryEntry
}

/// One project in the directory, as bc3's
/// `api/projects/directories/_project.jbuilder` renders it plus the three
/// per-viewer keys `show.jbuilder` adds. A narrower projection than Project:
/// no timestamps, dock or people.
structure ProjectDirectoryEntry {
  @required
  id: ProjectId

  @required
  status: ProjectStatus

  @required
  name: ProjectName

  description: ProjectDescription

  purpose: ProjectPurpose

  clients_enabled: Boolean

  @required
  app_url: String

  @required
  @basecampLink(kind: "Bookmark")
  bookmark_url: String

  @required
  @basecampLink(kind: "Star")
  star_url: String

  /// The client company's name; present only on a client project that has one.
  client_name: String

  /// True when the current user has starred the project, which pins it to
  /// their home screen. A project reached on Home only through a folder or a
  /// recent visit is false.
  @required
  bookmarked: Boolean

  /// The current user's colour for the project; always emitted, `null` when
  /// unset. Required-and-nullable, like Folder.color.
  @required
  color: String

  /// True when the current user is not on the project and could join it (an
  /// all-access project they can see but have not joined).
  @required
  can_join: Boolean
}

/// Get the current user's home screen: the projects on it (pinned first, then
/// recently visited), their folders, and the order of everything at the root.
/// This endpoint is not paginated.
///
/// `projects` is one array built from two lists, pinned projects then recent
/// ones; each entry is the shared project projection plus `bookmarked`.
/// `stacks` are the user's folders (the Folder shape ListFolders returns,
/// plus `bookmarked`). `ordered_root_bucket_ids` is the home screen's order
/// of the top-level items, projects and folders together, by bucket id.
/// ListRecentProjects reads the raw visit log behind the recent half;
/// ListFolders and GetFolder manage the folders.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/home.json")
operation GetHome {
  input: GetHomeInput
  output: GetHomeOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetHomeInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetHomeOutput {
  /// Pinned projects, then recently visited ones.
  @required
  projects: ProjectList

  /// The current user's folders.
  @required
  stacks: FolderList

  /// Bucket ids of the home screen's top-level items, projects and folders, in display order.
  @required
  ordered_root_bucket_ids: HomeRootBucketIdList
}

list HomeRootBucketIdList {
  member: Long
}

/// Upload or replace the project's wallpaper (returns 204 No Content).
/// Uses the project's existing image validations, including GIF, HEIC and HEIF. Maximum 10 MB.
/// People and personal assistants follow project-edit permissions; shared agents are refused.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampMultipart(field: "wallpaper")
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}/wallpaper.json", code: 204)
operation UpdateProjectWallpaper {
  input: UpdateProjectWallpaperInput
  output: UpdateProjectWallpaperOutput
  errors: [ValidationError, NotFoundError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure UpdateProjectWallpaperInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  @required
  @httpPayload
  data: Blob

  /// How the wallpaper is laid out. Omitted, the project's current mode is kept.
  @httpQuery("mode")
  mode: WallpaperMode
}

structure UpdateProjectWallpaperOutput {}

/// Remove the project's wallpaper (returns 204 No Content).
/// People and personal assistants follow project-edit permissions; shared agents are refused.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/projects/{projectId}/wallpaper.json", code: 204)
operation RemoveProjectWallpaper {
  input: RemoveProjectWallpaperInput
  output: RemoveProjectWallpaperOutput
  errors: [NotFoundError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure RemoveProjectWallpaperInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure RemoveProjectWallpaperOutput {}

/// Upload or replace the project's logo (returns 204 No Content).
/// Uses the existing project image formats; maximum 5 MiB. Wallpaper is unchanged.
/// People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampMultipart(field: "logo")
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}/logo.json", code: 204)
operation UpdateProjectLogo {
  input: UpdateProjectLogoInput
  output: UpdateProjectLogoOutput
  errors: [ValidationError, NotFoundError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure UpdateProjectLogoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  @required
  @httpPayload
  data: Blob
}

structure UpdateProjectLogoOutput {}

/// Remove the project's logo (returns 204 even when absent). Wallpaper is unchanged.
/// People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/projects/{projectId}/logo.json", code: 204)
operation RemoveProjectLogo {
  input: RemoveProjectLogoInput
  output: RemoveProjectLogoOutput
  errors: [NotFoundError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure RemoveProjectLogoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure RemoveProjectLogoOutput {}


// ===== Sensitive Types (PII) =====

@sensitive
string PersonName

/// A minted event-stream ticket: an opaque, replayable bearer credential for
/// its ~2-minute window. Sensitive so SDK logging redacts it.
@sensitive
string StreamTicket

/// The WebSocket URL a stream ticket mint returns. Sensitive because its query
/// string carries the ticket.
@sensitive
string StreamTicketUrl

/// The push token APNs or FCM issued for one install of an app: whoever holds
/// it can address pushes to that install. Sensitive so SDK logging redacts it,
/// and bearer where it is a member, so every SDK's rendering of its models does.
/// Classed pii, a device identifier, not credential: it is not one of the
/// SDK's own request credentials (SPEC.md §9 "Credential-Bearing Values Are
/// Never Rendered" is that closed set), so a body carrying it is redacted
/// where members are, not withheld whole.
@sensitive
string PushToken

@sensitive
string EmailAddress

@sensitive
string PersonTitle

@sensitive
string PersonBio

@sensitive
string PersonLocation

@sensitive
string AvatarUrl

@sensitive
string CompanyName

// ===== Shapes =====


long ProjectId
string ProjectName
string ProjectDescription
@wireFormat("date-time")
string ISO8601Timestamp

@wireFormat("date")
string ISO8601Date

/// A schedule entry bound: a bare date (`2026-06-01`) for an all-day entry and a
/// full timestamp otherwise, because BC3 renders `starts_at_date_or_time`. Kept
/// verbatim on both sides (SPEC.md §5, Write Surface (Schedule
/// Entries); §10, Date/Time Fields).
@wireFormat("date-or-date-time")
string ISO8601DateOrTimestamp

@documentation("active|archived|trashed")
string ProjectStatusFilter

/// Who may join a project without an invitation. Values from bc3
/// app/models/project/admissible.rb (`enum :admissions`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum AdmissionsPolicy {
    INVITE = "invite"
    EMPLOYEE = "employee"
    TEAM = "team"
}

@documentation("fill|tile")
string WallpaperMode

@documentation("white|red|orange|yellow|green|blue|aqua|purple|gray|pink|brown")
string ProjectColor

/// What a project is for. Values from bc3 app/models/project/purpose.rb
/// (`enum_with_change_tracking :purpose`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum ProjectPurpose {
    TOPIC = "topic"
    TEAM = "team"
    COMPANY_HQ = "company_hq"
    GUIDE = "guide"
}

/// A project's (or template's) status: BC3's bucket status. Values from bc3
/// app/models/bucket/status.rb (`enum_with_change_tracking :status`). The list
/// filter takes a narrower set (ProjectStatusFilter).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum ProjectStatus {
    ACTIVE = "active"
    DRAFTED = "drafted"
    ARCHIVED = "archived"
    TRASHED = "trashed"
    PLAYGROUNDED = "playgrounded"
    DELETED = "deleted"
    IMPORTING = "importing"
}

/// The project's wallpaper, included only in single-project responses when attached.
/// Project lists and home responses omit it.
structure ProjectWallpaper {
  /// An authenticated API-host URL that redirects to the wallpaper image in storage, not a public image link.
  /// Use the SDK's authenticated download helper instead of placing this URL directly in an image element.
  @required
  url: String
  @required
  mode: WallpaperMode
}

/// The project's logo, included only in single-project responses when attached.
/// Project lists and home responses omit it. Absent logos omit this member, not null.
structure ProjectLogo {
  /// An authenticated API-host URL that redirects to storage, not a public image link.
  /// Use the SDK's authenticated download helper rather than an image element.
  @required
  url: String
}

structure ScheduleAttributes {
  start_date: ISO8601Date
  end_date: ISO8601Date
}

list ProjectList {
  member: Project
}

structure Project {
  @required
  id: ProjectId
  @required
  status: ProjectStatus
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  name: ProjectName
  description: ProjectDescription
  purpose: ProjectPurpose
  start_date: ISO8601Date
  end_date: ISO8601Date
  clients_enabled: Boolean
  /// True when the project's timesheet is turned on. The project timesheet
  /// report (GET /projects/{projectId}/timesheet.json) answers 404 until it is.
  timesheet_enabled: Boolean
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  /// Bucket stars collection for this project (`/buckets/{id}/stars.json`).
  @basecampLink(kind: "Star")
  star_url: String
  @required
  url: String
  @required
  app_url: String
  dock: DockItemList
  /// True when the project is pinned on the current user's home page at all,
  /// whether starred or filed into a stack.
  bookmarked: Boolean
  /// True only when the project carries a star on the current user's home page.
  starred: Boolean
  client_company: ClientCompany
  wallpaper: ProjectWallpaper
  logo: ProjectLogo
  @deprecated(message: "Use Client Visibility feature instead", since: "2024-01")
  clientside: ClientSide

  /// The current user's own color for the project on their home screen, which
  /// nobody else sees: white, red, orange, yellow, green, blue, aqua, purple,
  /// gray, pink or brown. Null when they haven't picked one, and always null for
  /// an agent. Not the `color` that CreateProject and UpdateProject set, which is
  /// the project's own and isn't returned.
  color: String

  /// Who is on the project, as a count and a sample of avatars.
  @required
  people: ProjectPeople

  /// True when the project is all-access for the current user: its access policy
  /// lets them join without an invitation, whether or not they have. False on an
  /// invite-only project, and for someone the policy leaves out. Absent on BC4.
  all_access: Boolean
}

/// The people on a project, by group, for drawing a row of avatars. Only the
/// team is sent: the project's clients are not in it.
structure ProjectPeople {
  @required
  team: ProjectTeam
}

/// The team on a project: how many there are, and the first few to draw.
structure ProjectTeam {
  /// Everyone on the team, however many `sample` holds.
  @required
  count: Integer

  /// The first people on the team, up to 20. ListProjectPeople pages through
  /// everyone with access to the project, its clients included.
  @required
  sample: ProjectTeamPersonList
}

list ProjectTeamPersonList {
  member: ProjectTeamPerson
}

/// A person as a project's team sample renders them: id, name and avatar only.
structure ProjectTeamPerson {
  @required
  id: PersonId

  @required
  @basecampSensitive(category: "pii", redact: true)
  name: PersonName

  @required
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl
}

list DockItemList {
  member: DockItem
}

structure DockItem {
  @required
  id: Long
  @required
  title: String
  @required
  name: String
  @required
  enabled: Boolean
  position: Integer
  @required
  url: String
  @required
  app_url: String
}

structure ClientCompany {
  @required
  id: Long
  @required
  name: String
}

@deprecated(message: "Use Client Visibility feature instead", since: "2024-01")
structure ClientSide {
  url: String
  app_url: String
}

// ===== Todo Operations =====

/// List todos in a todolist
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/todolists/{todolistId}/todos.json")
operation ListTodos {
  input: ListTodosInput
  output: ListTodosOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListTodosInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todolistId: TodolistId

  @httpQuery("status")
  status: TodoStatus

  @httpQuery("completed")
  completed: Boolean

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListTodosOutput {

  todos: TodoItems
}

/// Get a single todo by id, even one in the trash: its `status` is then `trashed`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/todos/{todoId}")
@basecampResourceRoute(kind: "Todo", paths: ["buckets/{bucketId}/todos/{todoId}"])
operation GetTodo {
  input: GetTodoInput
  output: GetTodoOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetTodoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todoId: TodoId
}

structure GetTodoOutput {

  todo: Todo
}

/// Create a new todo in a todolist
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/todolists/{todolistId}/todos.json", code: 201)
operation CreateTodo {
  input: CreateTodoInput
  output: CreateTodoOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTodoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todolistId: TodolistId

  @required
  content: TodoContent

  description: TodoDescription
  assignee_ids: PersonIdList
  completion_subscriber_ids: PersonIdList
  notify: Boolean
  due_on: ISO8601Date
  starts_on: ISO8601Date

  /// How the to-do repeats. Basecamp repeats it from starts_on, or due_on
  /// when it has no start date, so it needs one of them; without one, or with
  /// a schedule that can't repeat at least twice, the to-do is saved without
  /// repeating and the response carries no repetition_schedule.
  repetition_schedule_attributes: TodoRepetitionScheduleAttributes
}

structure CreateTodoOutput {

  todo: Todo
}

/// Create a to-do directly under a project's to-do set, outside any to-do list.
/// This form exists only project-scoped (no account-scoped variant); parameters
/// and response match the to-do-list create. Find a project's to-do set id via
/// GetTodoset.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/todosets/{todosetId}/todos.json", code: 201)
operation CreateTodosetTodo {
  input: CreateTodosetTodoInput
  output: CreateTodoOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// List the to-dos directly under a project's to-do set, outside any to-do list
/// (loose to-dos). Like CreateTodosetTodo, this form exists only project-scoped:
/// BC3 routes `todosets/:id/todos` inside the bucket scope and has no
/// account-scoped variant. Parameters and response match ListTodos, since
/// `TodosController#index` serves both.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/todosets/{todosetId}/todos.json")
operation ListTodosetTodos {
  input: ListTodosetTodosInput
  output: ListTodosOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListTodosetTodosInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  todosetId: TodosetId

  @httpQuery("status")
  status: TodoStatus

  @httpQuery("completed")
  completed: Boolean

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure CreateTodosetTodoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  todosetId: TodosetId

  @required
  content: TodoContent

  description: TodoDescription
  assignee_ids: PersonIdList
  completion_subscriber_ids: PersonIdList
  notify: Boolean
  due_on: ISO8601Date
  starts_on: ISO8601Date

  /// How the to-do repeats. Basecamp repeats it from starts_on, or due_on
  /// when it has no start date, so it needs one of them; without one, or with
  /// a schedule that can't repeat at least twice, the to-do is saved without
  /// repeating and the response carries no repetition_schedule.
  repetition_schedule_attributes: TodoRepetitionScheduleAttributes
}

/// Replace a todo with a new complete representation.
/// Basecamp keeps every field a to-do update leaves out (bc3#15113): an omitted
/// field is unchanged, and "" or [] clears it. The SDK's replace clears what
/// its caller leaves unset by sending that clear (explicitClears), so it still
/// replaces the whole writable state; repetition_schedule_attributes and
/// notify stay off the wire unless set. content is required on replace.
/// The SDK's update sends only the fields its caller set, in this one PUT.
/// Dates settle server-side: a start date fills an empty due date, and
/// clearing the due date clears the start date too.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampWriteSemantics(mode: "replace", explicitClears: ["description", "assignee_ids", "completion_subscriber_ids", "due_on", "starts_on"], explicitClearDefaults: { due_on: "starts_on" })
@http(method: "PUT", uri: "/{accountId}/todos/{todoId}")
operation ReplaceTodo {
  input: ReplaceTodoInput
  output: ReplaceTodoOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ReplaceTodoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todoId: TodoId

  @required
  content: TodoContent

  description: TodoDescription
  assignee_ids: PersonIdList
  completion_subscriber_ids: PersonIdList
  notify: Boolean
  due_on: ISO8601Date
  starts_on: ISO8601Date

  /// How the to-do repeats. Basecamp repeats it from starts_on, or due_on
  /// when it has no start date, so it needs one of them; without one, or with
  /// a schedule that can't repeat at least twice, the to-do is saved without
  /// repeating and the response carries no repetition_schedule.
  ///
  /// A PUT that leaves it out keeps the current schedule (BC3 #14824), which
  /// then repeats from the dates the to-do keeps and stops if it keeps
  /// neither. Sending it decides the schedule, and a schedule whose frequency
  /// is "" stops the to-do repeating.
  repetition_schedule_attributes: TodoRepetitionScheduleAttributes
}

structure ReplaceTodoOutput {

  todo: Todo
}

/// Mark a todo as complete
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "TodoCompletion", pathSuffix: "todos/*/completion")
@http(method: "POST", uri: "/{accountId}/todos/{todoId}/completion.json", code: 204)
operation CompleteTodo {
  input: CompleteTodoInput
  output: CompleteTodoOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CompleteTodoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todoId: TodoId
}

structure CompleteTodoOutput {}

/// Mark a todo as incomplete
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "TodoCompletion", pathSuffix: "todos/*/completion")
@http(method: "DELETE", uri: "/{accountId}/todos/{todoId}/completion.json", code: 204)
operation UncompleteTodo {
  input: UncompleteTodoInput
  output: UncompleteTodoOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UncompleteTodoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todoId: TodoId
}

structure UncompleteTodoOutput {}

/// Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
///
/// `parent_id` names a to-do list, or the project's to-do set, to move the todo
/// into; the todo keeps its id. It must be in the same project: anything else
/// answers 422. To move a todo into a list in another project, use
/// MoveRecording.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/todos/{todoId}/position.json")
operation RepositionTodo {
  input: RepositionTodoInput
  output: RepositionTodoOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure RepositionTodoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todoId: TodoId

  @required
  position: Integer

  /// A to-do list, or the project's to-do set, in the same project, to move the
  /// todo into instead of its current parent. 422 when it is neither.
  parent_id: TodolistId
}

structure RepositionTodoOutput {}

// ===== Todoset Operations =====

/// Get a todoset (container for todolists in a project)
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/todosets/{todosetId}")
@basecampResourceRoute(kind: "Todoset", paths: ["buckets/{bucketId}/todosets/{todosetId}"])
operation GetTodoset {
  input: GetTodosetInput
  output: GetTodosetOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetTodosetInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId
}

structure GetTodosetOutput {

  todoset: Todoset
}

// ===== Hill Chart Operations =====

/// Get the hill chart for a todoset
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/todosets/{todosetId}/hill.json")
@basecampResourceRoute(kind: "HillChart", paths: ["buckets/{bucketId}/todosets/{todosetId}/hill"])
operation GetHillChart {
  input: GetHillChartInput
  output: GetHillChartOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetHillChartInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId
}

structure GetHillChartOutput {

  hillChart: HillChart
}

/// Track or untrack todolists on a hill chart
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/todosets/{todosetId}/hills/settings.json")
operation UpdateHillChartSettings {
  input: UpdateHillChartSettingsInput
  output: UpdateHillChartSettingsOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateHillChartSettingsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId

  tracked: TodolistIdList
  untracked: TodolistIdList
}

structure UpdateHillChartSettingsOutput {

  hillChart: HillChart
}

/// List the progress updates on a todoset's hill chart, newest first.
///
/// Each time someone updates a hill chart, Basecamp saves a progress update:
/// the note they wrote (`description`, rich text) and where each tracked
/// todolist sat on the hill at that moment (`dots`). Earlier updates are kept,
/// so this list is the hill chart's history. Discussion on an update is read
/// through its `comments_url`.
///
/// To collect updates across projects, read the progress report: events with
/// a `kind` of `hill_version_created` have a `url` that `GetHillChartVersion`
/// answers.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/todosets/{todosetId}/hills/versions.json")
@basecampResourceRoute(kind: "HillChartVersions", paths: ["buckets/{bucketId}/todosets/{todosetId}/hills/versions"], queryFilters: true)
operation ListHillChartVersions {
  input: ListHillChartVersionsInput
  output: ListHillChartVersionsOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListHillChartVersionsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListHillChartVersionsOutput {

  versions: HillChartVersionList
}

/// Get one progress update from a todoset's hill chart
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/todosets/{todosetId}/hills/versions/{versionId}")
@basecampResourceRoute(kind: "HillChartVersion", paths: ["buckets/{bucketId}/todosets/{todosetId}/hills/versions/{versionId}"])
operation GetHillChartVersion {
  input: GetHillChartVersionInput
  output: GetHillChartVersionOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetHillChartVersionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId

  @required
  @httpLabel
  versionId: HillChartVersionId
}

structure GetHillChartVersionOutput {

  version: HillChartVersion
}

/// Post a progress update on a todoset's hill chart.
///
/// Moves the todolists named in `dots` and saves a progress update, as
/// updating the hill chart in Basecamp does. Todolists left out of `dots` keep
/// their current position, so one dot can move without sending the others.
/// Every field is optional: with none, the update records the chart as it
/// stands. To track or untrack a todolist, use `UpdateHillChartSettings`.
///
/// Answers 201 with the new progress update, in the shape
/// `GetHillChartVersion` returns, including where every tracked todolist now
/// sits. Answers 422, with an `error` message and nothing saved, when `dots`
/// isn't a list of objects, a todolist appears in it more than once or isn't
/// tracked on the chart, a `position` isn't a whole number from 0 to 100, or
/// the chart tracks no todolists.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/todosets/{todosetId}/hills/versions.json", code: 201)
operation CreateHillChartVersion {
  input: CreateHillChartVersionInput
  output: CreateHillChartVersionOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateHillChartVersionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId

  /// A note about the update, as rich text (HTML).
  description: String

  /// Todolists to move, each with its ID and new position. Todolists left
  /// out keep their current position.
  dots: HillChartDotPositionList

  /// People to notify of the update and subscribe to it. If absent, nobody
  /// else is notified.
  subscriptions: PersonIdList
}

structure CreateHillChartVersionOutput {

  version: HillChartVersion
}

// ===== Hill Chart Shapes =====

structure HillChart {
  @required
  enabled: Boolean

  @required
  stale: Boolean

  updated_at: ISO8601Timestamp

  app_update_url: String

  app_versions_url: String

  dots: HillChartDotList

  /// API URL of the chart's progress updates (`ListHillChartVersions`).
  /// Present only when the chart has at least one progress update.
  versions_url: String
}

structure HillChartDot {
  @required
  id: Long

  @required
  label: String

  @required
  color: String

  @required
  position: Integer

  url: String

  app_url: String
}

list HillChartDotList {
  member: HillChartDot
}

long HillChartVersionId

list HillChartVersionList {
  member: HillChartVersion
}

/// A progress update on a hill chart: the note someone wrote when they
/// updated the chart, and where each tracked todolist sat at that moment.
structure HillChartVersion {
  @required
  id: HillChartVersionId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  boosts_count: Integer
  boosts_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  /// The note written with the update, as rich text.
  description: String
  @required
  description_attachments: RichTextAttachmentList
  /// Where each tracked todolist sat on the hill when the update was made,
  /// ordered by position.
  @required
  dots: HillChartVersionDotList
}

/// A todolist's place on the hill in one progress update.
structure HillChartVersionDot {
  /// The todolist's ID, or null when it has since been permanently deleted
  /// or moved to another project; `url` and `app_url` are then omitted.
  id: Long

  /// The todolist's full name at the time of the update.
  @required
  label: String

  @required
  color: String

  /// Position on the same 0–100 scale as the hill chart's dots.
  @required
  position: Integer

  url: String

  app_url: String
}

list HillChartVersionDotList {
  member: HillChartVersionDot
}

/// Where to move one tracked todolist in a progress update.
structure HillChartDotPosition {
  /// The todolist's ID. It must be tracked on the hill chart.
  @required
  id: TodolistId

  /// A whole number from 0 to 100, on the same scale as the hill chart's dots.
  @required
  position: Integer
}

list HillChartDotPositionList {
  member: HillChartDotPosition
}

list TodolistIdList {
  member: TodolistId
}

// ===== Todolist Operations =====

/// List todolists in a todoset
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/todosets/{todosetId}/todolists.json")
operation ListTodolists {
  input: ListTodolistsInput
  output: ListTodolistsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListTodolistsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId

  @httpQuery("status")
  status: TodolistStatus

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListTodolistsOutput {

  todolists: TodolistList
}

/// Get a single todolist or todolist group by id
/// The endpoint is polymorphic, but it answers with one shape: BC3 has no group
/// model, so both variants come back as a flat Todolist (see the Todolist shape).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/todolists/{id}")
@basecampResourceRoute(kind: "TodolistOrGroup", paths: ["buckets/{bucketId}/todolists/{id}"])
operation GetTodolistOrGroup {
  input: GetTodolistOrGroupInput
  output: GetTodolistOrGroupOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetTodolistOrGroupInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  id: Long

  /// When true, the response also carries what the list holds, so one request
  /// renders a whole list: `remaining_todos`, `plain_text_description` (when the
  /// list has a description), and, for a to-do list but not a group, its
  /// `groups` (each expanded the same way) and `recently_completed_todos`.
  /// Only this read honors it: BC3's `todolists#show` casts `expanded` to a
  /// boolean, and no other route that renders a Todolist passes it.
  @httpQuery("expanded")
  expanded: Boolean
}

structure GetTodolistOrGroupOutput {

  result: Todolist
}

/// Create a new todolist in a todoset
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/todosets/{todosetId}/todolists.json", code: 201)
operation CreateTodolist {
  input: CreateTodolistInput
  output: CreateTodolistOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTodolistInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todosetId: TodosetId

  @required
  name: TodolistName

  description: TodolistDescription

  visible_to_clients: Boolean

  /// true plots the new list on the project's hill chart. Omitted, the list is
  /// not tracked. Ignored where there is no hill chart, or one the caller can't
  /// change. The response doesn't say whether the list is tracked.
  track_todolist: Boolean
}

structure CreateTodolistOutput {

  todolist: Todolist
}

/// Replace a todolist (or todolist group) with a new complete representation.
/// The endpoint is polymorphic - it addresses a to-do list or a group, and answers
/// with the same flat Todolist shape either way.
/// Basecamp keeps every field a list update leaves out (bc3#15113): an omitted
/// field is unchanged, and "" clears it. The SDK's replace sends an unset
/// description as "" (explicitClears), so it still replaces the list's writable
/// state. name is required on replace.
/// track_todolist is an instruction about the hill chart rather than part of
/// the list: omitting it changes nothing. Basecamp needs one of the list's own
/// fields beside it, so a body carrying track_todolist alone is a 400.
/// The SDK's update sends only the fields its caller set, in this one PUT.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampWriteSemantics(mode: "replace", explicitClears: ["description"])
@http(method: "PUT", uri: "/{accountId}/todolists/{id}")
operation UpdateTodolistOrGroup {
  input: UpdateTodolistOrGroupInput
  output: UpdateTodolistOrGroupOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateTodolistOrGroupInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  id: Long

  /// Name - presence-validated server-side, so an empty one is a 422. Required on replace; an update that omits it keeps the name
  @required
  name: TodolistName

  /// Description (rich text HTML) - writable for a todolist group as well as a todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's update does when it is unset; the SDK's replace sends "" for an unset one, clearing it
  description: TodolistDescription

  /// true plots the list on the project's hill chart, false takes it off, and
  /// omitting it leaves the list as it is. Write-only: no response says whether
  /// a list is tracked. Ignored for a group, and where there is no hill chart or
  /// one the caller can't change.
  track_todolist: Boolean
}

structure UpdateTodolistOrGroupOutput {

  result: Todolist
}

/// Reposition a to-do list within its to-do set, or move it under another parent
/// in the same project. Shifts siblings.
///
/// `position` is 1-based, and `show_completed` says which lists it counts.
/// Leave `show_completed` out and it counts only the incomplete lists: a caller
/// that shows completed lists too, and counts them, has to send `true` or the
/// list lands lower than asked.
///
/// `parent_id` names the project's to-do set or one of its to-do lists to move the
/// list under, as a group in the second case. Lists nest one level deep, so a list
/// that has groups can't go under another list, and nothing can go under a group:
/// both answer 422.
///
/// `todolistId` may name a to-do list group too. With the project's to-do set as
/// `parent_id` (the `parent` of the list the group is in), the group leaves its
/// list and becomes a to-do list of its own, with its to-dos, keeping its id:
/// this is how the API turns a group into a list. `position` and
/// `show_completed` place it among the to-do set's lists as for any list. An
/// archived group answers 204 and stays in its list. A trashed group, in the trash
/// on its own or with its list, can still move, and under the active to-do set it
/// comes out of the trash, as any trashed recording moved somewhere active does:
/// check its `status` before promoting it. 403 when the caller can't move it,
/// which its `can_move` reports.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/todosets/todolists/{todolistId}/position.json", code: 204)
operation RepositionTodolist {
  input: RepositionTodolistInput
  output: RepositionTodolistOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure RepositionTodolistInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todolistId: TodolistId

  /// 1-based index among the lists `show_completed` counts, the moved list left out
  @required
  position: Integer

  /// Which lists `position` counts: true counts every list, completed ones
  /// included. Omitted or false, it counts only incomplete lists. (Omitted on a
  /// request that carries a web session's cookie, it follows that session's "show
  /// completed lists" setting.)
  show_completed: Boolean

  /// The to-do set, or a to-do list, in the same project to move the list under
  /// instead of its current parent. Omitted, the list stays where it is. 422 when
  /// it is neither. An archived list answers 204 too, and nothing moves. For a
  /// to-do list group, the project's to-do set turns the group into a to-do list
  /// of its own.
  parent_id: TodolistId
}

structure RepositionTodolistOutput {}

// ===== Todolist Group Operations =====
// Note: a group is read through GetTodolistOrGroup and its name and description
// are written through UpdateTodolistOrGroup above (polymorphic endpoints).
// UpdateTodolistGroup below is the group's own route, the only one that writes
// its color.
// TrashTodolist and TrashTodolistGroup use generic TrashRecording operation
// Every group projection is a Todolist: BC3 renders groups through
// todolists/_todolist.json.jbuilder, so there is one response shape here.

/// List groups in a todolist
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/todolists/{todolistId}/groups.json")
operation ListTodolistGroups {
  input: ListTodolistGroupsInput
  output: ListTodolistGroupsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListTodolistGroupsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todolistId: TodolistId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListTodolistGroupsOutput {

  groups: TodolistList
}

/// Create a new group in a todolist
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/todolists/{todolistId}/groups.json", code: 201)
operation CreateTodolistGroup {
  input: CreateTodolistGroupInput
  output: CreateTodolistGroupOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTodolistGroupInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  todolistId: TodolistId

  @required
  name: TodolistGroupName

  /// The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Anything else is a 422.
  color: String
}

structure CreateTodolistGroupOutput {

  group: Todolist
}

/// Set a to-do list group's color, and optionally its name, on the group's own route.
///
/// The server sets the color from every request, so one without `color` clears it.
/// That makes `color` required here: send the group's current color to keep it, or
/// "" to clear it.
///
/// Sending only `color` leaves the name and description alone. Sending `name` too
/// erases the group's description, which this route can't carry. To rename a group
/// and keep its description, use the update of the to-do lists service, which
/// takes a group's ID and never touches its color.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/buckets/{bucketId}/todolists/{todolistId}/groups/{groupId}")
operation UpdateTodolistGroup {
  input: UpdateTodolistGroupInput
  output: UpdateTodolistGroupOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateTodolistGroupInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The project that holds the group.
  @required
  @httpLabel
  bucketId: ProjectId

  /// The to-do list that holds the group.
  @required
  @httpLabel
  todolistId: TodolistId

  @required
  @httpLabel
  groupId: TodolistGroupId

  /// The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown, or "" to clear it. Anything else is a 422.
  @required
  color: String

  /// The group's new name. Omitted, the name and description stay as they are. Sent, it erases the group's description.
  name: TodolistGroupName
}

structure UpdateTodolistGroupOutput {

  group: Todolist
}

/// Reposition a to-do list group within its list, or move it to another list in
/// the same project with `parent_id`
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/todolists/groups/{groupId}/position.json")
operation RepositionTodolistGroup {
  input: RepositionTodolistGroupInput
  output: RepositionTodolistGroupOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure RepositionTodolistGroupInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  groupId: TodolistGroupId

  /// 1-based index among the list's groups
  @required
  position: Integer

  /// A to-do list in the same project to move the group into instead of the list
  /// that holds it. Omitted, the group stays in its list. 422 when it isn't one.
  /// An archived list answers 204 too, and the group isn't moved.
  parent_id: TodolistId
}

structure RepositionTodolistGroupOutput {}

/// Ungroup a to-do list group: move its to-dos into the list that holds it and
/// trash the now-empty group (returns 204 No Content).
///
/// The `ungroup=true` query parameter is part of the operation's URI rather
/// than an input, so a caller cannot leave it off: the same route without it
/// archives the group instead, and with `status=trashed` trashes it with its
/// to-dos (TrashRecording covers that). A group that still carries comments is
/// left in place, emptied, rather than trashed.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/todolists/{todolistId}/groups/{groupId}?ungroup=true", code: 204)
operation UngroupTodolistGroup {
  input: UngroupTodolistGroupInput
  output: UngroupTodolistGroupOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UngroupTodolistGroupInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The to-do list that holds the group.
  @required
  @httpLabel
  todolistId: TodolistId

  @required
  @httpLabel
  groupId: TodolistGroupId

  /// Another to-do list, or a group, in the same project to move the to-dos
  /// into instead of the list that holds the group. BC3 looks it up among the
  /// project's to-do lists, groups included, and answers 404 when it isn't one.
  @httpQuery("parent_id")
  parentId: TodolistId
}

structure UngroupTodolistGroupOutput {}

// ===== Todo Shapes =====

long TodoId
long TodolistId
long PersonId
string TodoContent
string TodoDescription

@documentation("active|archived|trashed")
string TodoStatus

list TodoItems {
  member: Todo
}

list PersonIdList {
  member: PersonId
}

structure Todo {
  @required
  id: TodoId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  /// The to-do's text cut to 100 characters. `content` is all of it.
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  /// The record's address in the API: JSON, for the SDK. To open the record in
  /// Basecamp or a browser, use `app_url`.
  @required
  url: String
  /// The record's web address, to open in Basecamp or a browser.
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  position: Integer
  @required
  parent: TodoParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  description: TodoDescription
  completed: Boolean
  /// Who completed the recording and when. Present only on a completed
  /// recording; absent, not null, otherwise.
  completion: RecordingCompletion
  /// The to-do's text, plain and in full. The notes under it are `description`,
  /// which is HTML.
  @required
  content: TodoContent
  @required
  description_attachments: RichTextAttachmentList
  starts_on: ISO8601Date
  due_on: ISO8601Date
  assignees: PersonList
  completion_subscribers: PersonList
  @basecampLink(kind: "TodoCompletion")
  completion_url: String
  boosts_count: Integer
  boosts_url: String

  /// A repeating to-do's schedule, present only while it repeats: the to-do
  /// partial emits it under `if recording.repeating?`. The same ten keys a
  /// recurring schedule entry reads back (`RecurrenceSchedule#as_json`). For a
  /// to-do, hour and minute are 0, start_date is the date it repeats from
  /// (starts_on, or due_on when it has no start date), end_date is the last
  /// date it can repeat on or null for no end, and duration is null. Write it back through
  /// repetition_schedule_attributes, not under this name.
  repetition_schedule: RecurrenceSchedule

  /// Subtask accounting (BC3 #12659). `subtasks_count` is the real total,
  /// `subtasks_completed_count` how many are done, and `subtasks_url` the
  /// paginated listing of all of them (`ListSubtasks`).
  subtasks_count: Integer
  subtasks_completed_count: Integer
  subtasks_url: String

  /// The first 100 subtasks, embedded read-only (BC5 addition). The shared
  /// `subtasks/subtask` jbuilder partial emits the same `Subtask` shape a card
  /// embeds. A to-do with more than 100 reports the total in
  /// `subtasks_count`; fetch the rest from `subtasks_url`.
  steps: SubtaskList

  /// What the current user can do from this recording's menu in Basecamp
  /// (BC3 #14599). Emitted only by the endpoints whose view asks for it
  /// (`permissions: true`), such as this resource's own read. Absent
  /// elsewhere, so absence means "not reported", not "no".
  /// These answer for the user only, not for the recording's `status`.
  can_move: Boolean
  /// See `can_move`.
  can_archive_or_trash: Boolean
  /// See `can_move`.
  can_share_publicly: Boolean
}

/// Who completed a to-do, card or subtask, and when.
structure RecordingCompletion {
  @required
  created_at: ISO8601Timestamp
  @required
  creator: Person
}

list RichTextAttachmentList {
  member: RichTextAttachment
}

/// Structured metadata for a downloadable file attachment embedded in a
/// rich text attribute. Every rich text attribute in an API response is
/// accompanied by a corresponding `*_attachments` array named after the
/// attribute (a Todo's `description_attachments` for its `description`).
/// Mentions, remote images, and opengraph embeds are excluded — only
/// downloadable file attachments appear.
structure RichTextAttachment {
  @required
  id: Long
  @required
  sgid: String
  @required
  filename: String
  @required
  content_type: String
  @required
  byte_size: Long
  @required
  @basecampAuthRoutableUrl
  download_url: String

  /// Pixel dimensions, present as keys on every attachment but null for
  /// non-image blobs, and the BC3 API may serialize them float-spelled
  /// (`1024.0`) — hence optional/nullable rather than `@required` (the enhance
  /// pass marks them `nullable: true` in the OpenAPI). All SDKs decode both
  /// forms faithfully and type the nullable value statically: Go `types.FlexInt`
  /// → `*int32`, Kotlin `Int?` via `FlexibleIntSerializer`, Swift `Int32?`,
  /// TypeScript `number | null`, Python `Optional[int | float]` (raw JSON keeps
  /// the float), Ruby nilable. See SPEC.md §10 Type Fidelity.
  width: Integer
  /// See `width` — same nullable/float-spelled behavior and cross-SDK note.
  height: Integer

  @required
  previewable: Boolean
  @required
  preview_url: String
  @required
  thumbnail_url: String

  /// The caption written under the file, null when it has none.
  caption: String
}

structure TodoParent {
  @required
  id: TodolistId
  @required
  title: String
  @required
  type: RecordingType
  @required
  url: String
  @required
  app_url: String
}

structure TodoBucket {
  @required
  id: ProjectId
  @required
  name: String
  @required
  type: String

  /// The project's page on the web. Every recording in a current answer has
  /// it. It is absent from an answer cached before Basecamp sent it (December
  /// 27, 2026), from an older server, and from a bucket that only heads a list,
  /// such as a group of to-dos.
  app_url: String
}

structure Person {
  @required
  id: PersonId
  attachable_sgid: String

  @required
  @basecampSensitive(category: "pii", redact: true)
  name: PersonName

  @basecampSensitive(category: "pii", redact: true)
  email_address: EmailAddress

  personable_type: String

  @basecampSensitive(category: "pii", redact: false)
  title: PersonTitle

  @basecampSensitive(category: "pii", redact: false)
  bio: PersonBio

  /// Alias of `bio` introduced in BC5. BC3 emits both keys with identical content;
  /// older BC4 responses may omit `tagline`. Prefer `bio` for cross-version reads.
  @basecampSensitive(category: "pii", redact: false)
  tagline: PersonBio

  @basecampSensitive(category: "pii", redact: false)
  location: PersonLocation

  created_at: ISO8601Timestamp
  updated_at: ISO8601Timestamp
  admin: Boolean
  owner: Boolean
  client: Boolean
  employee: Boolean

  /// The person's time zone, as an IANA name such as `America/Chicago`.
  time_zone: String

  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl

  company: PersonCompany
  can_manage_projects: Boolean
  can_manage_people: Boolean

  /// Whether this person's company has Pings turned on. It doesn't say whether
  /// you may ping them: `ListPingablePeople` lists the people you can.
  can_ping: Boolean
  can_access_timesheet: Boolean
  can_access_hill_charts: Boolean

  /// When the person was removed from the account. Absent for anyone who
  /// hasn't been.
  tombstoned_at: ISO8601Timestamp

  /// The person's dates away, sent only on the days they are out of office.
  /// Absence doesn't mean the person is in: some responses carry an
  /// abbreviated person, which never has it.
  out_of_office: PersonOutOfOffice

  /// The person a personal agent works for. Absent for everyone else.
  boss: PersonBoss
}

/// The person a personal agent works for. Basecamp shows their face on the
/// agent's avatar.
structure PersonBoss {
  @required
  id: PersonId
  @required
  @basecampSensitive(category: "pii", redact: true)
  name: PersonName
}

/// The days a person is away, as short display strings (`"Sep 01"`), with no
/// year. They are not ISO 8601 dates, whatever BC3's people docs say: BC3
/// renders them with `l(date, format: :short)`. Show them as they are.
/// `GetOutOfOffice` answers ISO 8601, but only for yourself or someone whose
/// dates you may edit; for anyone else it is a 403.
structure PersonOutOfOffice {
  /// First day away.
  start_date: String

  /// Last day away.
  end_date: String

  /// First day back: the day after `end_date`.
  back_on_date: String
}

structure PersonCompany {
  @required
  id: Long
  @required
  name: CompanyName
}

list PersonList {
  member: Person
}

// ===== Todoset Shapes =====

long TodosetId
string TodosetName

structure Todoset {
  @required
  id: TodosetId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  position: Integer
  @required
  bucket: TodoBucket
  @required
  creator: Person
  @required
  name: TodosetName
  todolists_count: Integer
  todolists_url: String
  completed_ratio: String
  completed: Boolean

  /// In-app (non-API) URL for this to-do set's lists. BC3 spells the key
  /// `app_todoslists_url` (`todosets/_todoset.json.jbuilder`, and so does
  /// its API doc); this member models that spelling because it is the one
  /// that arrives.
  app_todoslists_url: String

  @deprecated(message: "Never sent by Basecamp, which spells the key app_todoslists_url; read that instead", since: "2026-12")
  app_todolists_url: String

  /// The to-do set's lists, in position order, as previews: enough to render
  /// a list's row without reading it. Emitted on every read of the to-do set;
  /// not an expanded-only field.
  todolists: TodosetTodolistList

  /// API URL of the to-do set's hill chart. Present only when the to-do set
  /// has hill charts active or enabled.
  hill_chart_url: String

  /// Total count of todos across all todolists in this todoset (BC5 addition).
  todos_count: Integer

  /// Count of completed loose todos at the todoset level (BC5 addition).
  completed_loose_todos_count: Integer

  /// API URL for listing todos directly under this todoset (BC5 addition).
  todos_url: String

  /// In-app URL for viewing the todoset's todos (BC5 addition).
  app_todos_url: String

  /// What the current user can do from this recording's menu in Basecamp
  /// (BC3 #14599). Emitted only by the endpoints whose view asks for it
  /// (`permissions: true`), such as this resource's own read. Absent
  /// elsewhere, so absence means "not reported", not "no".
  /// These answer for the user only, not for the recording's `status`.
  can_move: Boolean
  /// See `can_move`.
  can_share_publicly: Boolean

  /// Loose to-dos archived directly in the to-do set (BC3 #14599).
  archived_todos_count: Integer
  /// To-do lists archived in the to-do set.
  archived_todolists_count: Integer
}

list TodosetTodolistList {
  member: TodosetTodolist
}

/// A preview of one to-do list in a to-do set, as `todosets/_todoset.json.jbuilder`
/// renders it inside `todolists`. Read the list itself (GetTodolistOrGroup) for
/// the full shape.
structure TodosetTodolist {
  @required
  id: TodolistId
  @required
  title: String

  /// The list's description as stored rich text (HTML), not run through the
  /// API's content pipeline. **Required and nullable**: the key is always
  /// present and is `null` when the list has no description. Smithy expresses
  /// neither half natively, so `spec/smithy-build.json` adds both through
  /// `jsonAdd`, as it does for `Todolist.color`.
  description: String

  @required
  completed: Boolean
  @required
  completed_ratio: String
  @required
  url: String
  @required
  app_url: String
}

// ===== Todolist Shapes =====

string TodolistName
string TodolistDescription

@documentation("active|archived|trashed")
string TodolistStatus

list TodolistList {
  member: Todolist
}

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
structure Todolist {
  @required
  id: TodolistId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String

  /// URL of the Bubble Up record for this recording (BC5 addition). Required:
  /// `todolists/_todolist.json.jbuilder` renders the shared recording partial
  /// with `bubbleupable: true` unconditionally, and every list, show, and group
  /// path renders that partial — so the key is present on every projection of
  /// this shape.
  @required
  @basecampLink(kind: "BubbleUp")
  bubble_up_url: String
  comments_count: Integer
  comments_url: String
  position: Integer
  @required
  parent: TodoParent
  @required
  bucket: TodoBucket
  @required
  creator: Person

  /// Rich text description (HTML). Required and never null: the shared rich-text
  /// partial emits the key unconditionally, and `format_api_content` funnels a
  /// blank or absent rich text through `call_pipeline`, which returns `""` rather
  /// than nil. A list with no description carries `""`, not `null`, and a group
  /// carries it too — `todolists/groups/{index,show}.json.jbuilder` render the
  /// same partial.
  @required
  description: TodolistDescription

  /// Downloadable files embedded in `description`. Required and never null:
  /// the partial emits `rich_text&.downloadable_attachments.to_a`, so the value
  /// is `[]` when there is no description and when there are no attachments.
  @required
  description_attachments: RichTextAttachmentList
  completed: Boolean
  completed_ratio: String
  @required
  name: TodolistName
  todos_url: String

  /// API URL for this list's groups. The to-do-list half of the structural
  /// discriminator: emitted only when `parent` is a Todoset, and mutually
  /// exclusive with `group_position_url`.
  groups_url: String

  /// API URL for repositioning this group within its parent list. The group half
  /// of the structural discriminator: emitted only when `parent` is a Todolist,
  /// and mutually exclusive with `groups_url`.
  group_position_url: String

  /// The list's description as plain text. Expanded reads only
  /// (`GetTodolistOrGroup` with `expanded`), and only when the list has a
  /// description.
  plain_text_description: String

  /// The list's own to-dos that are still open, in position order. Expanded
  /// reads only; on a group too.
  remaining_todos: TodoItems

  /// The list's groups, each expanded (it carries its own `remaining_todos`
  /// and `plain_text_description`). Expanded reads of a to-do list only: a
  /// group has no groups, since BC3 nests lists one level deep.
  groups: TodolistList

  /// Up to three of the most recently completed to-dos in the list and its
  /// groups, most recent first. Expanded reads of a to-do list only.
  recently_completed_todos: TodoItems

  /// In-app (non-API) URL for this record's to-dos, alongside the API-host
  /// `todos_url`.
  app_todos_url: String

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
  color: String

  /// In-app (non-API) URL for this recording's comments, alongside the API-host
  /// `comments_url`. Required and never null: `_todolist.json.jbuilder` emits
  /// `json.comments_app_url` unconditionally, from the
  /// `bucket_recording_comments_url` route helper — which returns a String or
  /// raises, and has no nil path. Native `@required` is enough here precisely
  /// because the value is never null, so it costs the examples a real URL rather
  /// than a fiction.
  @required
  comments_app_url: String
  boosts_count: Integer
  boosts_url: String

  /// What the current user can do from this recording's menu in Basecamp
  /// (BC3 #14599). Emitted only by the endpoints whose view asks for it
  /// (`permissions: true`), such as this resource's own read. Absent
  /// elsewhere, so absence means "not reported", not "no".
  /// These answer for the user only, not for the recording's `status`.
  /// A to-do list group also carries these three.
  can_move: Boolean
  /// See `can_move`.
  can_archive_or_trash: Boolean
  /// See `can_move`.
  can_share_publicly: Boolean

  /// To-dos archived in this list, groups' to-dos included (BC3 #14599).
  /// Top-level to-do lists only: a group has neither archive count.
  archived_todos_count: Integer
  /// Groups archived in this list. Top-level to-do lists only.
  archived_groups_count: Integer
}

// ===== Todolist Group Shapes =====
// A group has no shape of its own — see `Todolist`. Only the group operations'
// path/body scalars survive here.

long TodolistGroupId
string TodolistGroupName

// ===== Comment Operations (Batch 1) =====

/// List comments on a recording
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/comments.json")
operation ListComments {
  input: ListCommentsInput
  output: ListCommentsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListCommentsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListCommentsOutput {

  comments: CommentList
}

/// Get a single comment by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/comments/{commentId}")
@basecampResourceRoute(kind: "Comment", paths: ["buckets/{bucketId}/comments/{commentId}"])
operation GetComment {
  input: GetCommentInput
  output: GetCommentOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCommentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  commentId: CommentId
}

structure GetCommentOutput {

  comment: Comment
}

/// Create a new comment on a recording, optionally as a reply to another one
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/comments.json", code: 201)
operation CreateComment {
  input: CreateCommentInput
  output: CreateCommentOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateCommentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  content: CommentContent

  /// The ID of the comment this one replies to. It must be another comment on
  /// the same recording that is not trashed or deleted, or the create answers
  /// 404 and posts nothing (BC3 #14768).
  original_id: CommentId

  /// The part of the original comment being replied to, as plain text, kept
  /// with the reply and shown instead of the whole original. Basecamp stores it
  /// as sent, without checking that the original contains it. Only used with
  /// `original_id`.
  excerpt: String
}

structure CreateCommentOutput {

  comment: Comment
}

/// Update an existing comment
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/comments/{commentId}")
operation UpdateComment {
  input: UpdateCommentInput
  output: UpdateCommentOutput
  errors: [NotFoundError, ValidationError, ContentVersionConflictError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateCommentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  commentId: CommentId

  @required
  content: CommentContent

  /// The `content_version` of the read this update is based on. When the
  /// comment has been edited since, Basecamp answers 409
  /// (ContentVersionConflictError) and saves nothing. Send the version you read,
  /// never one fetched just to send: a fresh version always matches, and the
  /// update then erases the edit it should have stopped at. Omitted, the update
  /// goes through unchecked.
  content_version: String
}

structure UpdateCommentOutput {

  comment: Comment
}

// Note: Use TrashRecording to trash comments

// ===== Message Operations (Batch 1) =====

/// List messages on a message board
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/message_boards/{boardId}/messages.json")
operation ListMessages {
  input: ListMessagesInput
  output: ListMessagesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMessagesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  boardId: MessageBoardId

  @httpQuery("sort")
  sort: RecordingSortField

  @httpQuery("direction")
  direction: SortDirection

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListMessagesOutput {

  messages: MessageList
}

/// Get a single message by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/messages/{messageId}")
@basecampResourceRoute(kind: "Message", paths: ["buckets/{bucketId}/messages/{messageId}"])
operation GetMessage {
  input: GetMessageInput
  output: GetMessageOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMessageInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  messageId: MessageId
}

structure GetMessageOutput {

  message: Message
}

/// Create a new message on a message board
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/message_boards/{boardId}/messages.json", code: 201)
operation CreateMessage {
  input: CreateMessageInput
  output: CreateMessageOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateMessageInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  boardId: MessageBoardId

  @required
  subject: MessageSubject

  content: MessageContent

  @documentation("active|drafted")
  status: String

  category_id: MessageTypeId

  subscriptions: PersonIdList

  visible_to_clients: Boolean
}

structure CreateMessageOutput {

  message: Message
}

/// Update an existing message
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/messages/{messageId}")
operation UpdateMessage {
  input: UpdateMessageInput
  output: UpdateMessageOutput
  errors: [NotFoundError, ValidationError, ContentVersionConflictError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateMessageInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  messageId: MessageId

  subject: MessageSubject
  content: MessageContent

  @documentation("active|drafted")
  status: String

  @basecampClearable
  category_id: MessageTypeId

  /// The `content_version` of the read this update is based on. When the
  /// message's subject or content has been edited since, Basecamp answers 409
  /// (ContentVersionConflictError) and saves nothing. Send the version you read,
  /// never one fetched just to send: a fresh version always matches, and the
  /// update then erases the edit it should have stopped at. Omitted, the update
  /// goes through unchecked.
  content_version: String
}

structure UpdateMessageOutput {

  message: Message
}

/// Pin a message to the top of the message board
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{messageId}/pin.json", code: 204)
operation PinMessage {
  input: PinMessageInput
  output: PinMessageOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure PinMessageInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  messageId: MessageId
}

structure PinMessageOutput {}

/// Unpin a message from the message board
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/recordings/{messageId}/pin.json", code: 204)
operation UnpinMessage {
  input: UnpinMessageInput
  output: UnpinMessageOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UnpinMessageInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  messageId: MessageId
}

structure UnpinMessageOutput {}

// Note: Use TrashRecording/ArchiveRecording/UnarchiveRecording for message lifecycle

// ===== Message Board Operations (Batch 1) =====

/// Get a message board
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/message_boards/{boardId}")
@basecampResourceRoute(kind: "MessageBoard", paths: ["buckets/{bucketId}/message_boards/{boardId}"])
operation GetMessageBoard {
  input: GetMessageBoardInput
  output: GetMessageBoardOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMessageBoardInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  boardId: MessageBoardId
}

structure GetMessageBoardOutput {

  message_board: MessageBoard
}

// ===== Message Type Operations (Batch 1) =====

/// List message types in a project
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/categories.json")
operation ListMessageTypes {
  input: ListMessageTypesInput
  output: ListMessageTypesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMessageTypesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId
}

structure ListMessageTypesOutput {

  message_types: MessageTypeList
}

/// Get a single message type by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/categories/{typeId}")
@basecampResourceRoute(kind: "MessageType")
operation GetMessageType {
  input: GetMessageTypeInput
  output: GetMessageTypeOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMessageTypeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  typeId: MessageTypeId
}

structure GetMessageTypeOutput {

  message_type: MessageType
}

/// Create a new message type in a project
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/categories.json", code: 201)
operation CreateMessageType {
  input: CreateMessageTypeInput
  output: CreateMessageTypeOutput
  errors: [BareFieldBadRequestError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateMessageTypeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  name: MessageTypeName

  @required
  icon: MessageTypeIcon
}

structure CreateMessageTypeOutput {

  message_type: MessageType
}

/// Update an existing message type
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/buckets/{bucketId}/categories/{typeId}")
operation UpdateMessageType {
  input: UpdateMessageTypeInput
  output: UpdateMessageTypeOutput
  errors: [NotFoundError, BareFieldBadRequestError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateMessageTypeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  typeId: MessageTypeId

  name: MessageTypeName
  icon: MessageTypeIcon
}

structure UpdateMessageTypeOutput {

  message_type: MessageType
}

/// Delete a message type
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/buckets/{bucketId}/categories/{typeId}", code: 204)
operation DeleteMessageType {
  input: DeleteMessageTypeInput
  output: DeleteMessageTypeOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteMessageTypeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  typeId: MessageTypeId
}

structure DeleteMessageTypeOutput {}

// ===== Vault Operations (Batch 2) =====

/// List vaults (subfolders) in a vault
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/vaults/{vaultId}/vaults.json")
operation ListVaults {
  input: ListVaultsInput
  output: ListVaultsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListVaultsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListVaultsOutput {

  vaults: VaultList
}

/// Get a single vault by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/vaults/{vaultId}")
@basecampResourceRoute(kind: "Vault", paths: ["buckets/{bucketId}/vaults/{vaultId}"])
operation GetVault {
  input: GetVaultInput
  output: GetVaultOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetVaultInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId
}

structure GetVaultOutput {

  vault: Vault
}

/// Create a new vault (subfolder) in a vault
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/vaults/{vaultId}/vaults.json", code: 201)
operation CreateVault {
  input: CreateVaultInput
  output: CreateVaultOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateVaultInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  @required
  title: VaultTitle
}

structure CreateVaultOutput {

  vault: Vault
}

/// Update an existing vault
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/vaults/{vaultId}")
operation UpdateVault {
  input: UpdateVaultInput
  output: UpdateVaultOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateVaultInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  title: VaultTitle
}

structure UpdateVaultOutput {

  vault: Vault
}

// ===== Document Operations (Batch 2) =====

/// List documents in a vault
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/vaults/{vaultId}/documents.json")
operation ListDocuments {
  input: ListDocumentsInput
  output: ListDocumentsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListDocumentsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListDocumentsOutput {

  documents: DocumentList
}

/// Get a single document by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/documents/{documentId}")
@basecampResourceRoute(kind: "Document", paths: ["buckets/{bucketId}/documents/{documentId}"])
operation GetDocument {
  input: GetDocumentInput
  output: GetDocumentOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetDocumentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  documentId: DocumentId
}

structure GetDocumentOutput {

  document: Document
}

/// Create a new document in a vault
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/vaults/{vaultId}/documents.json", code: 201)
operation CreateDocument {
  input: CreateDocumentInput
  output: CreateDocumentOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateDocumentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  @required
  title: DocumentTitle

  content: DocumentContent

  @documentation("active|drafted")
  status: String

  subscriptions: PersonIdList

  visible_to_clients: Boolean
}

structure CreateDocumentOutput {

  document: Document
}

/// Replace a document with a new complete representation.
/// Basecamp keeps every field a document update leaves out (bc3#15113): an
/// omitted field is unchanged, and "" clears it (a blank title reads back as
/// "Untitled", since Document#title falls back when blank). The SDK's replace
/// sends an unset title or content as "" (explicitClears), so it still replaces
/// the document's writable state. Neither field is required; a request that
/// sets neither is sent as it is.
/// The SDK's update sends only the fields its caller set, in this one PUT.
/// Publishing a draft (status: "active") is not modeled.
/// A drafted document keeps its current subscribers when the request addresses
/// neither subscriptions nor notify.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampWriteSemantics(mode: "replace", explicitClears: ["title", "content"])
@http(method: "PUT", uri: "/{accountId}/documents/{documentId}")
operation ReplaceDocument {
  input: ReplaceDocumentInput
  output: ReplaceDocumentOutput
  errors: [NotFoundError, ValidationError, ContentVersionConflictError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ReplaceDocumentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  documentId: DocumentId

  title: DocumentTitle
  content: DocumentContent

  /// The `content_version` of the read this update is based on. When the
  /// document's title or content has been edited since, Basecamp answers 409
  /// (ContentVersionConflictError) and saves nothing. Send the version you read,
  /// never one fetched just to send: a fresh version always matches, and the
  /// update then erases the edit it should have stopped at. Omitted, the update
  /// goes through unchecked.
  content_version: String
}

structure ReplaceDocumentOutput {

  document: Document
}

// Note: Use TrashRecording to trash documents

// ===== Upload Operations (Batch 2) =====

/// List uploads in a vault
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/vaults/{vaultId}/uploads.json")
operation ListUploads {
  input: ListUploadsInput
  output: ListUploadsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListUploadsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListUploadsOutput {

  uploads: UploadList
}

/// Get a single upload by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/uploads/{uploadId}")
@basecampResourceRoute(kind: "Upload", paths: ["buckets/{bucketId}/uploads/{uploadId}"])
operation GetUpload {
  input: GetUploadInput
  output: GetUploadOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetUploadInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  uploadId: UploadId
}

structure GetUploadOutput {

  upload: Upload
}

/// Create a new upload in a vault
///
/// Publishes a staged attachment, named by `attachable_sgid`, as an upload. The
/// SDK doesn't resend it after a lost answer or a 5xx, so after either the
/// upload may or may not have been saved, and what to do next is the caller's
/// decision.
///
/// Sending it again with the same `attachable_sgid` is safe: since BC3 #14934
/// (6699d5c), publishing the same staged attachment again never creates a
/// second upload, even while the first request is still running. That covers
/// one staged attachment, not one file staged twice. A server from before it
/// can save both when the two requests overlap.
///
/// A retry's `201` means the first request saved nothing and this one did.
///
/// A retry's `404` leaves it unknown: the first request probably saved its
/// upload, which uses up the attachment, but a bad `attachable_sgid` answers
/// the same.
///
/// A retry's `507` leaves it unknown too: the storage limit is checked first,
/// so this says nothing about the first request, whose upload may be what
/// reached the limit.
///
/// A retry that lands just as the first request finishes can also get a 5xx;
/// send it again. After a `404` or `507`, look for the upload with
/// `ListUploads`, but its absence is no proof that nothing was saved: the list
/// can lag a new upload by a few seconds, and the first request may still be
/// finishing. Don't stage the file again to retry: that makes a new
/// `attachable_sgid`, and publishing it can create a second upload.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/vaults/{vaultId}/uploads.json", code: 201)
operation CreateUpload {
  input: CreateUploadInput
  output: CreateUploadOutput
  errors: [NotFoundError, ValidationError, StorageLimitError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateUploadInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  @required
  attachable_sgid: AttachableSgid

  description: UploadDescription
  base_name: UploadBaseName

  /// People to notify about the new upload and subscribe to it.
  subscriptions: PersonIdList

  visible_to_clients: Boolean

  /// Who to notify: "default" (the project's subscribers, without clients),
  /// "everyone" (everyone on the project who can see it), or "custom" (the people
  /// in subscriptions). "default" and "everyone" leave out the caller.
  ///
  /// Omit both this and subscriptions to notify nobody. A subscriptions array sent
  /// without notify is read as "custom".
  notify: String
}

structure CreateUploadOutput {

  upload: Upload
}

/// Replace an upload's file with a new version
///
/// The recording keeps its id, its URL and its comments; the previous file becomes a
/// past version. Use this instead of CreateUpload when publishing a new release of the
/// same file, so its published link keeps working.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/uploads/{uploadId}/versions.json", code: 201)
operation CreateUploadVersion {
  input: CreateUploadVersionInput
  output: CreateUploadVersionOutput
  errors: [NotFoundError, ValidationError, StorageLimitError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateUploadVersionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  uploadId: UploadId

  @required
  attachable_sgid: AttachableSgid

  /// Omit to keep the uploaded file's own name. Sending "" also keeps it.
  base_name: UploadBaseName

  /// Presence-aware: omit to carry the previous version's description forward,
  /// send "" to clear it, send a value to set it.
  description: UploadDescription

  /// Who to notify: "default", "everyone", or "custom" (the people in subscriptions).
  ///
  /// Omit both this and subscriptions to notify nobody. A subscriptions array sent
  /// without notify is read as "custom".
  notify: String

  /// People to notify about the replacement and subscribe to the upload.
  subscriptions: PersonIdList
}

structure CreateUploadVersionOutput {

  upload: Upload
}

/// Update an existing upload
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/uploads/{uploadId}")
operation UpdateUpload {
  input: UpdateUploadInput
  output: UpdateUploadOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateUploadInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  uploadId: UploadId

  description: UploadDescription
  base_name: UploadBaseName
}

structure UpdateUploadOutput {

  upload: Upload
}

// Note: Use TrashRecording to trash uploads

/// List versions of an upload
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/uploads/{uploadId}/versions.json")
operation ListUploadVersions {
  input: ListUploadVersionsInput
  output: ListUploadVersionsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListUploadVersionsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  uploadId: UploadId
}

structure ListUploadVersionsOutput {

  versions: UploadVersionList
}

// ===== Cloud File Operations =====

/// List cloud files in a vault
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/vaults/{vaultId}/cloud_files.json")
operation ListCloudFiles {
  input: ListCloudFilesInput
  output: ListCloudFilesOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListCloudFilesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListCloudFilesOutput {

  cloud_files: CloudFileList
}

/// Get a single cloud file by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/cloud_files/{cloudFileId}")
@basecampResourceRoute(kind: "CloudFile", paths: ["buckets/{bucketId}/cloud_files/{cloudFileId}"])
operation GetCloudFile {
  input: GetCloudFileInput
  output: GetCloudFileOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCloudFileInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cloudFileId: CloudFileId
}

structure GetCloudFileOutput {

  cloud_file: CloudFile
}

/// Create a new cloud file in a vault.
/// `url` is validated against the selected service's patterns, so it must be a
/// real link for that service; use service "other" for anything that matches no
/// recognized service. Omitting `title` is allowed and reads back as
/// "Untitled".
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/vaults/{vaultId}/cloud_files.json", code: 201)
operation CreateCloudFile {
  input: CreateCloudFileInput
  output: CreateCloudFileOutput
  errors: [FieldValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateCloudFileInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  vaultId: VaultId

  @required
  url: String

  @required
  service: CloudFileServiceCode

  title: CloudFileTitle

  description: CloudFileDescription

  subscriptions: PersonIdList

  /// Whether the cloud file is visible to the project's clients. Applies only
  /// when creating directly in the tool's vault — an item created inside a
  /// folder inherits the folder's visibility and ignores this. A client caller
  /// always creates client-visible records regardless of what is sent.
  visible_to_clients: Boolean
}

structure CreateCloudFileOutput {

  cloud_file: CloudFile
}

/// Update a cloud file.
/// Basecamp keeps every field the request leaves out (bc3#15113): an omitted
/// `title` or `description` is unchanged, and "" clears it (a cloud file with
/// a blank title reads back as "Untitled"). A body naming none of the file's
/// own fields is refused with a 400, since an update also publishes,
/// untrashes and unarchives the file.
/// `url` and `service` are required by this operation.
/// Updating a drafted cloud file also publishes it.
/// A drafted cloud file keeps its current subscribers when the request
/// addresses neither `subscriptions` nor `notify`. The creator is always on
/// the list.
/// The legacy bucket-scoped path PUT /buckets/{bucketId}/cloud_files/{id}.json
/// is also accepted by BC3; this flat spelling is the documented one.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/cloud_files/{cloudFileId}")
operation UpdateCloudFile {
  input: UpdateCloudFileInput
  output: UpdateCloudFileOutput
  errors: [NotFoundError, FieldValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateCloudFileInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cloudFileId: CloudFileId

  @required
  url: String

  @required
  service: CloudFileServiceCode

  title: CloudFileTitle
  description: CloudFileDescription
  subscriptions: PersonIdList
}

structure UpdateCloudFileOutput {

  cloud_file: CloudFile
}

// Note: Use TrashRecording to trash cloud files

// ===== Google Document Operations =====

/// List Google documents in a vault
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/vaults/{vaultId}/google_documents.json")
operation ListGoogleDocuments {
  input: ListGoogleDocumentsInput
  output: ListGoogleDocumentsOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListGoogleDocumentsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  vaultId: VaultId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListGoogleDocumentsOutput {

  google_documents: GoogleDocumentList
}

/// Get a single Google document by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/google_documents/{googleDocumentId}")
@basecampResourceRoute(kind: "GoogleDocument", paths: ["buckets/{bucketId}/google_documents/{googleDocumentId}"])
operation GetGoogleDocument {
  input: GetGoogleDocumentInput
  output: GetGoogleDocumentOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetGoogleDocumentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  googleDocumentId: GoogleDocumentId
}

structure GetGoogleDocumentOutput {

  google_document: GoogleDocument
}

/// Create a new Google document in a vault.
/// An unrecognized `document_type` is rejected before validation with the
/// field-keyed 422 {"errors": {"document_type": ["is not a valid document
/// type"]}} — the enum would otherwise raise rather than add an error.
/// Omitting `title` is allowed and reads back as "Untitled".
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/vaults/{vaultId}/google_documents.json", code: 201)
operation CreateGoogleDocument {
  input: CreateGoogleDocumentInput
  output: CreateGoogleDocumentOutput
  errors: [FieldValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateGoogleDocumentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  vaultId: VaultId

  @required
  url: String

  @required
  document_type: GoogleDocumentType

  title: GoogleDocumentTitle

  description: GoogleDocumentDescription

  @documentation("active|drafted — defaults to drafted")
  status: String

  subscriptions: PersonIdList

  /// Whether the document is visible to the project's clients. Applies only
  /// when creating directly in the tool's vault — an item created inside a
  /// folder inherits the folder's visibility and ignores this. A client caller
  /// always creates client-visible records regardless of what is sent.
  visible_to_clients: Boolean
}

structure CreateGoogleDocumentOutput {

  google_document: GoogleDocument
}

/// Update a Google document.
/// Basecamp keeps every field the request leaves out (bc3#15113): an omitted
/// `title` or `description` is unchanged, and "" clears it (a blank title
/// reads back as "Untitled"). `url` and `document_type` are required by this
/// operation; an unrecognized `document_type` is a 422.
/// A drafted document keeps its current subscribers when the request
/// addresses neither `subscriptions` nor `notify`. The creator is always on
/// the list.
/// The legacy bucket-scoped path
/// PUT /buckets/{bucketId}/google_documents/{id}.json is also accepted by BC3;
/// this flat spelling is the documented one.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/google_documents/{googleDocumentId}")
operation UpdateGoogleDocument {
  input: UpdateGoogleDocumentInput
  output: UpdateGoogleDocumentOutput
  errors: [NotFoundError, FieldValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateGoogleDocumentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  googleDocumentId: GoogleDocumentId

  @required
  url: String

  @required
  document_type: GoogleDocumentType

  title: GoogleDocumentTitle
  description: GoogleDocumentDescription

  @documentation("active|drafted")
  status: String

  subscriptions: PersonIdList
}

structure UpdateGoogleDocumentOutput {

  google_document: GoogleDocument
}

// Note: Use TrashRecording to trash Google documents

// ===== Attachment Operations (Batch 2) =====

/// Create an attachment (upload a file for embedding).
/// Returns the attachment: embed it by `attachable_sgid`, and show it from
/// `preview_url` when it is `previewable`.
@basecampRetry(maxAttempts: 3, baseDelayMs: 2000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/attachments.json", code: 201)
operation CreateAttachment {
  input: CreateAttachmentInput
  output: CreateAttachmentOutput
  errors: [ValidationError, StorageLimitError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateAttachmentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpQuery("name")
  name: AttachmentFilename

  @required
  @httpPayload
  data: Blob
}

/// The uploaded attachment. Only `attachable_sgid` is sure to be sent: Basecamp
/// sent nothing else from the API host before BC3 #15097, so the rest are
/// optional.
structure CreateAttachmentOutput {
  /// Signed global ID for embedding the file in rich text.
  attachable_sgid: AttachableSgid

  /// The attachment's id.
  id: Long

  /// Signed global ID for embedding the file in rich text. Same value as
  /// `attachable_sgid`.
  sgid: String

  /// URL to poll for whether the preview is still being made.
  status_url: String

  /// The caption written under the file. Null on a new upload, which has none.
  caption: String

  /// Size of the file in bytes.
  byte_size: Long

  content_type: String

  /// Pixel width. Null when Basecamp doesn't know it, and may be float-spelled
  /// (`1024.0`); see `RichTextAttachment.width`.
  width: Integer

  /// Pixel height. Null when Basecamp doesn't know it; see `width`.
  height: Integer

  /// Basecamp's storage key for the file, the one its preview and download URLs
  /// are built from.
  key: String

  filename: String

  /// URL of the uploaded file.
  @basecampAuthRoutableUrl
  download_url: String

  /// Whether Basecamp shows the file as a preview image.
  previewable: Boolean

  /// True while Basecamp is still making the preview, so the preview and
  /// thumbnail URLs may not show the file yet. Absent otherwise.
  processing_preview: Boolean

  /// URL of a full-size preview image of the file.
  preview_url: String

  /// URL of a thumbnail image of the file, sized for a card.
  thumbnail_url: String
}

/// Create a direct upload: an attachment awaiting its file, with where to send it.
/// Send the file with UploadDirectUpload within 24 hours. Content that embeds the
/// attachment before its file is uploaded is refused (422). An empty filename, or
/// a byte_size that isn't a non-negative integer, is refused (400). The answer
/// carries more fields than these, as the browser's does; only these are the
/// contract.
@basecampRetry(maxAttempts: 3, baseDelayMs: 2000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/attachments/direct_uploads.json", code: 200)
operation CreateDirectUpload {
  input: CreateDirectUploadInput
  output: CreateDirectUploadOutput
  errors: [BadRequestError, ValidationError, StorageLimitError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateDirectUploadInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  blob: DirectUploadBlob
}

/// The file a direct upload will receive.
structure DirectUploadBlob {
  @required
  filename: AttachmentFilename

  @required
  byte_size: Long

  @required
  content_type: String
}

structure CreateDirectUploadOutput {
  @required
  id: Long

  /// The sgid to upload the file to, and to embed the attachment by. It can
  /// upload the file for 24 hours, and never expires as an embed handle.
  @required
  attachable_sgid: AttachableSgid

  filename: AttachmentFilename

  content_type: String

  byte_size: Long

  previewable: Boolean

  preview_status_url: String

  @required
  direct_upload: DirectUploadTarget
}

/// Where to send a direct upload's file: the URL on the host the direct upload
/// was created on, and the headers to send with it.
structure DirectUploadTarget {
  @required
  url: String

  @required
  headers: DirectUploadHeaders
}

map DirectUploadHeaders {
  key: String
  value: String
}

/// Upload a direct upload's file. A direct upload takes its file once. Once it is
/// stored, a request whose Content-MD5 header (RFC 1864: the base64 of the file's
/// MD5) names that file answers 204 and stores nothing, so a request whose
/// response was lost can be resent with the same header; any other request is
/// refused (403). Send the header in the request options' headers. More than 24
/// hours after the create, or for any sgid but the one the create answered, the
/// request is 404.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 2000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/attachments/direct_uploads/{attachableSgid}", code: 204)
operation UploadDirectUpload {
  input: UploadDirectUploadInput
  output: UploadDirectUploadOutput
  errors: [NotFoundError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure UploadDirectUploadInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The attachable_sgid CreateDirectUpload returned.
  @required
  @httpLabel
  attachableSgid: AttachableSgid

  /// The file's raw bytes. Set the Content-Type header to the content type the
  /// direct upload was created with.
  @required
  @httpPayload
  data: Blob
}

structure UploadDirectUploadOutput {}

// ===== Schedule Operations (Batch 3) =====

/// Get a schedule
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/schedules/{scheduleId}")
@basecampResourceRoute(kind: "Schedule", paths: ["buckets/{bucketId}/schedules/{scheduleId}"])
operation GetSchedule {
  input: GetScheduleInput
  output: GetScheduleOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetScheduleInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  scheduleId: ScheduleId
}

structure GetScheduleOutput {

  schedule: Schedule
}

/// Update schedule settings
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/schedules/{scheduleId}")
operation UpdateScheduleSettings {
  input: UpdateScheduleSettingsInput
  output: UpdateScheduleSettingsOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateScheduleSettingsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  scheduleId: ScheduleId

  @required
  include_due_assignments: Boolean
}

structure UpdateScheduleSettingsOutput {

  schedule: Schedule
}

/// List entries on a schedule
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/schedules/{scheduleId}/entries.json")
operation ListScheduleEntries {
  input: ListScheduleEntriesInput
  output: ListScheduleEntriesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListScheduleEntriesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  scheduleId: ScheduleId

  @httpQuery("status")
  status: ScheduleEntryStatus

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListScheduleEntriesOutput {

  entries: ScheduleEntryList
}

/// Get a single schedule entry by id.
/// Note: Recurring entries will redirect (302) to their recordable URL.
/// Use GetScheduleEntryOccurrence for recurring entries instead.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/schedule_entries/{entryId}")
@basecampResourceRoute(kind: "ScheduleEntry", paths: ["buckets/{bucketId}/schedule_entries/{entryId}"])
operation GetScheduleEntry {
  input: GetScheduleEntryInput
  output: GetScheduleEntryOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetScheduleEntryInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  entryId: ScheduleEntryId
}

structure GetScheduleEntryOutput {

  entry: ScheduleEntry
}

/// Get a specific occurrence of a recurring schedule entry
///
/// Change it with ReplaceScheduleEntryOccurrence.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/schedule_entries/{entryId}/occurrences/{date}")
@basecampResourceRoute(kind: "ScheduleEntryOccurrence", paths: ["buckets/{bucketId}/schedule_entries/{entryId}/occurrences/{date}"])
operation GetScheduleEntryOccurrence {
  input: GetScheduleEntryOccurrenceInput
  output: GetScheduleEntryOccurrenceOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetScheduleEntryOccurrenceInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  entryId: ScheduleEntryId

  @required
  @httpLabel
  date: ISO8601Date
}

structure GetScheduleEntryOccurrenceOutput {

  entry: ScheduleEntry
}

/// Create a new schedule entry
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/schedules/{scheduleId}/entries.json", code: 201)
operation CreateScheduleEntry {
  input: CreateScheduleEntryInput
  output: CreateScheduleEntryOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateScheduleEntryInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  scheduleId: ScheduleId

  @required
  summary: ScheduleEntrySummary

  /// The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
  /// full timestamp ("2026-06-01T09:00:00Z") otherwise — the same two forms the
  /// response renders, and the same two ReplaceScheduleEntry accepts.
  ///
  /// Create and replace share one permit list:
  /// `Schedules::Entries::BaseController#base_schedule_entry_params` is what
  /// both `new_schedule_entry_params` and `update_schedule_entry_params` call,
  /// and Schedule::Entry does no format-specific parsing of either bound, so
  /// whatever one operation takes the other takes too.
  ///
  /// Treat the value as opaque and send it verbatim. Parsing it into a
  /// date-time type and re-rendering rewrites an all-day entry's bounds into
  /// midnight timestamps, which is why every SDK models it as a string.
  @required
  starts_at: ISO8601DateOrTimestamp

  /// The entry's end. See starts_at for the date-vs-timestamp rule.
  @required
  ends_at: ISO8601DateOrTimestamp

  description: ScheduleEntryDescription
  participant_ids: PersonIdList
  all_day: Boolean
  notify: Boolean

  /// The entry's join link — a video-call URL or similar, up to 2500
  /// characters, validated as a URL when present. A scheme-less value is
  /// normalized to `https://`.
  ///
  /// Spell it `url` on the way in and read it back as `join_url`: the response
  /// key `url` is the entry's own Basecamp API URL, written by a partial that
  /// renders before this field, so BC3 emits the join link under a
  /// non-colliding name. Sending `join_url` instead is silently dropped by
  /// strong parameters — the create succeeds with no join link.
  ///
  /// Accepted on create since long before it was documented:
  /// `Schedules::Entries::BaseController#base_schedule_entry_params` permits it
  /// and `new_schedule_entry_params` passes it through unchanged for API
  /// requests. Modeling it only on ReplaceScheduleEntry forced callers into a
  /// three-request read-modify-write for a field the create already took — and
  /// create is the notifying write, so participants learned about a video call
  /// before its link existed.
  url: ScheduleEntryJoinUrl

  /// Whether the entry is highlighted on the schedule. Defaults to false.
  ///
  /// Do not send an explicit null: `schedule_entries.highlighted` is NOT NULL,
  /// so BC3 raises rather than falling back to the default. Omit it instead —
  /// every SDK's request compactor already drops unset members.
  highlighted: Boolean

  /// Publication state at creation — `active|drafted`, defaulting to `active`
  /// for an API create.
  ///
  /// A top-level parameter, not part of the entry's attributes: `status` is a
  /// Recording column, so `wrap_parameters` leaves it outside the
  /// `schedule_entry` envelope and `Recording::StatusParam#status_param` reads
  /// it directly. On create it accepts `drafted`, `active`, `archived` or
  /// `trashed` and raises `ActionController::BadRequest` — a 400, not a 422 —
  /// for anything else; the two documented values are the two worth sending.
  ///
  /// Unlike messages and documents, schedule-entry drafts are not listed by
  /// GetMyDrafts.
  status: String

  subscriptions: PersonIdList

  visible_to_clients: Boolean

  /// Makes the entry recurring. Omit it for a one-off entry.
  ///
  /// An invalid schedule is silently discarded: BC3 creates the entry without
  /// recurring and still answers 201, with no recurrence_schedule in the
  /// response. The same happens to a valid pattern that yields fewer than two
  /// occurrences before recurs_until
  /// (`Schedule::Entry::Recurrable#ensure_valid_recurrence_schedule`). Check
  /// the response's recurrence_schedule to confirm the entry recurs.
  ///
  /// ReplaceScheduleEntry 302-redirects an entry that already recurs, so the
  /// SDK does not model recurrence on that write. Change how a series recurs
  /// with ReplaceScheduleEntryOccurrence.
  recurrence_schedule: ScheduleEntryRecurrence

  /// The date the recurrence ends, as `YYYY-MM-DD`. Omit it to
  /// recur indefinitely. A top-level parameter beside recurrence_schedule, not
  /// a member of it; it reads back as `recurrence_schedule.end_date`.
  recurs_until: ISO8601Date

  /// The time zone a recurring timed entry recurs in, so its occurrences keep
  /// their wall-clock time across daylight-saving changes. A Rails name
  /// ("Central Time (US & Canada)") or an IANA identifier ("America/Chicago"),
  /// which BC3 maps to the matching Rails zone. Defaults to the creator's
  /// time zone.
  ///
  /// It anchors the recurrence, not the bounds: starts_at and ends_at are
  /// instants on an API request whatever this says, and the zone decides
  /// which local hour and minute recurrence_schedule repeats. BC3 clears it
  /// on an all-day entry, stores it with no effect the API shows on a timed
  /// one-off, and a name it doesn't recognize is dropped without
  /// an error, falling back to the default
  /// (`Schedule::Entry::Recurrable#time_zone_name=` through
  /// `TimeZoneIdentifier.normalize`, then
  /// `Schedules::EntriesController#new_schedule_entry`).
  ///
  /// Permitted by `Schedules::Entries::BaseController#base_schedule_entry_params`
  /// but not yet in BC3's API docs, and not in the response: read the zone's
  /// effect back from recurrence_schedule.hour and minute.
  time_zone_name: String
}

/// The recurrence pattern a schedule entry is created with, or that a series
/// takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
/// only with apply_edits_to_future.
///
/// BC3 permits exactly these five keys
/// (`Schedules::Entries::BaseController#base_schedule_entry_params`). The
/// time of day, start date, duration and end date are derived from
/// starts_at, ends_at and recurs_until; they appear only in the response.
///
/// BC3 discards an invalid pattern, or one with fewer than two occurrences
/// before recurs_until, and still answers with success and a non-recurring
/// entry. Check the response's recurrence_schedule.
structure ScheduleEntryRecurrence {
  @required
  frequency: RecurrenceFrequency

  /// For `every_day`: up to seven days of the week, 0 (Sunday) through 6
  /// (Saturday); omit to recur every day. For `custom_month` without
  /// week_instance: exactly one day of the month, 1 through 31, required.
  /// Elsewhere days don't shape the schedule: Basecamp replaces them from
  /// starts_at for the weekly frequencies, `every_month`, `every_day_of_month`
  /// and `custom_month` with a week_instance, and keeps but doesn't use them
  /// for `every_weekday` and `every_year`.
  days: IntegerList

  /// For `every_month` and `custom_month`: the week of the month, 1 through 4,
  /// or -1 for the last week.
  week_instance: Integer

  /// For `custom_week`, and required there: repeat every 2 through 12 weeks.
  week_interval: Integer

  /// For `custom_month`, and required there: repeat every 2 through 12 months.
  month_interval: Integer
}

/// How a to-do repeats, as written on create and replace. BC3 permits exactly
/// `schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
/// derives the start date and time of day from the to-do's dates, and the
/// days for every frequency but `every_day` and a `custom_month` without a
/// week_instance, which take them from `schedule.days`. What it derives reads
/// back in repetition_schedule rather than being written here.
structure TodoRepetitionScheduleAttributes {
  /// The repeating pattern. A frequency of "" (the web form's "Don't
  /// repeat") stops the to-do repeating.
  @required
  schedule: TodoRepetitionPattern

  /// The last date the to-do can repeat on, as `YYYY-MM-DD`. Omit it to
  /// repeat indefinitely. Reads back as repetition_schedule.end_date.
  repeats_until: ISO8601Date
}

/// The pattern of a to-do's repetition: the five keys BC3 permits under
/// `repetition_schedule_attributes[schedule]`.
structure TodoRepetitionPattern {
  /// How often the to-do repeats, or "" to stop it repeating. An open enum,
  /// so the blank stop value is a string the type still carries.
  @required
  frequency: RecurrenceFrequency

  /// For `custom_month` without week_instance, and required there: the one
  /// day of the month it repeats on, 1 through 31. For `every_day`: the
  /// weekdays it repeats on, 0 (Sunday) through 6. Basecamp sets the days
  /// itself from the to-do's date for the weekly frequencies, `every_month`,
  /// `every_day_of_month` and a `custom_month` with a week_instance.
  days: IntegerList

  /// For `every_month` (1 when omitted) and `custom_month`: the week of the
  /// month, 1 through 4, or -1 for the last, to repeat on that week's weekday
  /// of the start date.
  week_instance: Integer

  /// For `custom_week`, and required there: repeat every 2 through 12 weeks.
  week_interval: Integer

  /// For `custom_month`, and required there: repeat every 2 through 12 months.
  month_interval: Integer
}

/// How often a recurring schedule entry or repeating to-do repeats: the nine
/// values BC3's `RecurrenceSchedule` validates frequency against.
enum RecurrenceFrequency {
  EVERY_DAY = "every_day"
  EVERY_WEEKDAY = "every_weekday"
  EVERY_WEEK = "every_week"
  EVERY_OTHER_WEEK = "every_other_week"
  EVERY_MONTH = "every_month"
  EVERY_DAY_OF_MONTH = "every_day_of_month"
  EVERY_YEAR = "every_year"
  CUSTOM_WEEK = "custom_week"
  CUSTOM_MONTH = "custom_month"
}

structure CreateScheduleEntryOutput {

  entry: ScheduleEntry
}

/// Replace a schedule entry with a new complete representation.
/// Basecamp keeps every field an entry update leaves out (bc3#15113): an
/// omitted field is unchanged, and "", [] or false clears it. The SDK's replace
/// sends an unset summary or description as "" and an unset all_day as false
/// (explicitClears), so it still replaces those; participant_ids, url and
/// highlighted stay off the wire unless set, and are then kept, as they always
/// were. starts_at and ends_at are required on replace. A change that moves the
/// window so that it ends before it starts is a 422.
/// On write, url is the entry's join link; on read the entry's url is its own
/// Basecamp API URL, and the join link is join_url. Participants read back as
/// people, not ids.
/// The SDK's updateEntry sends only the fields its caller set, in this one PUT.
/// Recurring entries are unreachable here. ensure_non_recurring_event redirects
/// both show and update to the entry's occurrence, so this operation serves
/// non-recurring entries only; read a recurring entry through
/// GetScheduleEntryOccurrence and change it through
/// ReplaceScheduleEntryOccurrence.
/// time_zone_name, recurs_until and recurrence_schedule are not modeled. The
/// last two are nil on a non-recurring entry, the only kind this route
/// serves, and BC3 keeps a stored time_zone_name when the request omits it.
/// A drafted entry keeps its current subscribers when the request addresses
/// neither subscriptions, notify, nor the participant parameters.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampWriteSemantics(mode: "replace", explicitClears: ["summary", "description", "all_day"])
@http(method: "PUT", uri: "/{accountId}/schedule_entries/{entryId}")
operation ReplaceScheduleEntry {
  input: ReplaceScheduleEntryInput
  output: ReplaceScheduleEntryOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ReplaceScheduleEntryInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  entryId: ScheduleEntryId

  summary: ScheduleEntrySummary

  /// The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
  /// full timestamp otherwise. Same rule as CreateScheduleEntry: send it
  /// verbatim, never parsed and re-rendered.
  @required
  starts_at: ISO8601DateOrTimestamp

  /// The entry's end. See starts_at for the date-vs-timestamp rule.
  @required
  ends_at: ISO8601DateOrTimestamp

  description: ScheduleEntryDescription
  /// Replaces the entry's participants.
  ///
  /// Omitting this member preserves the current participants; sending an empty
  /// array clears them. That guarantee is BC3-side and recent: until
  /// basecamp/bc3#12425, `Schedules::EntriesController#update` called
  /// `replace_participants` unconditionally, so any update omitting the key —
  /// including the shape in BC3's own "Update a schedule entry" doc example —
  /// silently removed every participant and notified each one. The controller
  /// now guards on the request actually addressing participants.
  participant_ids: PersonIdList
  /// Whether the entry occupies whole days rather than a time range.
  ///
  /// Omitting it keeps it. `schedule_entries.all_day` is NOT NULL with a
  /// `false` default, and the SDK's replace sends an unset one as false, which
  /// turns an all-day entry into a midnight-to-midnight timed one.
  ///
  /// Sending an explicit null is worse than omitting it: the column rejects
  /// NULL, so BC3 raises rather than falling back to the default. The same is
  /// true of highlighted.
  all_day: Boolean
  notify: Boolean
  /// The entry's join link — a video-call URL or similar, up to 2500
  /// characters, validated as a URL when present.
  ///
  /// Omitting this member preserves the current join link; sending an empty
  /// string clears it. Read it back as `join_url`, never as `url`: the entry's
  /// `url` is its own Basecamp API URL, written by a partial that renders
  /// before this one, so BC3 emits the join link under a non-colliding key.
  /// Echoing the response's `url` into this member would write the API URL into
  /// the join link.
  url: ScheduleEntryJoinUrl
  /// Whether the entry is highlighted on the schedule.
  ///
  /// Omitting this member preserves the current highlight; sending false
  /// removes it. Preserved on omission because until basecamp/bc3#12502 the
  /// field was writable but never returned, so no caller could resend it.
  highlighted: Boolean
}

structure ReplaceScheduleEntryOutput {

  entry: ScheduleEntry
}

/// Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ
///
/// This is how a recurring entry is changed: ReplaceScheduleEntry serves
/// entries that don't recur. The date is the one an occurrence falls on, and
/// 404 answers one that has no occurrence. An entry that doesn't recur, which
/// is what is left of a series once a change leaves it one occurrence, answers
/// with a redirect the SDK doesn't follow; change it with ReplaceScheduleEntry.
///
/// **Send everything the changed occurrence should have.** starts_at and
/// ends_at are required, and Basecamp clears every other member the request
/// leaves out: the participants, the description, the join link and the
/// highlight included. Read them first with GetScheduleEntryOccurrence.
///
/// A change splits the series, so the occurrences before it keep their details.
///
/// By default it changes this occurrence alone, which becomes an entry of its
/// own that doesn't recur. The original entry stops the day before it, and a new
/// recurring entry carries the series on from the next occurrence.
///
/// With `apply_edits_to_future` it changes this occurrence and every one after
/// it. The original entry stops the day before it, and a new entry carries the
/// series on with the change. Later occurrences that no longer fall on the new
/// schedule are trashed, or archived when they have comments.
///
/// The answer is the entry the changed occurrence now belongs to. Its id differs
/// from the one addressed, except for a change to the first occurrence, which
/// changes the original entry itself. An occurrence's comments move with it.
///
/// The SDK sends this once and never resends it, not after a 429 or a lost
/// answer either. A change that was saved has already split the series, so the
/// same request again answers 404 or a redirect, or can split it once more.
/// After a lost answer, read the schedule before trying again.
@idempotent
@basecampRetry(maxAttempts: 1, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/schedule_entries/{entryId}/occurrences/{date}")
operation ReplaceScheduleEntryOccurrence {
  input: ReplaceScheduleEntryOccurrenceInput
  output: ReplaceScheduleEntryOccurrenceOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ReplaceScheduleEntryOccurrenceInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  entryId: ScheduleEntryId

  /// The date the occurrence falls on now, before the change.
  @required
  @httpLabel
  date: ISO8601Date

  /// Left out, it is cleared, and the entry reads back as "Untitled".
  summary: ScheduleEntrySummary

  /// The occurrence's new start, as a bare date for an all-day entry or a full
  /// timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim.
  @required
  starts_at: ISO8601DateOrTimestamp

  /// The occurrence's new end. See starts_at for the date-vs-timestamp rule.
  @required
  ends_at: ISO8601DateOrTimestamp

  /// Left out, it is cleared.
  description: ScheduleEntryDescription

  /// The people taking part. Left out, everyone is removed. They are subscribed
  /// to what the change applies to; with apply_edits_to_future they become its
  /// only subscribers.
  participant_ids: PersonIdList

  /// Whether it occupies whole days rather than a time range. Left out, it is
  /// false.
  all_day: Boolean

  /// The join link, read back as `join_url`, never as `url`. Left out, it is
  /// cleared.
  url: ScheduleEntryJoinUrl

  /// Whether it is highlighted on the schedule. Left out, it is false.
  highlighted: Boolean

  /// Apply the change to every later occurrence too. Defaults to this one alone.
  /// Send recurrence_schedule with it, or the series stops recurring here.
  apply_edits_to_future: Boolean

  /// How the series recurs from this occurrence on. Used only with
  /// apply_edits_to_future, and ignored without it. Left out there, the series
  /// stops recurring: send the current pattern to keep it.
  ///
  /// As on CreateScheduleEntry, an invalid pattern is discarded without an
  /// error, which here also stops the series recurring. Check the response's
  /// recurrence_schedule.
  recurrence_schedule: ScheduleEntryRecurrence

  /// The date the recurrence ends, as `YYYY-MM-DD`. Used only with
  /// recurrence_schedule. Left out, the series recurs indefinitely, also when
  /// it had an end date before.
  recurs_until: ISO8601Date
}

structure ReplaceScheduleEntryOccurrenceOutput {

  entry: ScheduleEntry
}

// Note: Use TrashRecording to trash schedule entries

// ===== Timesheet Operations (Batch 3) =====

/// Get account-wide timesheet report
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/reports/timesheet.json")
@basecampResourceRoute(kind: "TimesheetReport", queryFilters: true)
operation GetTimesheetReport {
  input: GetTimesheetReportInput
  output: GetTimesheetReportOutput
  errors: [BadRequestError, NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetTimesheetReportInput {
  @required
  @httpLabel
  accountId: AccountId

  // These are the names Reports::TimesheetsController reads (bc3 master
  // b22a43a81f2, 2026-12-07): set_window calls
  // date_range_from_params(:start_date, :end_date) only when start_date is
  // present, and filter_params is params.permit(bucket_ids: [], people_ids: []).
  // Until this was fixed the SDK sent from, to and person_id, none of which
  // that controller reads, so a filtered call answered with the unfiltered
  // last-month report. doc/api/sections/timesheets.md documents start_date and
  // end_date correctly but names person_id and bucket_id singular: those are
  // the four branch's names (compatibility pin 9d73959a), and master's own
  // API test filters with bucket_ids[]. BC5 replaced BC4 in production
  // (COORDINATION.md), so the singular names are not modeled; a sync that
  // "corrects" these back to the doc's singulars reintroduces the bug.
  //
  // Kept to one doc line each: the Kotlin service emitter inlines a member's
  // documentation into the method KDoc verbatim.

  /// First day of the report, `YYYY-MM-DD`; requires end_date, and BC3 answers 400 without it or for a date it can't parse. Omit both for the last month.
  @httpQuery("start_date")
  start_date: ISO8601Date

  /// Last day of the report, `YYYY-MM-DD`; read only with start_date, and ignored without it.
  @httpQuery("end_date")
  end_date: ISO8601Date

  /// Only entries for these people: team members (not clients) the caller can see. Other ids are dropped, and if none remain the report is not filtered by person.
  @httpQuery("people_ids[]")
  people_ids: PersonIdList

  /// Only entries in these projects. Ids the caller can't see are dropped, and if none remain the report is not filtered by project.
  @httpQuery("bucket_ids[]")
  bucket_ids: ProjectIdList
}

structure GetTimesheetReportOutput {

  entries: TimesheetEntryList
}

/// Get timesheet for a specific project
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/projects/{projectId}/timesheet.json")
@basecampResourceRoute(kind: "ProjectTimesheet", queryFilters: true)
operation GetProjectTimesheet {
  input: GetProjectTimesheetInput
  output: GetProjectTimesheetOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetProjectTimesheetInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  // No date or person filter: TimesheetsController#show renders the whole
  // ledger (Timesheet::Ledger.new(@recording)) and reads no filter param, on
  // master (b22a43a81f2, 2026-12-07) and on the four branch alike. The from, to
  // and person_id this input used to carry were never read. Filter by date or
  // person through GetTimesheetReport (bucket_ids[] for a project).

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetProjectTimesheetOutput {

  entries: TimesheetEntryList
}

/// Get timesheet for a specific recording
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/timesheet.json")
operation GetRecordingTimesheet {
  input: GetRecordingTimesheetInput
  output: GetRecordingTimesheetOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetRecordingTimesheetInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  // No date or person filter: TimesheetsController#show renders the whole
  // ledger (Timesheet::Ledger.new(@recording)) and reads no filter param, on
  // master (b22a43a81f2, 2026-12-07) and on the four branch alike. The from, to
  // and person_id this input used to carry were never read. Filter by date or
  // person through GetTimesheetReport (bucket_ids[] for a project).

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetRecordingTimesheetOutput {

  entries: TimesheetEntryList
}

/// Get a single timesheet entry
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/timesheet_entries/{entryId}")
@basecampResourceRoute(kind: "TimesheetEntry", paths: ["projects/{bucketId}/timesheet/entries/{entryId}"])
operation GetTimesheetEntry {
  input: GetTimesheetEntryInput
  output: GetTimesheetEntryOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetTimesheetEntryInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  entryId: TimesheetEntryId
}

structure GetTimesheetEntryOutput {
  entry: TimesheetEntry
}

/// Create a timesheet entry on a recording
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/timesheet/entries.json", code: 201)
operation CreateTimesheetEntry {
  input: CreateTimesheetEntryInput
  output: CreateTimesheetEntryOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTimesheetEntryInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  date: ISO8601Date

  @required
  hours: String

  description: String

  person_id: PersonId
}

structure CreateTimesheetEntryOutput {
  entry: TimesheetEntry
}

/// Update a timesheet entry
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/timesheet_entries/{entryId}")
operation UpdateTimesheetEntry {
  input: UpdateTimesheetEntryInput
  output: UpdateTimesheetEntryOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateTimesheetEntryInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  entryId: TimesheetEntryId

  date: ISO8601Date

  hours: String

  description: String

  person_id: PersonId
}

structure UpdateTimesheetEntryOutput {
  entry: TimesheetEntry
}

/// Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/timesheet_entries/{entryId}", code: 204)
operation DestroyTimesheetEntry {
  input: DestroyTimesheetEntryInput
  output: DestroyTimesheetEntryOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DestroyTimesheetEntryInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  entryId: TimesheetEntryId
}

structure DestroyTimesheetEntryOutput {}

// Note: there is no recoverable removal for a timesheet entry. bc3's
// Timesheet::Entry declares trashable? and archivable? false (bc3 #12052), so
// TrashRecording and ArchiveRecording answer 403 for every entry.

// ===== Comment Shapes (Batch 1) =====

long CommentId
long RecordingId
string CommentContent

list CommentList {
  member: Comment
}

structure Comment {
  @required
  id: CommentId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  @required
  content: CommentContent
  @required
  content_attachments: RichTextAttachmentList
  boosts_count: Integer
  boosts_url: String

  /// Every boost on the comment, oldest first. Sent only by the list of a
  /// recording's comments, where it is empty when there are none; everywhere
  /// else a comment has `boosts_count` and `boosts_url` alone
  /// (BC3 #14769).
  boosts: BoostList

  /// The ID of the comment this one replies to (BC3 #14768). Absent when the
  /// comment is not a reply; kept after the quoted comment is deleted.
  original_id: CommentId

  /// The part of the quoted comment the reply picked out, as plain text.
  /// Present only when the reply was created with one; show it instead of the
  /// original's `content`.
  excerpt: String

  /// The comment this one replies to. Absent when the comment is not a reply,
  /// and once the quoted comment is trashed or deleted while `original_id`
  /// stays.
  original: CommentOriginal

  /// Identifies the comment's current content: it changes when that is edited,
  /// and not for a boost. Send it back with an update to have Basecamp refuse
  /// the update if someone edited the comment in between (BC3 #15264). Opaque:
  /// compare for equality only.
  content_version: String
}

/// The comment a reply quotes, as carried in a reply's `original`
/// (`comments/_original.json.jbuilder`). Not a full `Comment`: it has no
/// `parent`, `bucket`, `updated_at` or boosts, and never carries its own
/// `original`. `creator` has `id`, `name` and `avatar_url` only. The quoted
/// part, when there is one, is the reply's own `excerpt`.
structure CommentOriginal {
  @required
  id: CommentId
  @required
  status: RecordingStatus
  @required
  created_at: ISO8601Timestamp
  @required
  url: String
  @required
  app_url: String
  @required
  creator: Person
  @required
  content: CommentContent
  @required
  content_attachments: RichTextAttachmentList

  /// The quoted comment's title, such as `Re: We won Leto!` (BC3 #15104).
  title: String
  /// `Comment` (BC3 #15104).
  type: RecordingType
}

structure RecordingParent {
  @required
  id: Long
  @required
  title: String
  @required
  type: RecordingType
  @required
  url: String
  @required
  app_url: String
  // Optional project context. Absent for a recording's `parent` reference (same
  // bucket as the recording); populated when a boost feed embeds the boosted
  // recording (my/boosts) so callers can identify its project.
  bucket: RecordingBucket
}

// ===== Message Shapes (Batch 1) =====

long MessageId
long MessageBoardId
long MessageTypeId
string MessageSubject
string MessageContent
string MessageTypeName
string MessageTypeIcon

list MessageList {
  member: Message
}

structure Message {
  @required
  id: MessageId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  /// Same as `subject`.
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  /// The record's address in the API: JSON, for the SDK. To open the record in
  /// Basecamp or a browser, use `app_url`.
  @required
  url: String
  /// The record's web address, to open in Basecamp or a browser.
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  @required
  subject: MessageSubject
  /// The body of the message, as HTML.
  @required
  content: MessageContent
  @required
  content_attachments: RichTextAttachmentList

  /// The message's category, when it is filed under one. Rendered by the shared
  /// recordings/_category partial (id, name, icon), not the full `MessageType`,
  /// which also carries timestamps.
  category: RecordingCategory
  boosts_count: Integer
  boosts_url: String

  /// Identifies the message's current subject and content: it changes when
  /// either is edited, and not for a comment, boost, pin, or a change of
  /// subscribers, status or category. Send it back with an update to have
  /// Basecamp refuse the update if someone edited the message in between
  /// (BC3 #15108). Opaque: compare for equality only.
  content_version: String
}

structure MessageBoard {
  @required
  id: MessageBoardId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  position: Integer
  @required
  bucket: TodoBucket
  @required
  creator: Person
  messages_count: Integer
  messages_url: String
  app_messages_url: String
}

list MessageTypeList {
  member: MessageType
}

structure MessageType {
  @required
  id: MessageTypeId
  @required
  name: MessageTypeName
  @required
  icon: MessageTypeIcon
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
}

// ===== Vault Shapes (Batch 2) =====

long VaultId
string VaultTitle

list VaultList {
  member: Vault
}

structure Vault {
  @required
  id: VaultId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: VaultTitle
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  position: Integer
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  documents_count: Integer
  documents_url: String
  uploads_count: Integer
  uploads_url: String
  vaults_count: Integer
  vaults_url: String

  /// The folder's color label in Docs & Files: white, red, orange, yellow,
  /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
  /// no label (BC3 #14775).
  color: String
}

// ===== Document Shapes (Batch 2) =====

long DocumentId
string DocumentTitle
string DocumentContent

list DocumentList {
  member: Document
}

structure Document {
  @required
  id: DocumentId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: DocumentTitle
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  position: Integer
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  content: DocumentContent
  @required
  content_attachments: RichTextAttachmentList
  boosts_count: Integer
  boosts_url: String

  /// The document's color label in Docs & Files: white, red, orange, yellow,
  /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
  /// no label (BC3 #14775).
  color: String

  /// Identifies the document's current title and content: it changes when
  /// either is edited, and not for a comment, boost, pin, or a change of
  /// subscribers or status. Send it back with an update to have
  /// Basecamp refuse the update if someone edited the document in between
  /// (BC3 #15108). Opaque: compare for equality only.
  content_version: String
}

// ===== Upload Shapes (Batch 2) =====

long UploadId
string UploadDescription
string UploadBaseName
string AttachableSgid
string AttachmentFilename

list UploadList {
  member: Upload
}

structure Upload {
  @required
  id: UploadId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  position: Integer
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  description: UploadDescription
  @required
  description_attachments: RichTextAttachmentList
  content_type: String
  byte_size: Long
  width: Integer
  height: Integer
  @basecampAuthRoutableUrl
  download_url: String
  filename: String
  boosts_count: Integer
  boosts_url: String

  /// The upload's color label in Docs & Files: white, red, orange, yellow,
  /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
  /// no label (BC3 #14775).
  color: String
}

// ===== Cloud File Shapes =====

long CloudFileId
string CloudFileTitle
string CloudFileDescription

/// Short identifier for the external service — "dropbox", "google_doc",
/// "figma", "other", … Derived from the CloudFile::Service subclass name, so it
/// is always present. `other` accepts any well-formed HTTPS URL.
string CloudFileServiceCode

list CloudFileList {
  member: CloudFile
}

list CloudFileServicePatternList {
  member: String
}

/// The external service a cloud file points at, embedded in every cloud file
/// response so clients can render the service's name, supporting text, and
/// example URL without shipping a hard-coded catalogue. Serialized by
/// CloudFile::Service#as_json.
structure CloudFileService {
  @required
  name: String

  /// A representative URL for the service, suitable as an input placeholder.
  @required
  example_url: String

  @required
  code: CloudFileServiceCode

  /// Regular expressions the cloud file's `url` is validated against. Sending a
  /// `url` that matches none of the selected service's patterns is a 422.
  @required
  valid_patterns: CloudFileServicePatternList

  /// Human-readable hint ("a file or folder on Dropbox"). Absent for services
  /// that declare none — CloudFile::Service::Services::Other, for one.
  supporting_text: String
}

structure CloudFile {
  @required
  id: CloudFileId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: CloudFileTitle
  @required
  inherits_status: Boolean
  @required
  type: String

  /// The link on the external service — NOT this record's API URL. The
  /// cloud_files jbuilder renders the shared recording partial first and then
  /// `json.(recording.recordable, :url, :service)`, which overwrites the
  /// recording's `url` key with the recordable's. `app_url` is still this
  /// record's Basecamp URL.
  @required
  url: String

  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  position: Integer
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  description: CloudFileDescription
  @required
  description_attachments: RichTextAttachmentList
  @required
  service: CloudFileService
  boosts_count: Integer
  boosts_url: String

  /// The cloud file's color label in Docs & Files: white, red, orange, yellow,
  /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
  /// no label (BC3 #14775).
  color: String
}

// ===== Google Document Shapes =====

long GoogleDocumentId
string GoogleDocumentTitle
string GoogleDocumentDescription

list GoogleDocumentList {
  member: GoogleDocument
}

/// One of "doc", "sheet", "slide", "other". Values from bc3
/// app/models/google_document.rb (`enum :document_type`). On the way in an
/// unrecognized value is rejected up front with a field-keyed 422
/// ({"errors": {"document_type": ["is not a valid document type"]}}) rather
/// than reaching validation.
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum GoogleDocumentType {
    DOC = "doc"
    SHEET = "sheet"
    SLIDE = "slide"
    OTHER = "other"
}

structure GoogleDocument {
  @required
  id: GoogleDocumentId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: GoogleDocumentTitle
  @required
  inherits_status: Boolean
  @required
  type: String

  /// The Google Workspace document link — NOT this record's API URL. Same
  /// recordable-overwrites-recording rendering as CloudFile#url.
  @required
  url: String

  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  position: Integer
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  description: GoogleDocumentDescription
  @required
  description_attachments: RichTextAttachmentList
  @required
  document_type: GoogleDocumentType
  boosts_count: Integer
  boosts_url: String

  /// The Google document's color label in Docs & Files: white, red, orange, yellow,
  /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
  /// no label (BC3 #14775).
  color: String
}

// ===== Schedule Shapes (Batch 3) =====

long ScheduleId
long ScheduleEntryId
string ScheduleEntrySummary
string ScheduleEntryDescription
string ScheduleEntryJoinUrl

@documentation("active|archived|trashed")
string ScheduleEntryStatus

structure Schedule {
  @required
  id: ScheduleId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  position: Integer
  @required
  bucket: TodoBucket
  @required
  creator: Person
  include_due_assignments: Boolean
  entries_count: Integer
  entries_url: String
}

list ScheduleEntryList {
  member: ScheduleEntry
}

structure ScheduleEntry {
  @required
  id: ScheduleEntryId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  @required
  summary: ScheduleEntrySummary
  description: ScheduleEntryDescription
  @required
  description_attachments: RichTextAttachmentList
  /// Always sent. schedule_entries.all_day is NOT NULL with a false default,
  /// and every partial that renders an entry emits it.
  @required
  all_day: Boolean
  /// Always sent, and a date rather than a timestamp for an all-day entry:
  /// BC3 renders starts_at_date_or_time, which is `starts_at.to_date` unless
  /// the entry is timed, so an all-day entry reads back as `2016-06-01` and a
  /// timed one as a full timestamp. The sibling all_day field discriminates.
  ///
  /// ISO8601DateOrTimestamp carries no date format, so both shapes decode;
  /// treat the value as opaque and round-trip it verbatim rather than parsing
  /// it into a date type and re-rendering, which would rewrite an all-day
  /// entry's bounds.
  @required
  starts_at: ISO8601DateOrTimestamp
  /// Always sent. See starts_at for the date-vs-timestamp rendering.
  @required
  ends_at: ISO8601DateOrTimestamp
  participants: PersonList
  /// The entry's join link, or null when it has none.
  ///
  /// Sent under this key rather than `url`, which is the entry's own Basecamp
  /// API URL: recordings/_recording writes that key first and the entry partial
  /// renders after it. Write it back through the `url` member of
  /// ReplaceScheduleEntry — the two spellings are deliberate, not a typo.
  ///
  /// Optional is now UNDER-modelled, and deliberately left that way for one
  /// release. Every operation that still returns this structure —
  /// GetScheduleEntry, GetScheduleEntryOccurrence, ListScheduleEntries,
  /// CreateScheduleEntry, ReplaceScheduleEntry — renders
  /// schedules/entries/_entry, which emits this key unconditionally, so it is
  /// really required-and-nullable.
  ///
  /// It was optional because this structure used to cover two wire shapes: the
  /// reduced schedules/calendar/_entry, which omits it, reached here through
  /// GetUpcomingSchedule. That is no longer true — the report has its own
  /// UpcomingScheduleEntry projection (#635) — so the reason is retired and
  /// only the cost of tightening remains. Promoting it is a separate contract
  /// change: it forces every inline schedule-entry stub across six SDKs to
  /// carry the key, and pairs with a required-and-nullable jsonAdd, so it
  /// belongs in its own reviewable diff rather than riding this one.
  join_url: ScheduleEntryJoinUrl
  /// Whether the entry is highlighted on the schedule.
  ///
  /// Under-modelled for the same reason as join_url, and more plainly so: this
  /// one is not even nullable (`schedule_entries.highlighted` is NOT NULL with
  /// a false default), so the entry partial's unconditional emission makes it
  /// straightforwardly @required. Tracked with join_url.
  highlighted: Boolean
  boosts_count: Integer
  boosts_url: String
  /// The entry's recurrence, present only when the entry recurs: the entry
  /// partial emits it under `if recording.recurring?`, and
  /// GetScheduleEntryOccurrence always emits it, since only a recurring entry
  /// has occurrences.
  recurrence_schedule: RecurrenceSchedule
}

/// A recurring schedule entry's or repeating to-do's pattern, as BC3 renders
/// it: `RecurrenceSchedule#as_json`, which always emits all ten keys. A
/// to-do's reads back with hour and minute 0 and duration null.
///
/// frequency, hour, minute and start_date are always populated. The other six
/// are null when they do not apply: the frequency-gated readers return nil for
/// week_instance, week_interval and month_interval outside their frequencies,
/// days may be null for `every_day` and `every_weekday`, duration is null when
/// the entry has no end, and end_date is null when the entry recurs
/// indefinitely. They are modeled optional and nullable.
structure RecurrenceSchedule {
  /// How often the entry repeats. An open enum, so an entry whose frequency
  /// BC3 adds later still decodes, keeping the string it arrived as.
  @required
  frequency: RecurrenceFrequency

  /// Sorted days: days of the week (0 = Sunday) for the weekly and monthly
  /// frequencies, days of the month for `every_day_of_month` and a
  /// day-based `custom_month`.
  days: IntegerList

  /// Hour of the day the entry starts, in the entry's time zone; 0 for an
  /// all-day entry.
  @required
  hour: Integer

  /// Minute of the hour the entry starts; 0 for an all-day entry.
  @required
  minute: Integer

  week_instance: Integer
  week_interval: Integer
  month_interval: Integer

  /// The first occurrence's date, from starts_at.
  @required
  start_date: ISO8601Date

  /// The last date the entry can recur on: the recurs_until it was created
  /// with, or null when it recurs indefinitely.
  end_date: ISO8601Date

  /// Length of each occurrence in seconds, from starts_at and ends_at.
  duration: Integer
}

// ===== Timesheet Shapes (Batch 3) =====

long TimesheetEntryId

list TimesheetEntryList {
  member: TimesheetEntry
}

structure TimesheetEntry {
  @required
  id: TimesheetEntryId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  date: ISO8601Date
  description: String
  hours: String

  /// The person the time is logged for (distinct from creator)
  person: Person
}

// =============================================================================
// BATCH 4: Campfires, Chatbots, Forwards/Inboxes (Real-time)
// =============================================================================

// ===== Campfire Operations =====

/// List all campfires across the account
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/chats.json")
operation ListCampfires {
  input: ListCampfiresInput
  output: ListCampfiresOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListCampfiresInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListCampfiresOutput {

  campfires: CampfireList
}

/// Get a campfire by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/chats/{campfireId}")
@basecampResourceRoute(kind: "Campfire", paths: ["buckets/{bucketId}/chats/{campfireId}"])
operation GetCampfire {
  input: GetCampfireInput
  output: GetCampfireOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCampfireInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId
}

structure GetCampfireOutput {

  campfire: Campfire
}

/// List all lines (messages) in a campfire
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/chats/{campfireId}/lines.json")
operation ListCampfireLines {
  input: ListCampfireLinesInput
  output: ListCampfireLinesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListCampfireLinesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId

  @httpQuery("sort")
  sort: RecordingSortField

  @httpQuery("direction")
  direction: SortDirection

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListCampfireLinesOutput {

  lines: CampfireLineList
}

/// Get a campfire line by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/chats/{campfireId}/lines/{lineId}")
@basecampResourceRoute(kind: "CampfireLine", paths: ["buckets/{bucketId}/chats/{campfireId}/lines/{lineId}", "buckets/{bucketId}/chats/{campfireId}@{lineId}"])
operation GetCampfireLine {
  input: GetCampfireLineInput
  output: GetCampfireLineOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCampfireLineInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId

  @required
  @httpLabel
  lineId: CampfireLineId
}

structure GetCampfireLineOutput {

  line: CampfireLine
}

/// Create a new line (message) in a campfire
///
/// It is a POST with no idempotency flag, so the SDK sends it once: after a
/// lost answer or a 5xx the caller doesn't know whether the line was saved.
/// With a `uuid`, sending the same request again is safe: since BC3 #14017
/// (2d578f2), a repeat with the same `uuid` and `content_type`, from the same
/// person in the same Campfire within a day, finds the line the first attempt
/// created and creates or announces no other. Only the `uuid` is matched, not
/// the content. A plain-text line is still found after an edit made it rich
/// text.
///
/// A repeat's `201` carries the one line, whichever attempt saved it, as it
/// is now: edited, or even since deleted.
///
/// A repeat's `422` can mean the first attempt is still running: bc3 waits up
/// to five seconds for it, then refuses the repeat without saving anything.
/// Send it again. A `422` also answers blank content or a reply to a line
/// that is gone, which no repeat cures.
///
/// Without a `uuid`, every request creates a line, so a repeat can post it
/// twice.
///
/// Answers `201` with the line, or `202` with nothing when the message goes
/// to a chatbot: a `type` of `integration_command`, or any text in a Ping with
/// a chatbot. The line, and the chatbot's reply, arrive in the chat soon after.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampEmptyAnswer(status: 202)
@http(method: "POST", uri: "/{accountId}/chats/{campfireId}/lines.json", code: 201)
operation CreateCampfireLine {
  input: CreateCampfireLineInput
  output: CreateCampfireLineOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateCampfireLineInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId

  /// The message. Required unless `type` is `upload`, which ignores it.
  content: String

  content_type: String

  /// The ID of the line this one replies to. It must be a line in the same
  /// Campfire (or Ping) that is not trashed or deleted, or the create answers
  /// 422 (BC3 #14461).
  original_id: CampfireLineId

  /// The part of the original line being replied to, kept with the reply.
  /// Only used with `original_id`.
  excerpt: String

  /// A unique string the caller generates for this line, up to 255
  /// characters. Repeating a create with the same `uuid` and `content_type`
  /// answers 201 with the line the first attempt created, instead of creating
  /// another; lines are matched per person within a Campfire for one day.
  /// While the first attempt is still running, a repeat can answer 422; send
  /// it again. Without a `uuid`, every request creates a line.
  uuid: String

  /// What to post, when it isn't text: `upload` for one line of files already
  /// uploaded, or `integration_command` for a chatbot's command. Leave it out
  /// for text.
  type: String

  /// The label of a line of files, such as "2 images". Required with a `type`
  /// of `upload`, and only used with it.
  name: String

  /// The `attachable_sgid` of each file, from CreateAttachment. Only used with
  /// a `type` of `upload`. A file that can't be used is left off; when none
  /// can, the create answers 422.
  sgid: AttachableSgidList

  /// The chatbot's name. Required with a `type` of `integration_command`, and
  /// only used with it. `content` is then the message as typed, such as
  /// "!deploy beta".
  service_name: String

  /// The words after the chatbot's name, such as "beta" in "!deploy beta".
  /// Only used with a `type` of `integration_command`.
  command: String
}

list AttachableSgidList {
  member: String
}

structure CreateCampfireLineOutput {

  line: CampfireLine
}

/// Update an existing campfire line; the content is always treated as rich text (HTML).
/// The server coerces every edited line to rich text and ignores any content
/// type hint. Only the line's creator may edit it, and only text and
/// rich-text lines are editable. Answers `200 OK` with the updated line
/// (BC3 #14536).
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/chats/{campfireId}/lines/{lineId}", code: 200)
operation UpdateCampfireLine {
  input: UpdateCampfireLineInput
  output: UpdateCampfireLineOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateCampfireLineInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId

  @required
  @httpLabel
  lineId: CampfireLineId

  /// The new line content, interpreted as rich text (HTML)
  @required
  content: String
}

structure UpdateCampfireLineOutput {

  line: CampfireLine
}

/// Delete a campfire line; allowed for the line's creator or an admin.
/// The API responds 403 Forbidden otherwise.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/chats/{campfireId}/lines/{lineId}", code: 204)
operation DeleteCampfireLine {
  input: DeleteCampfireLineInput
  output: DeleteCampfireLineOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteCampfireLineInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId

  @required
  @httpLabel
  lineId: CampfireLineId
}

structure DeleteCampfireLineOutput {}

// ===== Campfire Upload Operations =====

/// List uploaded files in a campfire
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/chats/{campfireId}/uploads.json")
operation ListCampfireUploads {
  input: ListCampfireUploadsInput
  output: ListCampfireUploadsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListCampfireUploadsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId

  @httpQuery("sort")
  sort: RecordingSortField

  @httpQuery("direction")
  direction: SortDirection

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListCampfireUploadsOutput {

  uploads: CampfireLineList
}

/// Upload a file to a campfire
@basecampRetry(maxAttempts: 3, baseDelayMs: 2000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/chats/{campfireId}/uploads.json", code: 201)
operation CreateCampfireUpload {
  input: CreateCampfireUploadInput
  output: CreateCampfireUploadOutput
  errors: [ValidationError, StorageLimitError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateCampfireUploadInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  campfireId: CampfireId

  /// Filename for the uploaded file (e.g. "report.pdf").
  @required
  @httpQuery("name")
  name: String

  /// A unique string the caller generates for this upload, up to 255
  /// characters, as on CreateCampfireLine: the line carries it back, and
  /// repeating the upload with it within a day answers with the line the first
  /// attempt created.
  @httpQuery("uuid")
  uuid: String

  /// Raw binary content of the file. Set the Content-Type header to match
  /// the file's media type (e.g. "image/png", "application/pdf").
  @required
  @httpPayload
  data: Blob
}

structure CreateCampfireUploadOutput {

  upload: CampfireLine
}

// ===== Chatbot Operations =====

/// List all chatbots for a campfire
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/chats/{campfireId}/integrations.json")
operation ListChatbots {
  input: ListChatbotsInput
  output: ListChatbotsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListChatbotsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  campfireId: CampfireId
}

structure ListChatbotsOutput {

  chatbots: ChatbotList
}

/// Get a chatbot by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/chats/{campfireId}/integrations/{chatbotId}")
@basecampResourceRoute(kind: "Chatbot")
operation GetChatbot {
  input: GetChatbotInput
  output: GetChatbotOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetChatbotInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  campfireId: CampfireId

  @required
  @httpLabel
  chatbotId: ChatbotId
}

structure GetChatbotOutput {

  chatbot: Chatbot
}

/// Create a new chatbot for a campfire
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/chats/{campfireId}/integrations.json", code: 201)
operation CreateChatbot {
  input: CreateChatbotInput
  output: CreateChatbotOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateChatbotInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  campfireId: CampfireId

  @required
  service_name: String

  command_url: String
}

structure CreateChatbotOutput {

  chatbot: Chatbot
}

/// Update an existing chatbot
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/buckets/{bucketId}/chats/{campfireId}/integrations/{chatbotId}")
operation UpdateChatbot {
  input: UpdateChatbotInput
  output: UpdateChatbotOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateChatbotInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  campfireId: CampfireId

  @required
  @httpLabel
  chatbotId: ChatbotId

  @required
  service_name: String

  command_url: String
}

structure UpdateChatbotOutput {

  chatbot: Chatbot
}

/// Delete a chatbot
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/buckets/{bucketId}/chats/{campfireId}/integrations/{chatbotId}", code: 204)
operation DeleteChatbot {
  input: DeleteChatbotInput
  output: DeleteChatbotOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteChatbotInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  campfireId: CampfireId

  @required
  @httpLabel
  chatbotId: ChatbotId
}

structure DeleteChatbotOutput {}

// ===== Inbox Operations =====

/// Get an inbox by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/inboxes/{inboxId}")
@basecampResourceRoute(kind: "Inbox", paths: ["buckets/{bucketId}/inboxes/{inboxId}"])
operation GetInbox {
  input: GetInboxInput
  output: GetInboxOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetInboxInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  inboxId: InboxId
}

structure GetInboxOutput {

  inbox: Inbox
}

// ===== Forward Operations =====

/// List all forwards in an inbox
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/inboxes/{inboxId}/inbox_forwards.json")
operation ListForwards {
  input: ListForwardsInput
  output: ListForwardsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListForwardsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  inboxId: InboxId

  @httpQuery("sort")
  sort: RecordingSortField

  @httpQuery("direction")
  direction: SortDirection

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListForwardsOutput {

  forwards: ForwardList
}

/// Get a forward by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/inbox_forwards/{forwardId}")
@basecampResourceRoute(kind: "InboxForward", paths: ["buckets/{bucketId}/inbox_forwards/{forwardId}"])
operation GetForward {
  input: GetForwardInput
  output: GetForwardOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetForwardInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  forwardId: ForwardId
}

structure GetForwardOutput {

  forward: Forward
}

/// List all replies to a forward
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/inbox_forwards/{forwardId}/replies.json")
operation ListForwardReplies {
  input: ListForwardRepliesInput
  output: ListForwardRepliesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListForwardRepliesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  forwardId: ForwardId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListForwardRepliesOutput {

  replies: ForwardReplyList
}

/// Get a forward reply by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/inbox_forwards/{forwardId}/replies/{replyId}")
@basecampResourceRoute(kind: "InboxForwardReply", paths: ["buckets/{bucketId}/inbox_forwards/{forwardId}/replies/{replyId}"])
operation GetForwardReply {
  input: GetForwardReplyInput
  output: GetForwardReplyOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetForwardReplyInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  forwardId: ForwardId

  @required
  @httpLabel
  replyId: ForwardReplyId
}

structure GetForwardReplyOutput {

  reply: ForwardReply
}

// ===== Campfire Shapes =====

long CampfireId
long CampfireLineId
long ChatbotId

list CampfireList {
  member: Campfire
}

structure Campfire {
  @required
  id: CampfireId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  position: Integer
  @required
  bucket: TodoBucket
  @required
  creator: Person
  topic: String
  lines_url: String
  files_url: String
}

list CampfireLineList {
  member: CampfireLine
}

structure CampfireLine {
  @required
  id: CampfireLineId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  /// The record's address in the API: JSON, for the SDK. To open the record in
  /// Basecamp or a browser, use `app_url`.
  @required
  url: String
  /// The record's web address, to open in Basecamp or a browser.
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String

  /// What was said, as HTML: a line typed as plain text comes back escaped. On
  /// a code snippet it is the code itself, not HTML. Absent on an uploaded
  /// file, which is in `attachments`, and on a `/play` sound that shows only a
  /// picture. `title` is the same as plain text, cut to 100 characters.
  content: String
  attachments: CampfireLineAttachmentList
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  boosts_count: Integer
  boosts_url: String

  /// The ID of the line this one replies to (BC3 #14407). Absent when the line
  /// is not a reply; kept after the quoted line is deleted.
  original_id: CampfireLineId

  /// The line this one replies to. Absent when the line is not a reply, and
  /// once the quoted line has been deleted while `original_id` stays.
  original: CampfireLineOriginal

  /// The string the line's sender gave when creating it, so a client can match
  /// a line it sent to its own pending copy. Null when there was none
  /// (BC3 #14759).
  uuid: String

  /// The language of a code line, such as `ruby`. Absent on every other line.
  language: String

  /// The sound a `/play` line plays. Absent on every other line.
  sound_url: String

  /// The picture of a `/play` line whose sound has one, sent in place of
  /// `content`. Absent on every other line.
  image_url: String
}

/// The line a reply quotes, as carried in a reply's `original`
/// (`chats/lines/_original.json.jbuilder`). Not a full `CampfireLine`: it has
/// no `parent`, `bucket` or `updated_at`, and never carries its own `original`.
structure CampfireLineOriginal {
  @required
  id: CampfireLineId
  /// The quoted line's recording status (`app/models/recording/status.rb`).
  @required
  status: RecordingStatus
  /// The quoted line as plain text, cut to its first 100 characters.
  @required
  title: String
  @required
  created_at: ISO8601Timestamp
  /// The quoted line's recordable type, one of the `Chat::Lines::*` kinds.
  @required
  type: RecordingType
  @required
  url: String
  @required
  app_url: String
  @required
  creator: Person

  /// The part of the quoted line the reply picked out, as plain text. Present
  /// only when the reply was created with an `excerpt`.
  excerpt: String

  content: String
  attachments: CampfireLineAttachmentList

  /// Search results only: the quoted line as plain text, up to 300
  /// characters, with no highlighting.
  plain_text_content: String

  /// The language of a code line, such as `ruby`. Absent on every other line.
  language: String

  /// The sound a `/play` line plays. Absent on every other line.
  sound_url: String

  /// The picture of a `/play` line whose sound has one, sent in place of
  /// `content`. Absent on every other line.
  image_url: String
}

list CampfireLineAttachmentList {
  member: CampfireLineAttachment
}

/// A file on an upload line (`chats/lines/_upload.json.jbuilder`). A gallery is
/// one upload line with a file for each picture.
structure CampfireLineAttachment {
  title: String
  /// A preview of the file, when `previewable`.
  url: String
  filename: String
  content_type: String
  byte_size: Long
  @basecampAuthRoutableUrl
  download_url: String

  /// Pixel width. With `height`, the ratio to draw the preview at when the file
  /// is `previewable`; the preview itself can be smaller. Null until the
  /// preview is made and for a file without dimensions, and may be
  /// float-spelled (`1024.0`), see `RichTextAttachment.width` (BC3 #14763).
  width: Integer
  /// See `width`.
  height: Integer
  /// The file's storage key.
  key: String
  /// Whether `url`, `preview_url` and `thumbnail_url` show a preview.
  previewable: Boolean
  /// Full-size preview URL.
  preview_url: String
  /// Thumbnail URL.
  thumbnail_url: String
  /// True while the preview is still being made, and absent otherwise.
  /// Processing can fail or take long, so don't wait for it indefinitely.
  processing_preview: Boolean
}

list ChatbotList {
  member: Chatbot
}

structure Chatbot {
  @required
  id: ChatbotId
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  service_name: String
  /// Only present when the requester is an account administrator; possession of this URL is enough to command the bot.
  command_url: String
  url: String
  app_url: String
  /// Only present when the requester is an account administrator; possession of this URL is enough to post lines as the bot.
  lines_url: String
}

// ===== Inbox/Forward Shapes =====

long InboxId
long ForwardId
long ForwardReplyId

structure Inbox {
  @required
  id: InboxId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  position: Integer
  @required
  bucket: TodoBucket
  @required
  creator: Person
  forwards_count: Integer
  forwards_url: String
}

list ForwardList {
  member: Forward
}

structure Forward {
  @required
  id: ForwardId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  content: String
  @required
  content_attachments: RichTextAttachmentList
  @required
  subject: String
  from: String
  replies_count: Integer
  replies_url: String
}

list ForwardReplyList {
  member: ForwardReply
}

structure ForwardReply {
  @required
  id: ForwardReplyId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  @required
  content: String
  @required
  content_attachments: RichTextAttachmentList
  boosts_count: Integer
  boosts_url: String
}

// =============================================================================
// BATCH 5: CardTables, Cards, CardColumns, CardSteps (Kanban)
// =============================================================================

// ===== CardTable Operations =====

/// Get a card table by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/card_tables/{cardTableId}")
@basecampResourceRoute(kind: "CardTable", paths: ["buckets/{bucketId}/card_tables/{cardTableId}"])
operation GetCardTable {
  input: GetCardTableInput
  output: GetCardTableOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCardTableInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardTableId: CardTableId
}

structure GetCardTableOutput {

  card_table: CardTable
}

// ===== Card Operations =====

/// List cards in a column
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/card_tables/lists/{columnId}/cards.json")
operation ListCards {
  input: ListCardsInput
  output: ListCardsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListCardsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  columnId: CardColumnId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListCardsOutput {

  cards: CardList
}

/// Get a card by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/card_tables/cards/{cardId}")
@basecampResourceRoute(kind: "Card", paths: ["buckets/{bucketId}/card_tables/cards/{cardId}"])
operation GetCard {
  input: GetCardInput
  output: GetCardOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCardInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardId: CardId
}

structure GetCardOutput {

  card: Card
}

/// Create a card in a column
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/card_tables/lists/{columnId}/cards.json", code: 201)
operation CreateCard {
  input: CreateCardInput
  output: CreateCardOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateCardInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  columnId: CardColumnId

  @required
  title: String

  content: String
  due_on: ISO8601Date

  /// People to assign to the new card. BC3 keeps only the ids it finds among
  /// the card table's reachable people and silently drops the rest.
  assignee_ids: PersonIdList

  /// Notify the people assigned through assignee_ids. Off unless true.
  notify: Boolean
}

structure CreateCardOutput {

  card: Card
}

/// Update an existing card
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/card_tables/cards/{cardId}")
operation UpdateCard {
  input: UpdateCardInput
  output: UpdateCardOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateCardInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardId: CardId

  title: String
  content: String
  @basecampClearable
  due_on: ISO8601Date
  assignee_ids: PersonIdList

  /// Notify people newly assigned through assignee_ids in this same request.
  /// Off unless true, and has no effect without assignee_ids: people already
  /// assigned are not notified again.
  notify: Boolean
}

structure UpdateCardOutput {

  card: Card
}

/// Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).
///
/// `column_id` may be any column in the card's project, including a column on
/// another card table in the same project; the card moves there directly, with
/// no wormhole needed. To send the card to another project, pass the id of a
/// linked wormhole (`linked: true`) the card table already has, listed in
/// GetCardTable's `wormholes`; an unlinked or unreachable one returns not found.
/// A move through a wormhole is queued: the card arrives under a new id and its
/// old id then returns not found. `position` does not control where it lands,
/// but if supplied it must still be a positive integer.
///
/// No wormhole is needed to move a card to another project's card table either:
/// MoveRecording with that card table as `filing_destination_id` moves it, and
/// the card lands in Triage, or in Done if it is completed. Create a wormhole
/// only when the card table should keep that shortcut.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/card_tables/cards/{cardId}/moves.json", code: 204)
operation MoveCard {
  input: MoveCardInput
  output: MoveCardOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure MoveCardInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardId: CardId

  /// Any column in the card's project, on this or another card table, or a
  /// wormhole id to send the card to another project.
  @required
  column_id: CardColumnId

  /// 1-indexed position within the destination column. Defaults to 1 (top).
  position: Integer
}

structure MoveCardOutput {}

/// Assign a card to one person, replacing its assignees and notifying the new one.
///
/// Returns the updated card. The person replaces all current assignees; to keep
/// the others, or to leave the card with nobody, send the whole list as
/// UpdateCard's `assignee_ids`. Someone newly assigned is notified, with no way
/// to turn that off here (UpdateCard notifies only when `notify` is true), except
/// when they assign themselves. Assigning the person who is already the only
/// assignee changes nothing and notifies nobody, so a repeat is harmless.
///
/// A person who isn't on the card's project and couldn't join it answers 404,
/// as does a card the current person can't see.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/card_tables/cards/{cardId}/assignments.json", code: 200)
operation AssignCard {
  input: AssignCardInput
  output: AssignCardOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure AssignCardInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardId: CardId

  /// The id of the person to assign, as a string, or `me` for the current
  /// person. Replaces everyone assigned to the card now.
  @required
  assignee_id: String
}

structure AssignCardOutput {

  card: Card
}

// Note: Use TrashRecording to trash cards

// ===== CardColumn Operations =====

/// Get a card column by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/card_tables/columns/{columnId}")
@basecampResourceRoute(kind: "CardColumn", paths: ["buckets/{bucketId}/card_tables/columns/{columnId}"])
operation GetCardColumn {
  input: GetCardColumnInput
  output: GetCardColumnOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCardColumnInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  columnId: CardColumnId
}

structure GetCardColumnOutput {

  column: CardColumn
}

/// Create a column in a card table
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/card_tables/{cardTableId}/columns.json", code: 201)
operation CreateCardColumn {
  input: CreateCardColumnInput
  output: CreateCardColumnOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateCardColumnInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardTableId: CardTableId

  @required
  title: String

  description: String
}

structure CreateCardColumnOutput {

  column: CardColumn
}

/// Update an existing column
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/card_tables/columns/{columnId}")
operation UpdateCardColumn {
  input: UpdateCardColumnInput
  output: UpdateCardColumnOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateCardColumnInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  columnId: CardColumnId

  title: String
  description: String
}

structure UpdateCardColumnOutput {

  column: CardColumn
}

/// Move a column to a slot within its card table. target_id is the card table's own id (the same as cardTableId), not a column; position is the 1-based slot among the columns, not counting Triage, Not Now or Done.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/card_tables/{cardTableId}/moves.json", code: 204)
operation MoveCardColumn {
  input: MoveCardColumnInput
  output: MoveCardColumnOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure MoveCardColumnInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardTableId: CardTableId

  /// The column to move.
  @required
  source_id: CardColumnId

  /// The card table the column moves within: the same id as `cardTableId`.
  /// Basecamp refuses any other destination, a column included, with 422.
  @required
  target_id: CardTableId

  /// 1-based slot among the card table's columns, not counting Triage,
  /// Not Now or Done. 1 puts the column first; a slot past the last puts it
  /// last. Default: 1.
  position: Integer
}

structure MoveCardColumnOutput {}

/// Set the color of a column
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/buckets/{bucketId}/card_tables/columns/{columnId}/color.json")
operation SetCardColumnColor {
  input: SetCardColumnColorInput
  output: SetCardColumnColorOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure SetCardColumnColorInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  columnId: CardColumnId

  @required
  @documentation("Valid colors: white, red, orange, yellow, green, blue, aqua, purple, gray, pink, brown")
  color: String
}

structure SetCardColumnColorOutput {

  column: CardColumn
}

/// Enable on-hold section in a column
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/card_tables/columns/{columnId}/on_hold.json")
operation EnableCardColumnOnHold {
  input: EnableCardColumnOnHoldInput
  output: EnableCardColumnOnHoldOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure EnableCardColumnOnHoldInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  columnId: CardColumnId
}

structure EnableCardColumnOnHoldOutput {

  column: CardColumn
}

/// Disable on-hold section in a column
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/buckets/{bucketId}/card_tables/columns/{columnId}/on_hold.json")
operation DisableCardColumnOnHold {
  input: DisableCardColumnOnHoldInput
  output: DisableCardColumnOnHoldOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DisableCardColumnOnHoldInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  columnId: CardColumnId
}

structure DisableCardColumnOnHoldOutput {

  column: CardColumn
}

/// Subscribe to a card column (watch for changes)
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/card_tables/lists/{columnId}/subscription.json", code: 204)
operation SubscribeToCardColumn {
  input: SubscribeToCardColumnInput
  output: SubscribeToCardColumnOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure SubscribeToCardColumnInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  columnId: CardColumnId
}

structure SubscribeToCardColumnOutput {}

/// Unsubscribe from a card column (stop watching for changes)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/card_tables/lists/{columnId}/subscription.json", code: 204)
operation UnsubscribeFromCardColumn {
  input: UnsubscribeFromCardColumnInput
  output: UnsubscribeFromCardColumnOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UnsubscribeFromCardColumnInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  columnId: CardColumnId
}

structure UnsubscribeFromCardColumnOutput {}

// ===== CardStep Operations =====

/// Get a step by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/card_tables/steps/{stepId}")
@basecampResourceRoute(kind: "CardStep", paths: ["buckets/{bucketId}/card_tables/steps/{stepId}"])
operation GetCardStep {
  input: GetCardStepInput
  output: GetCardStepOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetCardStepInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  stepId: CardStepId
}

structure GetCardStepOutput {
  step: Subtask
}

/// Create a step on a card
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/card_tables/cards/{cardId}/steps.json", code: 201)
operation CreateCardStep {
  input: CreateCardStepInput
  output: CreateCardStepOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateCardStepInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardId: CardId

  @required
  title: String

  due_on: ISO8601Date
  assignee_ids: PersonIdList
}

structure CreateCardStepOutput {

  step: Subtask
}

/// Update an existing step
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/card_tables/steps/{stepId}")
operation UpdateCardStep {
  input: UpdateCardStepInput
  output: UpdateCardStepOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateCardStepInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  stepId: CardStepId

  title: String
  @basecampClearable
  due_on: ISO8601Date
  assignee_ids: PersonIdList
}

structure UpdateCardStepOutput {

  step: Subtask
}

/// Set card step completion status (PUT with completion: "on" to complete, "" to uncomplete)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/card_tables/steps/{stepId}/completions.json")
operation SetCardStepCompletion {
  input: SetCardStepCompletionInput
  output: SetCardStepCompletionOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure SetCardStepCompletionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  stepId: CardStepId

  /// Set to "on" to complete the step, "" (empty) to uncomplete
  @required
  completion: String
}

structure SetCardStepCompletionOutput {

  step: Subtask
}

/// Reposition a step within a card
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/card_tables/cards/{cardId}/positions.json")
operation RepositionCardStep {
  input: RepositionCardStepInput
  output: RepositionCardStepOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure RepositionCardStepInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  cardId: CardId

  @required
  source_id: CardStepId

  /// The 1-based position to move it to (1 = top), the same `reposition_to`
  /// a to-do uses. bc3's doc said "Zero indexed" until BC3 #12659 corrected
  /// it; the server never was.
  @required
  position: Integer
}

structure RepositionCardStepOutput {}

// Note: Use TrashRecording to delete card steps

// ===== Wormhole Operations =====

/// Add a wormhole to a card table: a standing shortcut that sends cards to a column on another card table, usually in another project.
///
/// A wormhole's id is a valid `column_id` for MoveCard, teleporting the card to
/// its destination column. It is not needed for a one-off move: MoveCard goes to
/// any column in the card's project directly, and MoveRecording moves a card to
/// another project's card table. Create one only when the card table should keep
/// that shortcut. A card table holds at most four wormholes.
/// `destinationRecordingId` is the id of a column on another accessible card table.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/card_tables/{cardTableId}/wormholes.json", code: 201)
operation CreateWormhole {
  input: CreateWormholeInput
  output: CreateWormholeOutput
  errors: [ValidationError, NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateWormholeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  cardTableId: CardTableId

  /// Id of the destination column (on another accessible card table) to link to.
  @required
  destination_recording_id: CardColumnId
}

structure CreateWormholeOutput {

  wormhole: Wormhole
}

/// Point a card table's wormhole, its shortcut for sending cards to another card table, at a different destination column
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/buckets/{bucketId}/card_tables/wormholes/{wormholeId}")
operation UpdateWormhole {
  input: UpdateWormholeInput
  output: UpdateWormholeOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateWormholeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  wormholeId: WormholeId

  /// Id of the new destination column (on another accessible card table).
  @required
  destination_recording_id: CardColumnId
}

structure UpdateWormholeOutput {

  wormhole: Wormhole
}

/// Permanently delete a card table's wormhole, the shortcut that sends cards to another card table.
///
/// It does not go to the trash and cannot be restored.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/buckets/{bucketId}/card_tables/wormholes/{wormholeId}", code: 204)
operation DeleteWormhole {
  input: DeleteWormholeInput
  output: DeleteWormholeOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DeleteWormholeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  wormholeId: WormholeId
}

structure DeleteWormholeOutput {}

// ===== CardTable Shapes =====

long CardTableId
long CardId
long CardColumnId
long CardStepId
long WormholeId

structure CardTable {
  @required
  id: CardTableId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String

  /// Position on the project dock. Absent on a card table template, which the
  /// library orders by title instead.
  position: Integer

  /// Containing recording. The mirror of `position`: present on a card table
  /// template, absent on one sitting directly on a project dock.
  parent: RecordingParent

  /// Public sharing URL. Absent for callers who may not share publicly, so the
  /// same card table can carry it for one person and not another.
  public_link_url: String
  @required
  bucket: TodoBucket
  @required
  creator: Person
  subscribers: PersonList
  lists: CardColumnList

  /// The card table's wormholes: shortcuts for sending cards to other card
  /// tables, usually in other projects. Only wormholes whose destination the
  /// requester can reach are listed; the rest are omitted, not shown unlinked.
  /// Not needed to move a card within its project; MoveCard reaches any column
  /// there directly.
  wormholes: WormholeList

  /// What the current user can do from this recording's menu in Basecamp
  /// (BC3 #14599). Emitted only by the endpoints whose view asks for it
  /// (`permissions: true`), such as this resource's own read. Absent
  /// elsewhere, so absence means "not reported", not "no".
  /// These answer for the user only, not for the recording's `status`.
  can_move: Boolean
  /// See `can_move`.
  can_share_publicly: Boolean

  /// Columns archived in the card table (BC3 #14599).
  archived_columns_count: Integer

  /// Names the card table's live update stream, for Basecamp's own apps: they
  /// subscribe to `Turbo::StreamsChannel` with it, and get the card table again
  /// on each change. No other client may subscribe; use webhooks instead.
  /// Only `GetCardTable` answers it.
  signed_stream_name: String
}

list CardColumnList {
  member: CardColumn
}

list WormholeList {
  member: Wormhole
}

/// A wormhole is a standing shortcut from this card table to a column on another
/// card table, usually in another project, and the only way to move a card across
/// projects. It carries the full recording representation
/// plus the destination-linkage fields. The wormhole's own `url`/`app_url`/`parent`
/// point at the *source* board; `destination_url` is the only field identifying
/// the destination column.
structure Wormhole {
  @required
  id: WormholeId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  /// Wormhole color; always emitted on the wire (`json.color recording.color`),
  /// `null` when unset. Like destination_url, `@required` models the presence and
  /// the nullability is layered on in the OpenAPI (smithy-build.json jsonAdd ->
  /// type: ["string","null"]). Go types it *string because the value is nullable,
  /// not because it is optional — the field is @required and carries no omitempty.
  @required
  color: String
  /// True only while the destination column, its board, and its bucket are all
  /// active; false once the destination is unlinked. Always emitted.
  @required
  linked: Boolean
  /// URL of the destination column; always present on the wire, `null` for an
  /// unlinked wormhole. `@required` models the presence; the nullability of the
  /// value is layered on in the OpenAPI (smithy-build.json jsonAdd -> type:
  /// ["string","null"]) since Smithy has no native
  /// required-and-nullable — exactly the SearchType.key treatment. SDKs model it
  /// as required-but-nullable (`string | null`, not `string | null | undefined`).
  @required
  destination_url: String
}

structure CardColumn {
  @required
  id: CardColumnId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  position: Integer
  color: String
  description: String
  cards_count: Integer
  @deprecated(message: "Never sent by Basecamp for a card column; read comment_count instead", since: "2026-12")
  comments_count: Integer
  cards_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  subscribers: PersonList
  on_hold: CardColumnOnHold

  /// Cards archived in the column, on hold included (BC3 #14599).
  archived_cards_count: Integer

  /// What the current user can do from this recording's menu in Basecamp
  /// (BC3 #14599). Emitted only by the endpoints whose view asks for it
  /// (`permissions: true`), such as this resource's own read. Absent
  /// elsewhere, so absence means "not reported", not "no".
  /// These answer for the user only, not for the recording's `status`.
  /// Only a column of type `Kanban::Column` carries these two; the triage,
  /// Not now and Done lists have neither.
  can_move: Boolean
  /// See `can_move`.
  can_archive_or_trash: Boolean

  /// How many comments the column has. The list partial renders the envelope
  /// without its comment keys, so a column has no `comments_count`.
  comment_count: Integer
}

structure CardColumnOnHold {
  @required
  id: RecordingId
  @required
  status: RecordingStatus
  @required
  inherits_status: Boolean
  @required
  title: String
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  cards_count: Integer
  @required
  cards_url: String
}

list CardList {
  member: Card
}

structure Card {
  @required
  id: CardId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  position: Integer
  content: String
  description: String
  @required
  description_attachments: RichTextAttachmentList
  due_on: ISO8601Date
  completed: Boolean
  /// Who completed the recording and when. Present only on a completed
  /// recording; absent, not null, otherwise.
  completion: RecordingCompletion
  @deprecated(message: "Never sent by Basecamp; read completion.created_at instead", since: "2026-10")
  completed_at: ISO8601Timestamp
  comments_count: Integer
  comments_url: String
  completion_url: String
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  // The OpenAPI conversion drops this message from a $ref member, so
  // smithy-build.json restores it with jsonAdd for every SDK's deprecation.
  @deprecated(message: "Never sent by Basecamp; read completion.creator instead", since: "2026-10")
  completer: Person
  assignees: PersonList
  completion_subscribers: PersonList
  /// The first 100 subtasks, embedded read-only. A card with more than 100
  /// reports the total in `subtasks_count`; fetch the rest from `subtasks_url`.
  steps: SubtaskList
  boosts_count: Integer
  boosts_url: String

  /// Subtask accounting (BC3 #12659). `subtasks_count` is the real total,
  /// `subtasks_completed_count` how many are done, and `subtasks_url` the
  /// paginated listing of all of them (`ListSubtasks`).
  subtasks_count: Integer
  subtasks_completed_count: Integer
  subtasks_url: String

  /// Comment count of the card: the singular branch-partial key that
  /// kanban/cards/_card.json.jbuilder emits beside the envelope's plural
  /// `comments_count`. The same pair a gauge needle carries.
  comment_count: Integer
}

list SubtaskList {
  member: Subtask
}

// A subtask: a checklist item under a to-do or a card. Kanban card steps are
// subtasks too; the CardSteps operations address the same records through the
// legacy card-scoped `/card_tables/steps` routes. The wire `type` stays
// `"Kanban::Step"` permanently (BC3 #12544, #12639).
//
// This shape was named `CardStep` until the Step-to-Subtask rename.
// `openapi.json` keeps a deprecated `CardStep` component that is a `$ref` to
// this one (smithy-build.json `jsonAdd`), and every SDK emits `CardStep` as a
// deprecated alias of `Subtask`, so existing callers keep compiling. These are
// line comments, not `///` docs, on purpose: a doc here would be copied onto
// every `*ResponseContent` alias of the shape.
structure Subtask {
  @required
  id: CardStepId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  position: Integer
  due_on: ISO8601Date
  completed: Boolean
  /// Who completed the recording and when. Present only on a completed
  /// recording; absent, not null, otherwise.
  completion: RecordingCompletion
  @deprecated(message: "Never sent by Basecamp; read completion.created_at instead", since: "2026-10")
  completed_at: ISO8601Timestamp
  @required
  parent: RecordingParent
  @required
  bucket: TodoBucket
  @required
  creator: Person
  // The OpenAPI conversion drops this message from a $ref member, so
  // smithy-build.json restores it with jsonAdd for every SDK's deprecation.
  @deprecated(message: "Never sent by Basecamp; read completion.creator instead", since: "2026-10")
  completer: Person
  assignees: PersonList
  @basecampLink(kind: "SubtaskCompletion")
  completion_url: String
}

// =============================================================================
// BATCH 6: People, Subscriptions (People & Access)
// =============================================================================

// ===== People Operations =====

/// List all people visible to the current user
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/people.json")
operation ListPeople {
  input: ListPeopleInput
  output: ListPeopleOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListPeopleInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListPeopleOutput {

  people: PersonList
}

/// Get a person by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/people/{personId}")
@basecampResourceRoute(kind: "Person")
operation GetPerson {
  input: GetPersonInput
  output: GetPersonOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetPersonInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  personId: PersonId
}

structure GetPersonOutput {

  person: Person
}

/// Get the current authenticated user's profile
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/profile.json")
@basecampResourceRoute(kind: "MyProfile")
operation GetMyProfile {
  input: GetMyProfileInput
  output: GetMyProfileOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMyProfileInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetMyProfileOutput {

  person: Person
}

/// Update the current authenticated user's profile (returns 204 No Content)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/my/profile.json", code: 204)
operation UpdateMyProfile {
  input: UpdateMyProfileInput
  output: UpdateMyProfileOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateMyProfileInput {
  @required
  @httpLabel
  accountId: AccountId

  name: PersonName

  /// The person's login address. A Basecamp API token (`bc_at_…`) can't change
  /// it: a different address is refused with 403 and nothing is saved. Change it
  /// in Basecamp on the web.
  email_address: EmailAddress

  title: PersonTitle
  bio: PersonBio
  location: PersonLocation
  time_zone_name: String
  first_week_day: FirstWeekDay
  time_format: String
}

enum FirstWeekDay {
  SUNDAY = "Sunday"
  MONDAY = "Monday"
  TUESDAY = "Tuesday"
  WEDNESDAY = "Wednesday"
  THURSDAY = "Thursday"
  FRIDAY = "Friday"
  SATURDAY = "Saturday"
}

structure UpdateMyProfileOutput {}

/// Upload or replace the caller's own avatar (returns 204 No Content).
/// Works for a person or an agent.
/// Accepted formats: PNG, JPEG, GIF, WebP, AVIF, HEIF, HEIC.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampMultipart(field: "avatar")
@http(method: "PUT", uri: "/{accountId}/my/avatar.json", code: 204)
operation UpdateMyAvatar {
  input: UpdateMyAvatarInput
  output: UpdateMyAvatarOutput
  errors: [ValidationError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure UpdateMyAvatarInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpPayload
  data: Blob
}

structure UpdateMyAvatarOutput {}

/// Remove the caller's own avatar, leaving their initials (returns 204 No Content).
/// Works for a person or an agent.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/my/avatar.json", code: 204)
operation DeleteMyAvatar {
  input: DeleteMyAvatarInput
  output: DeleteMyAvatarOutput
  errors: [ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure DeleteMyAvatarInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure DeleteMyAvatarOutput {}

/// List all active people on a project
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/projects/{projectId}/people.json")
operation ListProjectPeople {
  input: ListProjectPeopleInput
  output: ListProjectPeopleOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListProjectPeopleInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListProjectPeopleOutput {

  people: PersonList
}

/// List the people, and optionally the groups, who can be mentioned or assigned
/// work on a project: the list behind Basecamp's mention and assignee pickers.
/// One unpaginated array, people first.
///
/// On a project open to everyone, or to all employees, it includes the people
/// who could join and haven't yet, which ListProjectPeople leaves out. Agents
/// are listed only once they're on the project. The list is for the project
/// as a whole, not one item in it: for an item clients can't see, ask for
/// `people_scope=team_users`.
///
/// Entries are PingAutocompletable, as ListPingAutocompletables renders them,
/// with `type` `person` or `group` only: no `circle` entries and no `rank`. A
/// group's `value` is the comma-joined ids of its people in this list, and its
/// `name` ends in their count.
///
/// Answers `404 Not Found` when the current user can't see the project, and
/// `403 Forbidden` for an account owner not yet on an invite-only project.
/// Reading the list joins the current user to a project open to them that they
/// haven't joined, as reading the project does.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/autocompletables/buckets/{projectId}/people.json")
operation ListProjectAutocompletables {
  input: ListProjectAutocompletablesInput
  output: ListProjectAutocompletablesOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListProjectAutocompletablesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  // BC3 compares each boolean to the string "true": anything else, omitted
  // included, is false.

  /// `users` for everyone, clients included, or `team_users` to leave out
  /// clients. Omitted or unrecognized, `users`.
  @httpQuery("people_scope")
  people_scope: String

  /// Follow the people with the account's groups that have someone among them.
  @httpQuery("include_groups")
  include_groups: Boolean

  /// Leave out agents.
  @httpQuery("exclude_agents")
  exclude_agents: Boolean

  /// Picking people to mention: a project template, where mentions aren't
  /// allowed, answers an empty list.
  @httpQuery("mentionable")
  mentionable: Boolean
}

structure ListProjectAutocompletablesOutput {
  autocompletables: PingAutocompletableList
}

/// List all account users who can be pinged
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/circles/people.json")
operation ListPingablePeople {
  input: ListPingablePeopleInput
  output: ListPingablePeopleOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListPingablePeopleInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListPingablePeopleOutput {

  people: PersonList
}

/// Update project access (grant/revoke/create people)
///
/// Grants team members and agents only. A client, in `grant` or by address in
/// `create`, is skipped without an error and appears in neither `granted` nor
/// `revoked`. Add clients with UpdateProjectClientAccess.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}/people/users.json")
operation UpdateProjectAccess {
  input: UpdateProjectAccessInput
  output: UpdateProjectAccessOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateProjectAccessInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  grant: PersonIdList
  revoke: PersonIdList
  create: CreatePersonRequestList
}

list CreatePersonRequestList {
  member: CreatePersonRequest
}

structure CreatePersonRequest {
  @required
  name: PersonName

  @required
  email_address: EmailAddress

  title: PersonTitle
  company_name: CompanyName
}

structure UpdateProjectAccessOutput {

  result: ProjectAccessResult
}

structure ProjectAccessResult {
  granted: PersonList
  revoked: PersonList
}

/// Update project client access (grant/revoke/create client users)
///
/// The client-side counterpart to UpdateProjectAccess: `grant` adds existing
/// client users by id, `revoke` removes client users, and `create` invites
/// brand-new clients by email (`name` optional, defaulting to the address).
/// Only client users are eligible — a `grant` id belonging to a team member is
/// rejected (omitted from `granted`) rather than cross-graded, and `revoke` never removes a team
/// member. The response mirrors UpdateProjectAccess: `granted` and `revoked`
/// people, each with `client: true`.
///
/// Requires clients to be enabled on the project (EnableProjectClients);
/// otherwise 403. Invitations are all-or-nothing: an invalid `create` row
/// (including one with no email address) answers 422 with the rejected
/// addresses and nobody is invited; new addresses that would exceed the
/// account's user limit answer 429 and nobody is invited. Addresses already on
/// the account take no seat and a repeated address counts once.
///
/// The seat-limit 429 is a verdict, not throttling: it carries no Retry-After
/// and re-asking cannot change the answer, so this operation declares
/// `retryOn: [503]` and a 429 surfaces on the first attempt (status-mapped to
/// `rate_limit`, since the wire status is the only signal). Every other
/// operation but CreateEmbed retries on 429.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}/people/client_users.json")
operation UpdateProjectClientAccess {
  input: UpdateProjectClientAccessInput
  output: UpdateProjectClientAccessOutput
  errors: [NotFoundError, ClientInvitationValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateProjectClientAccessInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  /// Existing client people IDs to add to the project.
  grant: PersonIdList
  /// Client people IDs to remove from the project.
  revoke: PersonIdList
  /// New clients to invite by email.
  create: CreateClientRequestList
}

list CreateClientRequestList {
  member: CreateClientRequest
}

/// A new client to invite. Unlike CreatePersonRequest, only the address is
/// required: bc3 defaults `name` to the email address when omitted.
structure CreateClientRequest {
  @required
  email_address: EmailAddress

  name: PersonName
  title: PersonTitle
  company_name: CompanyName
}

structure UpdateProjectClientAccessOutput {

  result: ProjectAccessResult
}

/// 422 whose body lists the rejected client invitations
/// ({"errors": [{"email_address": "...", "messages": [...]}]}) — the per-row
/// rendering of UpdateProjectClientAccess. The whole batch is rejected, so
/// nobody named in a 422 was invited.
@error("client")
@httpError(422)
structure ClientInvitationValidationError {
  /// Single member so the OpenAPI unwrap resolves to ClientInvitationErrors —
  /// the {"errors": [...]} wire shape (the FieldValidationError treatment).
  @required
  invitation_errors: ClientInvitationErrors
}

/// The per-row 422 body: {"errors": [{"email_address": ..., "messages": [...]}]}.
structure ClientInvitationErrors {
  @required
  errors: ClientInvitationErrorList
}

list ClientInvitationErrorList {
  member: ClientInvitationError
}

/// One rejected `create` row: the address as submitted and the validation
/// messages for it. Always emitted; `null` when the row carried no address (the
/// row is still rejected, with a "can't be blank" message). `@required` models
/// the presence and the nullability is layered on in the OpenAPI
/// (smithy-build.json jsonAdd -> type: ["string","null"]), the Wormhole.color
/// treatment.
structure ClientInvitationError {
  @required
  email_address: String

  @required
  messages: StringList
}

/// Enable clients on a project so client users can be added to it
///
/// A deliberate step separate from adding clients: it turns on the project's
/// client-facing surface and applies the default client visibility (the
/// timeline and most docked tools become client-visible; the card table,
/// Campfire, and Doors stay private). UpdateProjectClientAccess never enables
/// clients implicitly — enable first, then add. 403 unless the project can have
/// clients (the account supports clients and the project is a standard
/// project). Naturally idempotent: enabling an enabled project re-answers
/// `{"clients_enabled": true}`.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/projects/{projectId}/client_enablement.json")
operation EnableProjectClients {
  input: EnableProjectClientsInput
  output: EnableProjectClientsOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure EnableProjectClientsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure EnableProjectClientsOutput {

  enablement: ProjectClientEnablement
}

/// Disable clients on a project
///
/// 403 while the project still has any client users — revoke them first with
/// UpdateProjectClientAccess. Naturally idempotent: disabling a project with
/// clients already off re-answers `{"clients_enabled": false}`.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/projects/{projectId}/client_enablement.json")
operation DisableProjectClients {
  input: DisableProjectClientsInput
  output: DisableProjectClientsOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DisableProjectClientsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId
}

structure DisableProjectClientsOutput {

  enablement: ProjectClientEnablement
}

/// The project's client-enablement state after a toggle.
structure ProjectClientEnablement {
  @required
  clients_enabled: Boolean
}

// ===== Subscription Operations =====

/// Get subscription information for a recording.
/// `count` is everyone who is subscribed; `subscribers` holds up to 50 of
/// them, and `page` reads the rest.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampLinkAction(kind: "Subscription", pathSuffix: "subscription")
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/subscription.json")
@basecampResourceRoute(kind: "Subscription", paths: ["buckets/{bucketId}/recordings/{recordingId}/subscription"], queryFilters: true)
operation GetSubscription {
  input: GetSubscriptionInput
  output: GetSubscriptionOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetSubscriptionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// Which page of `subscribers` to read, 50 to a page. Defaults to 1. A page
  /// past the last one has none.
  @httpQuery("page")
  page: Integer
}

structure GetSubscriptionOutput {

  subscription: Subscription
}

/// Subscribe the current user to a recording
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Subscription", pathSuffix: "subscription")
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/subscription.json")
operation Subscribe {
  input: SubscribeInput
  output: SubscribeOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure SubscribeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure SubscribeOutput {

  subscription: Subscription
}

/// Unsubscribe the current user from a recording
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Subscription", pathSuffix: "subscription")
@http(method: "DELETE", uri: "/{accountId}/recordings/{recordingId}/subscription.json", code: 204)
operation Unsubscribe {
  input: UnsubscribeInput
  output: UnsubscribeOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UnsubscribeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure UnsubscribeOutput {}

/// Update subscriptions by adding or removing specific users
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Subscription", pathSuffix: "subscription")
@http(method: "PUT", uri: "/{accountId}/recordings/{recordingId}/subscription.json")
operation UpdateSubscription {
  input: UpdateSubscriptionInput
  output: UpdateSubscriptionOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateSubscriptionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  subscriptions: PersonIdList
  unsubscriptions: PersonIdList
}

structure UpdateSubscriptionOutput {

  subscription: Subscription
}

// ===== Subscription Shapes =====

structure Subscription {
  @required
  subscribed: Boolean
  @required
  count: Integer
  /// This subscription resource's own URL, the same link a recording's
  /// `subscription_url` carries.
  @required
  @basecampLink(kind: "Subscription")
  url: String
  subscribers: PersonList
}

// =============================================================================
// BATCH 7 - Client Features (ClientApprovals, ClientCorrespondences, ClientReplies)
// =============================================================================

// ===== Client Approval Operations =====

/// List all client approvals in a project
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/client/approvals.json")
operation ListClientApprovals {
  input: ListClientApprovalsInput
  output: ListClientApprovalsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListClientApprovalsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @httpQuery("sort")
  sort: RecordingSortField

  @httpQuery("direction")
  direction: SortDirection

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListClientApprovalsOutput {

  approvals: ClientApprovalList
}

/// Get a single client approval by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/client/approvals/{approvalId}")
@basecampResourceRoute(kind: "ClientApproval", paths: ["buckets/{bucketId}/client/approvals/{approvalId}"])
operation GetClientApproval {
  input: GetClientApprovalInput
  output: GetClientApprovalOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetClientApprovalInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  approvalId: ClientApprovalId
}

structure GetClientApprovalOutput {

  approval: ClientApproval
}

// ===== Client Correspondence Operations =====

/// List all client correspondences in a project
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/client/correspondences.json")
operation ListClientCorrespondences {
  input: ListClientCorrespondencesInput
  output: ListClientCorrespondencesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListClientCorrespondencesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @httpQuery("sort")
  sort: RecordingSortField

  @httpQuery("direction")
  direction: SortDirection

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListClientCorrespondencesOutput {

  correspondences: ClientCorrespondenceList
}

/// Get a single client correspondence by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/client/correspondences/{correspondenceId}")
@basecampResourceRoute(kind: "ClientCorrespondence", paths: ["buckets/{bucketId}/client/correspondences/{correspondenceId}"])
operation GetClientCorrespondence {
  input: GetClientCorrespondenceInput
  output: GetClientCorrespondenceOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetClientCorrespondenceInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  correspondenceId: ClientCorrespondenceId
}

structure GetClientCorrespondenceOutput {

  correspondence: ClientCorrespondence
}

// ===== Client Reply Operations =====

/// List all client replies for a recording (correspondence or approval)
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/client/recordings/{recordingId}/replies.json")
operation ListClientReplies {
  input: ListClientRepliesInput
  output: ListClientRepliesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListClientRepliesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  recordingId: RecordingId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListClientRepliesOutput {

  replies: ClientReplyList
}

/// Get a single client reply by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/client/recordings/{recordingId}/replies/{replyId}")
@basecampResourceRoute(kind: "ClientReply")
operation GetClientReply {
  input: GetClientReplyInput
  output: GetClientReplyOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetClientReplyInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  @httpLabel
  replyId: ClientReplyId
}

structure GetClientReplyOutput {

  reply: ClientReply
}

// ===== Client Feature Shapes =====

long ClientApprovalId
long ClientCorrespondenceId
long ClientReplyId

list ClientApprovalList {
  member: ClientApproval
}

structure ClientApproval {
  @required
  id: ClientApprovalId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  @required
  parent: RecordingParent
  @required
  bucket: RecordingBucket
  @required
  creator: Person
  content: String
  @required
  content_attachments: RichTextAttachmentList
  subject: String
  due_on: ISO8601Date
  replies_count: Integer
  replies_url: String
  approval_status: String
  approver: Person
  responses: ClientApprovalResponseList
}

list ClientApprovalResponseList {
  member: ClientApprovalResponse
}

structure ClientApprovalResponse {
  id: Long
  status: RecordingStatus
  visible_to_clients: Boolean
  created_at: ISO8601Timestamp
  updated_at: ISO8601Timestamp
  title: String
  inherits_status: Boolean
  type: String
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  parent: RecordingParent
  bucket: RecordingBucket
  creator: Person
  content: String
  approved: Boolean
}

list ClientCorrespondenceList {
  member: ClientCorrespondence
}

structure ClientCorrespondence {
  @required
  id: ClientCorrespondenceId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  @required
  parent: RecordingParent
  @required
  bucket: RecordingBucket
  @required
  creator: Person
  content: String
  @required
  content_attachments: RichTextAttachmentList
  @required
  subject: String
  replies_count: Integer
  replies_url: String
}

list ClientReplyList {
  member: ClientReply
}

structure ClientReply {
  @required
  id: ClientReplyId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @required
  parent: RecordingParent
  @required
  bucket: RecordingBucket
  @required
  creator: Person
  @required
  content: String
  @required
  content_attachments: RichTextAttachmentList
}

structure RecordingBucket {
  @required
  id: ProjectId
  @required
  name: String
  @required
  type: String

  /// The project's page on the web. Every recording in a current answer has
  /// it. It is absent from an answer cached before Basecamp sent it (December
  /// 27, 2026), from an older server, and from a bucket that only heads a list,
  /// such as a group of to-dos.
  app_url: String
}

// =============================================================================
// BATCH 8 - Automation (Webhooks, Events, Recordings)
// =============================================================================

// ===== Webhook Operations =====

/// List all webhooks for a project
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/webhooks.json")
operation ListWebhooks {
  input: ListWebhooksInput
  output: ListWebhooksOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListWebhooksInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId
}

structure ListWebhooksOutput {

  webhooks: WebhookList
}

/// Get a single webhook by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/webhooks/{webhookId}")
@basecampResourceRoute(kind: "Webhook", paths: ["buckets/{bucketId}/webhooks/{webhookId}"])
operation GetWebhook {
  input: GetWebhookInput
  output: GetWebhookOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetWebhookInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  webhookId: WebhookId
}

structure GetWebhookOutput {

  webhook: Webhook
}

/// Create a new webhook for a project
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/webhooks.json", code: 201)
operation CreateWebhook {
  input: CreateWebhookInput
  output: CreateWebhookOutput
  errors: [BareFieldBadRequestError, WebhookLimitError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateWebhookInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  payload_url: String

  @required
  types: WebhookTypeList

  active: Boolean
}

structure CreateWebhookOutput {

  webhook: Webhook
}

/// Update an existing webhook
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/webhooks/{webhookId}")
operation UpdateWebhook {
  input: UpdateWebhookInput
  output: UpdateWebhookOutput
  errors: [NotFoundError, BareFieldBadRequestError, WebhookLimitError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateWebhookInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  webhookId: WebhookId

  payload_url: String
  types: WebhookTypeList
  active: Boolean
}

structure UpdateWebhookOutput {

  webhook: Webhook
}

/// Delete a webhook
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/webhooks/{webhookId}", code: 204)
operation DeleteWebhook {
  input: DeleteWebhookInput
  output: DeleteWebhookOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteWebhookInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  webhookId: WebhookId
}

structure DeleteWebhookOutput {}

// ===== Event Operations =====

/// List all events for a recording
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/events.json")
operation ListEvents {
  input: ListEventsInput
  output: ListEventsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListEventsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListEventsOutput {

  events: EventList
}

// ===== Backlink Operations =====

/// List the recordings that link to a recording, newest first, up to 20.
///
/// Each is the recording holding the link, with `referenced_at`, `excerpt` and
/// `excerpt_highlight` about the link itself, and `ping_title` when it is in a
/// Ping. Only recordings the current user can see are listed. This endpoint is
/// not paginated.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/backlinks.json")
operation ListBacklinks {
  input: ListBacklinksInput
  output: ListBacklinksOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListBacklinksInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure ListBacklinksOutput {
  recordings: RecordingList
}

// ===== Event Feed Operations =====
//
// The account-wide event feed (bc3 doc/api/sections/event_feed.md): a resumable
// notification feed — not an audit log, not guaranteed delivery — served over a
// catch-up poll lane (PollEvents), an agent-only addressed lane (PollInbox), and
// a live push lane over Action Cable whose tickets CreateStreamTicket mints. The
// SDK's connector over these three operations is SPEC.md §23; the operations
// themselves are ordinary generated wire operations.
//
// PAGINATION IS NOT THE LINK-HEADER WALK. Every 200 body is an envelope whose
// `position` is the durable cursor and whose `next` (present only while the
// current walk has more to serve) is an absolute continuation URL for the same
// operation. The `Link: rel="next"` and `X-Feed-Position` headers merely echo
// those two body members. The two poll lanes therefore declare
// @basecampPagination(style: "cursor") — the mode that says one call answers
// one page and generates no walk at all. They are still NOT wired into the
// Link-following paginator, and declaring the style is what says so on the
// wire contract rather than by omission: flattening pages would swallow the
// per-page `position` that is the only thing a consumer may persist. Follow
// `next` by re-issuing the same operation with the query it carries (a
// `position` plus the canonical filters), and poll again later from `position`
// once `next` is absent. CreateStreamTicket mints one ticket per call and
// pages in no sense, so it carries no pagination trait.
//
// Filters are comma-joined strings, not repeated query members: bc3 accepts the
// comma form and the `key[]=` array form, and a repeated scalar key would be
// collapsed to its last value by Rails. `buckets`/`creators`/`performers`/
// `exclude_performers` take at most 100 ids each; `types` any subset of the
// catalog; raw input over 16 KB is rejected with the filter 400.

/// Poll the account event feed for events after a position (oldest first, strict event-id order, up to 100 per page).
///
/// **Entry.** With neither `since` nor `position` the feed begins at the present
/// (equivalent to `since=now`). `since=<event id>` starts after that id and
/// `since=0` replays all served history back to the feed's epoch; `since` is a
/// signed 64-bit integer written in decimal, or the literal `now`. `position`
/// resumes from a token a previous page issued — signed, opaque, bound to the
/// account and the filter set.
///
/// **Pagination**: cursor style — the body envelope, not the Link header.
/// `position` is the durable cursor (persist it only after processing the
/// page's events); `next` is an absolute continuation URL present only while
/// this walk has more to serve. One call answers one page; no generator emits
/// a walk for the cursor style — see the section note.
///
/// **Errors.** 400 (FeedRequestError) for a malformed position (resume with
/// `since=`) or a malformed filter (fix the filters; a position reset will not
/// help), told apart by its optional `reason` and undifferentiated when `reason`
/// is absent. 409 (FeedFilterMismatchError) when the position was minted for a
/// different filter set. 410 (FeedPositionGoneError) when the position predates
/// the feed's epoch; its `resume` re-enters at the epoch.
@readonly
@basecampPagination(style: "cursor", key: "events", maxPageSize: 100)
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/events.json")
operation PollEvents {
  input: PollEventsInput
  output: PollEventsOutput
  errors: [FeedRequestError, FeedFilterMismatchError, FeedPositionGoneError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure PollEventsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Entry point: a decimal event id (start after it; `0` replays served
  /// history back to the epoch), or the literal `now` (skip history). Mutually
  /// exclusive with `position` in practice; omit both to enter at the present.
  @httpQuery("since")
  since: String

  /// Resume token from a previous page's `position`. Opaque and signed; never
  /// constructed or parsed client-side.
  @httpQuery("position")
  position: String

  /// Comma-separated event types from the catalog (e.g. `message.created,comment.created`).
  @httpQuery("types")
  types: String

  /// Comma-separated bucket (project) ids, at most 100.
  @httpQuery("buckets")
  buckets: String

  /// Comma-separated creator person ids, at most 100.
  @httpQuery("creators")
  creators: String

  /// Comma-separated effective-performer ids (the agent on a delegated action,
  /// else the creator), at most 100. The literal `self` means the request's own
  /// effective actor and is resolved server-side before filtering.
  @httpQuery("performers")
  performers: String

  /// Comma-separated effective-performer ids to exclude, at most 100; `self`
  /// as on `performers`. `exclude_performers=self` is the loop guard for an
  /// agent that acts on what it hears.
  @httpQuery("exclude_performers")
  exclude_performers: String

  /// Comma-separated actor kinds: `agent`, `person`, or both. A filter, not a
  /// default — agent activity is real account activity.
  @httpQuery("actor_types")
  actor_types: String
}

/// The poll envelope. Every 200 carries `events` and `position`; `next` only
/// while the walk continues.
structure PollEventsOutput {
  /// Up to 100 events, oldest first, strict event-id order. A page may be empty
  /// while the walk crosses history the filters exclude — keep following `next`.
  @required
  events: FeedEventList

  /// Durable position token for resuming later. Persist only after the page's
  /// events have been processed.
  @required
  position: String

  /// Absolute continuation URL, present only while the current walk has more
  /// to serve; absent means the walk reached its (frozen) head — poll again
  /// later from `position`.
  next: String
}

list FeedEventList {
  member: FeedEvent
}

/// One feed row: a thin pointer, not resource state. Refetch the referenced
/// recording through the canonical resource APIs before acting on it. The same
/// shape rides the inbox (`InboxItem.event`) and, with two transport-only
/// extras, the live stream.
structure FeedEvent {
  /// Feed-global event id; the poll lane serves ids in strict ascending order.
  @required
  id: EventId

  /// Event kind (e.g. `message_created`).
  @required
  kind: String

  /// The action that produced the event (e.g. `created`).
  @required
  action: String

  /// Cataloged event type (e.g. `message.created`). Only cataloged types are served.
  @required
  event_type: String

  /// The bucket (project or circle) the recording lives in.
  @required
  bucket_id: Long

  /// The person the action is attributed to.
  @required
  creator_id: PersonId

  /// The agent that carried out a delegated action; `null` on the wire when the
  /// action was performed directly. The effective performer — used by the
  /// `performers`/`exclude_performers` filters — is this when present, else
  /// `creator_id`.
  performed_by_id: PersonId

  /// The recording the event references.
  @required
  recording_id: RecordingId

  @required
  created_at: ISO8601Timestamp

  /// Type-specific details, carried verbatim as a JSON document — present only
  /// for the types that publish one, absent (not empty) for every other type.
  /// `boost.created` publishes `boost_id`, plus `boosted_event_id` and
  /// `boosted_event_type`, both `null` for a boost on the recording itself
  /// (`boosted_event_type` also `null` when the boosted event's kind is not
  /// cataloged); `card.moved` publishes `column_id` and `previous_column_id`,
  /// the containing columns (going on hold within a column reports the same
  /// column twice). Verbatim on purpose: the connector's push lane delivers
  /// the same object, and a typed projection would drop explicit nulls and
  /// any member a newly cataloged type adds, making the two lanes disagree.
  /// Go carries it as `json.RawMessage`; TypeScript `unknown`; Python `Any`;
  /// Ruby a Hash; Kotlin `JsonElement`; Rust `serde_json::Value`; Swift the
  /// SDK's `JSONValue` (numbers as `Double`).
  details: smithy.api#Document
}

/// Poll the authenticated agent's inbox for the items that addressed it (oldest first, strict item-id order); people receive 403.
///
/// The inbox is the low-noise "someone addressed you" lane as its own resource
/// rather than a filter over the account feed. **Agents only for now**: any
/// other principal receives 403.
///
/// An item is a first-class delivery with its own identity: one event can
/// address the same principal for several reasons, and each reason is its own
/// item. Deduplicate by `addressing_id`, never by event id. Items are never
/// self-addressed, are kept for 30 days, and are dropped at read time when the
/// event is no longer readable.
///
/// **Entry**: `since=0` replays the earliest retained items, `since=now` enters
/// at the present, `position` resumes. Inbox positions are bound to the
/// account, the principal, and the filter set, and are never interchangeable
/// with feed positions.
///
/// **Pagination**: cursor style, exactly as PollEvents — the body envelope
/// (`items`, `position`, `next`), not the Link header and not the generic
/// paginator. Up to 100 items per page.
///
/// **Errors** follow PollEvents (FeedRequestError 400, FeedFilterMismatchError
/// 409), except that 403 carries no body — the agent guard's bare
/// `head :forbidden` (BareForbiddenError) — and that the 410 is the inbox's own
/// InboxPositionGoneError: the position fell behind the retention window, there
/// is no epoch, and `resume` re-enters at `since=0`, the earliest retained item
/// — not the feed's recovery, and not interchangeable with it.
@readonly
@basecampPagination(style: "cursor", key: "items", maxPageSize: 100)
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/inbox.json")
operation PollInbox {
  input: PollInboxInput
  output: PollInboxOutput
  errors: [FeedRequestError, FeedFilterMismatchError, InboxPositionGoneError, UnauthorizedError, BareForbiddenError, RateLimitError, InternalServerError]
}

structure PollInboxInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Entry point: `0` (earliest retained), `now` (present), or a decimal item
  /// id to start after.
  @httpQuery("since")
  since: String

  /// Resume token from a previous inbox page's `position`.
  @httpQuery("position")
  position: String

  /// Comma-separated addressing reasons: `mentioned`, `assigned`, `subscribed`,
  /// `watched`, `pinged`, `boosted`.
  @httpQuery("reasons")
  reasons: String

  /// Comma-separated event types, as a narrowing filter.
  @httpQuery("types")
  types: String

  /// Comma-separated bucket ids, as a narrowing filter (at most 100).
  @httpQuery("buckets")
  buckets: String
}

/// The inbox envelope: `items` and `position` on every 200, `next` while the
/// walk continues.
structure PollInboxOutput {
  @required
  items: InboxItemList

  /// Durable inbox position. Persist only after the page's items have been
  /// processed.
  @required
  position: String

  /// Absolute continuation URL, present only while the walk has more to serve.
  next: String
}

list InboxItemList {
  member: InboxItem
}

/// One addressed delivery. `addressing_id` is the item's own identity — the
/// dedupe key — since one event can address the same principal for several
/// reasons.
structure InboxItem {
  @required
  addressing_id: Long

  /// Why the principal was addressed: `mentioned`, `assigned`, `subscribed`,
  /// `watched`, `pinged`, or `boosted`.
  @required
  reason: String

  @required
  addressed_at: ISO8601Timestamp

  /// The addressing event, in the feed's shape.
  @required
  event: FeedEvent
}

/// Mint a short-lived stream ticket and the exact WebSocket URL to open a live event stream with.
///
/// The ticket is signed and lives about two minutes; the response's `url` is
/// the one to connect to. Connect to `url` verbatim — never assemble the WebSocket URL (scheme, host,
/// path, account prefix) client-side; the topology is the server's to change.
/// Mint a fresh ticket for every connection attempt: tickets expire and are not
/// refreshed by an open socket. The mint is a stateless signed capability with
/// no server-side consumption, so a replayed POST is harmless and the operation
/// is marked idempotent (safe to retry) — deliberately not a claim that two
/// mints return the same ticket. The ticket is a replayable bearer credential
/// within its window; `ticket` and `url` are marked sensitive (see StreamTicket).
///
/// Serves agent principals as well as people: an agent's client-credentials
/// token can mint tickets for its own live stream. A ticket minted on a
/// delegated request carries its agent, so `self` on the socket it opens
/// resolves to that agent.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/events/stream_ticket.json")
operation CreateStreamTicket {
  input: CreateStreamTicketInput
  output: CreateStreamTicketOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateStreamTicketInput {
  @required
  @httpLabel
  accountId: AccountId
}

/// A minted stream ticket. `url` already carries the ticket in its query
/// string; connect to it verbatim.
structure CreateStreamTicketOutput {
  /// The signed ticket — an opaque bearer credential, never parsed or logged.
  @required
  @basecampSensitive(category: "credential", redact: true, bearer: true)
  ticket: StreamTicket

  /// Ticket lifetime in seconds (about 120). Server-owned: expiry is arbitrated
  /// by the server, so mint fresh per connection rather than scheduling on it.
  @required
  expires_in: Integer

  /// The exact WebSocket URL to connect to, ticket included. Sensitive because
  /// it embeds the ticket.
  @required
  @basecampSensitive(category: "credential", redact: true, bearer: true)
  url: StreamTicketUrl
}

// ===== Recording Operations =====

/// List recordings of a given type across projects
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/projects/recordings.json")
operation ListRecordings {
  input: ListRecordingsInput
  output: ListRecordingsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListRecordingsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpQuery("type")
  type: RecordingTypeFilter

  @httpQuery("bucket")
  bucket: String

  @httpQuery("status")
  status: RecordingStatusFilter

  @httpQuery("sort")
  sort: RecordingSortField

  @httpQuery("direction")
  direction: SortDirection

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListRecordingsOutput {

  recordings: RecordingList
}

/// Get any recording by its id, without knowing its type.
///
/// Returns the recording's own JSON, as its type-specific read would, plus
/// `bookmark_url` and `subscription_url`. `type` names the kind of recording,
/// so a caller holding only an id can follow up with the type-specific read.
/// `parent` names the recording it sits in, by id and type, and `bucket` its
/// project. A dock tool itself (a message board, card table, Docs & Files,
/// schedule, and so on) has no `parent`.
///
/// A trashed recording is still returned, with `status` "trashed". 404 when
/// the recording does not exist or is deleted, when the caller can neither see
/// nor join its project, and for plumbing recordings that have no URL of their
/// own. 403 when the caller is not on the project but could ask to join it.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}")
@basecampResourceRoute(kind: "Recording", paths: ["buckets/{bucketId}/recordings/{recordingId}", "circles/{bucketId}@{recordingId}"])
operation GetRecording {
  input: GetRecordingInput
  output: GetRecordingOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure GetRecordingOutput {
  recording: Recording
}

/// Put a recording's card in the spotlight area on its project or template home page.
/// Idempotent: spotlighting an already-spotlighted recording still returns 201.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/spotlight.json", code: 201)
operation SpotlightRecording {
  input: SpotlightRecordingInput
  output: SpotlightRecordingOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure SpotlightRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure SpotlightRecordingOutput {
  recording: Recording
}

/// Remove a recording from the spotlight area.
/// Idempotent: removing an absent spotlight also returns 204.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/recordings/{recordingId}/spotlight.json", code: 204)
operation UnspotlightRecording {
  input: UnspotlightRecordingInput
  output: UnspotlightRecordingOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UnspotlightRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure UnspotlightRecordingOutput {}

/// Trash a recording; bc3 answers 403 for types it never lets be trashed, timesheet entries among them (DestroyTimesheetEntry removes those, permanently)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/recordings/{recordingId}/status/trashed.json", code: 204)
operation TrashRecording {
  input: TrashRecordingInput
  output: TrashRecordingOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure TrashRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure TrashRecordingOutput {}

/// Archive a recording; bc3 answers 403 for types it never lets be archived, timesheet entries among them
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/recordings/{recordingId}/status/archived.json", code: 204)
operation ArchiveRecording {
  input: ArchiveRecordingInput
  output: ArchiveRecordingOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ArchiveRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure ArchiveRecordingOutput {}

/// Unarchive a recording (restore to active status)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/recordings/{recordingId}/status/active.json", code: 204)
operation UnarchiveRecording {
  input: UnarchiveRecordingInput
  output: UnarchiveRecordingOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UnarchiveRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure UnarchiveRecordingOutput {}

/// Move a document, upload or vault into another vault in its project, or reorder it in its own vault.
///
/// Passing the vault it is already in changes only its position. The
/// recording moves in place: its id, comments, bookmarks and history stay with
/// it, and a vault takes everything inside it along. A destination in another
/// project is 404; moves to another project are not this operation. 404, 403 and
/// some 422s carry no body.
///
/// 403 when the caller may not move the recording (an account can restrict moves
/// to admins and creators). 422 when position is not a positive whole number, the
/// destination is not a vault or is not active, the recording is not active, or a
/// vault would move into one of its own vaults; only the position and vault-cycle
/// refusals carry an `error` message.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/filing.json", code: 204)
operation MoveRecordingToVault {
  input: MoveRecordingToVaultInput
  output: MoveRecordingToVaultOutput
  errors: [BadRequestError, BareNotFoundError, ValidationError, UnauthorizedError, BareForbiddenError, RateLimitError, InternalServerError]
}

structure MoveRecordingToVaultInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// The destination vault. The recording's current vault keeps it where it is
  /// and changes only its position.
  @required
  parent_id: VaultId

  /// 1-indexed position within the destination vault. Defaults to 1 (first); a
  /// position past the end places it last.
  position: Integer
}

structure MoveRecordingToVaultOutput {}

/// Start moving a recording into another project; poll GetFiling for the result.
///
/// The move runs in the background and this answers 201 with a filing. Poll
/// GetFiling with its id until `status` leaves `pending` and `processing`. Once
/// the move completes, the recording lives in the destination project under a
/// new id, the completed filing's `destination_recording.id`; its old id no
/// longer reaches it. A move always gives the recording a new id, even within
/// its project. To move a to-do into another list in its own project and keep
/// its id, use RepositionTodo with `parent_id` instead.
///
/// Name the destination with `filing_destination_id`: the container the
/// recording moves into, of the same kind it sits in now. Find tools in the
/// destination project's `dock` (GetProject). A message moves into a
/// `message_board`. A card moves into a card table (`kanban_board`) and lands
/// in Triage, or in Done if it is completed; a card table column moves into a
/// card table too. A document, upload, cloud file, Google document or folder
/// moves into a `vault` (Docs & Files). A schedule entry moves into a
/// `schedule`, a check-in question into a `questionnaire` (Automatic
/// Check-ins), an email forward into an `inbox` (Email Forwards), and a to-do
/// list into a `todoset` (To-dos). A check-in answer moves into a question,
/// found with ListQuestions: in the answer's own project or another one, but not
/// an archived or trashed question, or the one the answer is already under. It
/// keeps its author and the day it is grouped under. A to-do, or a to-do list
/// group, moves into a to-do list, found with ListTodolists. The list may be in the to-do's own
/// project or another one, but it can't be a group, an archived or trashed
/// list, or the list the to-do is already in. A group moved into a list
/// becomes a group in that list.
///
/// A dock tool itself (a message board, card table, Docs & Files, schedule, and
/// so on) has no container to name. Move it by `destination_project_id`, or
/// name the destination project's dock as `filing_destination_id`.
///
/// Only the recordings above, and the dock tools, move on their own. Everything
/// else moves only along with its parent and answers 403: comments,
/// attachments, card steps, hill chart updates, external links, the card table
/// columns every card table has (Triage, Not now, Done and On hold), and
/// anything outside a tool, such as client correspondence and approvals. To move one, move the recording or tool it belongs to.
///
/// 400 when neither destination is given. 403 when the recording can't be
/// moved on its own, or the caller may not move it. 404 when the destination
/// is not one the caller can move it into. 422 when the move cannot start,
/// such as when the recording is already being moved or the destination
/// cannot take it. A repeated move is harmless: while the first is pending it
/// is 422, and once it is done, 404, because the recording has moved.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/moves.json", code: 201)
operation MoveRecording {
  input: MoveRecordingInput
  output: MoveRecordingOutput
  errors: [BadRequestError, BareForbiddenError, NotFoundError, ValidationError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure MoveRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// The container to move into, of the kind the recording sits in now: a card
  /// table for a card, a message board for a message, a vault for a document,
  /// upload, cloud file, Google document or folder, a schedule for a schedule
  /// entry, a questionnaire for a check-in question, a question, in this project
  /// or another, for a check-in answer, an inbox for an email forward, a to-do
  /// set for a to-do list, and a to-do list, in this project or another, for a
  /// to-do or to-do list group. For a dock tool, the
  /// destination project's dock. Give this or destination_project_id.
  filing_destination_id: RecordingId

  /// The project to move a dock tool to. Applies to tools only, and wins over
  /// filing_destination_id when a request for a tool gives both.
  destination_project_id: ProjectId

  /// When moving into a vault, a folder inside it to put the recording in.
  parent_id: VaultId
}

structure MoveRecordingOutput {
  filing: Filing
}

/// Start copying a recording into another project; poll GetFiling for the result.
///
/// Works like MoveRecording, and takes the same destinations, except the
/// original stays where it is. Name the destination with
/// `filing_destination_id`, a container of the kind the recording sits in now,
/// chosen as for MoveRecording. A copied card lands in Triage, or in Done if it
/// is completed, as a moved one does. A to-do or to-do list group copies into a
/// to-do list, and a check-in answer into a question, in its own project or
/// another one. A dock tool is copied by
/// `destination_project_id`, or by naming the destination project's dock as
/// `filing_destination_id`. Poll GetFiling with the returned filing's id until
/// `status` leaves `pending` and `processing`; a completed filing's
/// `destination_recording.id` is the copy.
///
/// The same recordings copy on their own as move on their own, except the
/// Email Forwards tool, which can't be copied. Everything else copies only
/// along with its parent and answers 403, as for MoveRecording: comments,
/// attachments, card steps, hill chart updates, external links, the card table
/// columns every card table has, and anything outside a tool, such as client
/// correspondence and approvals.
///
/// Not safe to retry blindly: each request makes another copy. Check the first
/// filing's status before trying again.
///
/// 400 when neither destination is given. 403 when the recording can't be
/// copied on its own. 404 when the destination is not one the caller can copy
/// it into. 422 when the copy cannot start, such as when the recording is being
/// moved or the destination cannot take it.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/copies.json", code: 201)
operation CopyRecording {
  input: CopyRecordingInput
  output: CopyRecordingOutput
  errors: [BadRequestError, BareForbiddenError, NotFoundError, ValidationError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure CopyRecordingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// The container to copy into, chosen as for MoveRecording's
  /// filing_destination_id: a container of the kind the recording sits in now,
  /// such as a to-do list, in this project or another, for a to-do. For a dock
  /// tool, the destination project's dock. Give this or destination_project_id.
  filing_destination_id: RecordingId

  /// The project to copy a dock tool to. Applies to tools only, and wins over
  /// filing_destination_id when a request for a tool gives both.
  destination_project_id: ProjectId

  /// When copying into a vault, a folder inside it to put the copy in.
  parent_id: VaultId

  /// Copy the recording's comments too. Defaults to false.
  include_comments: Boolean
}

structure CopyRecordingOutput {
  filing: Filing
}

/// Get the state of a move or copy started by MoveRecording or CopyRecording.
///
/// `status` is `pending` or `processing` while the work runs, `completed` when
/// it is done, and `failed` if it could not be done. Poll until it leaves
/// `pending` and `processing`. A completed filing carries the recording it made
/// under `destination_recording`; for a move, that is the moved recording's new
/// id. 404 for a filing someone else started, and for a completed one whose
/// recording has since been permanently deleted.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/filings/{filingId}")
@basecampResourceRoute(kind: "Filing")
operation GetFiling {
  input: GetFilingInput
  output: GetFilingOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetFilingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  filingId: FilingId
}

structure GetFilingOutput {
  filing: Filing
}

/// Set client visibility for a recording
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/recordings/{recordingId}/client_visibility.json")
operation SetClientVisibility {
  input: SetClientVisibilityInput
  output: SetClientVisibilityOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure SetClientVisibilityInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  visible_to_clients: Boolean
}

structure SetClientVisibilityOutput {

  recording: Recording
}

// ===== Webhook Shapes =====

long WebhookId

list WebhookList {
  member: Webhook
}

list WebhookTypeList {
  member: String
}

structure Webhook {
  @required
  id: WebhookId
  active: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  payload_url: String
  types: WebhookTypeList
  @required
  url: String
  @required
  app_url: String

  /// Up to the 25 most recent delivery exchanges, most recent first.
  /// Empty when the webhook hasn't delivered anything yet.
  recent_deliveries: WebhookDeliveryList
}

/// The event payload delivered to webhook URLs.
/// This is the body of an outbound webhook HTTP request.
/// Also appears as the body field in WebhookDelivery.request.
structure WebhookEvent {
  id: Long
  kind: String
  details: smithy.api#Document
  created_at: ISO8601Timestamp
  recording: Recording
  creator: Person

  /// The agent that carried out the action when it was performed on the
  /// creator's behalf — same shape and semantics as `Event.performed_by`
  /// (`personable_type` `Agent`, or `Tombstone` for a deleted agent). Omitted
  /// for actions performed directly. Documented in bc3
  /// doc/api/sections/webhooks.md ("Delegated events").
  performed_by: Person

  copy: WebhookCopy
}

/// Reference to a copied/moved recording in copy events.
structure WebhookCopy {
  id: Long
  url: String
  app_url: String
  bucket: WebhookCopyBucket
}

structure WebhookCopyBucket {
  id: ProjectId
}

structure WebhookDelivery {
  id: Long
  created_at: ISO8601Timestamp
  request: WebhookDeliveryRequest
  response: WebhookDeliveryResponse
}

structure WebhookDeliveryRequest {
  headers: WebhookHeadersMap
  body: WebhookEvent
}

structure WebhookDeliveryResponse {
  headers: WebhookHeadersMap
  code: Integer
  message: String
}

map WebhookHeadersMap {
  key: String
  value: String
}

list WebhookDeliveryList {
  member: WebhookDelivery
}

// ===== Event Shapes =====

long EventId

list EventList {
  member: Event
}

structure Event {
  @required
  id: EventId
  @required
  recording_id: RecordingId
  @required
  action: String
  details: EventDetails
  @required
  created_at: ISO8601Timestamp
  @required
  creator: Person

  /// The agent that carried out the action when it was performed on the
  /// creator's behalf (a delegated action): a person object in the same shape
  /// as `creator`, with `personable_type` `Agent` — or `Tombstone` once the
  /// agent has been deleted, since historical events keep their performer.
  /// `creator` stays the person the action is attributed to. Absent for
  /// actions performed directly; presence is the durable signal that an agent
  /// acted. Documented in bc3 doc/api/sections/events.md ("Delegated events").
  performed_by: Person

  /// Present only on boostable events (action completed, adopted,
  /// column_changed or moved_in); the event boost operations refuse any
  /// other event with 403.
  boosts_count: Integer
  /// Present only on boostable events; see boosts_count.
  boosts_url: String
}

structure EventDetails {
  added_person_ids: PersonIdList
  removed_person_ids: PersonIdList
  notified_recipient_ids: PersonIdList
}

list UploadVersionList {
  member: UploadVersion
}

/// A version event for an upload, from GET /uploads/{id}/versions.json.
///
/// `action` is one of `created`, `active` (the upload's publication) or `blob_changed`
/// (a file replacement). To list the file's PAST versions, select entries that carry
/// an `upload` whose `current` is false — the original file arrives as `created` or
/// `active`, never `blob_changed`, so filtering on that action drops the original
/// and keeps the current file instead. This is an Event plus the file it recorded, rendered by its own
/// partial rather than the shared event one, so upload fields don't leak onto todo,
/// message and card events.
structure UploadVersion {
  @required
  id: EventId
  @required
  recording_id: RecordingId
  @required
  action: String
  details: EventDetails
  @required
  created_at: ISO8601Timestamp
  @required
  creator: Person
  boosts_count: Integer
  boosts_url: String

  /// The file this version recorded. Absent when the recordable no longer resolves.
  upload: UploadVersionFile
}

/// The file a version event recorded — a reduced projection, not an Upload.
structure UploadVersionFile {
  content_type: String
  byte_size: Long

  @required
  filename: String

  /// Fetches THIS version's bytes. The upload's own download_url always serves the
  /// latest, which is the whole point of the feature.
  @required
  @basecampAuthRoutableUrl
  download_url: String

  @required
  app_download_url: String

  /// True for the newest version *event*, and for exactly one element of any
  /// non-empty response. The renderer computes it positionally — `event ==
  /// @events.first` over a reverse-chronological list — so it is a property of
  /// ordering, not of what the upload currently points at, and it cannot be
  /// zero or plural.
  ///
  /// That distinction is the whole caveat: `current` does NOT mean "this is the
  /// file the upload's own download_url serves". A metadata-only PUT swaps in a
  /// recordable carrying the same blob and emits no event, so afterwards no
  /// event references the upload's current recordable — and this flag still
  /// marks exactly one element, the newest event. bc3 pins that case by name in
  /// "exactly one version is current after a metadata-only update".
  @required
  current: Boolean
}

// ===== Recording Shapes =====

@documentation("Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault")
string RecordingTypeFilter

/// A recording's recordable type, as BC3 spells it (`recording.recordable_type`).
/// Values from bc3 app/models/concerns/recordable.rb (`Recordable::CORE_TYPES`);
/// `Recordable::TYPES` adds any configured `extra_types`, which is one more
/// reason the set is open.
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum RecordingType {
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
}

/// A recording's status. Values from bc3 app/models/recording/status.rb
/// (`enum_with_change_tracking :status`). Every recording type shares it; the
/// list filters take a narrower set.
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum RecordingStatus {
    ACTIVE = "active"
    DRAFTED = "drafted"
    ARCHIVED = "archived"
    TRASHED = "trashed"
    DELETED = "deleted"
    COPYING = "copying"
}

/// Progress of a project built from a template. Values from bc3
/// app/models/template/project_construction.rb (`enum :status`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum ProjectConstructionStatus {
    PENDING = "pending"
    PROCESSING = "processing"
    COMPLETED = "completed"
    FAILED = "failed"
}

/// Whether an embed's preview has been fetched. Values from bc3
/// app/models/embed.rb (`enum :status`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum EmbedStatus {
    PENDING = "pending"
    ACTIVE = "active"
    NOT_FOUND = "not_found"
}

@documentation("active|archived|trashed")
string RecordingStatusFilter

@documentation("created_at|updated_at")
string RecordingSortField

@documentation("asc|desc")
string SortDirection

list RecordingList {
  member: Recording
}

structure Recording {
  @required
  id: RecordingId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: RecordingType
  /// The record's address in the API: JSON, for the SDK. To open the record in
  /// Basecamp or a browser, use `app_url`. Exception: in the `type=Door` (external-link)
  /// projection, `url` is the door's **external destination address** (e.g. the
  /// Figma/Dropbox URL) and `app_url` is the Basecamp redirector — see the
  /// door-specific `service`/`description` fields below.
  @required
  url: String
  /// The record's web address, to open in Basecamp or a browser.
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String

  /// URL of the Bubble Up record for this recording (BC5 addition). Optional
  /// here because this is a polymorphic projection:
  /// `recordings/_recording.json.jbuilder` emits the key only when the caller
  /// passes `local_assigns[:bubbleupable]`, and `todolists/_todolist` is the
  /// only partial that does. So a Todolist-shaped instance carries it and the
  /// other recording types do not.
  @basecampLink(kind: "BubbleUp")
  bubble_up_url: String
  content: String
  /// Rich-text companion arrays carried through the generic recording
  /// projection (`to_recordable_partial_path` renders the full type-specific
  /// partial). A given recording is one type, so it carries only the array
  /// matching its rich-text attribute (`content_attachments` for a
  /// Comment/Message, `description_attachments` for a Todo/Card); a
  /// webhook-sourced recording (base partial) carries neither. Optional (no
  /// `@required`), non-nullable.
  content_attachments: RichTextAttachmentList
  /// See `content_attachments` — the description-attribute companion array.
  description_attachments: RichTextAttachmentList
  comments_count: Integer
  comments_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String

  /// Boost count/URL. Carried on boostable recordings — notably the account-wide
  /// aggregate feeds (`/messages.json`, `/comments.json`), whose type-specific
  /// partials render with `boostable: true`. Optional (absent on non-boostable
  /// recordings and on the base/webhook partial).
  boosts_count: Integer
  boosts_url: String

  /// Subtask count/URL. Carried on subtaskable recordings — to-dos and cards,
  /// whose type-specific partials render with `subtaskable: true` (BC3
  /// #12659). Optional (absent on every other recording type and on the
  /// base/webhook partial).
  subtasks_count: Integer
  subtasks_completed_count: Integer
  subtasks_url: String

  /// Message subject. Present on `Message` recordings — notably the account-wide
  /// `/messages.json` aggregate feed, whose message partial renders `subject`.
  subject: String

  /// Message category (type), when the message is filed under one. Rendered by
  /// the shared recordings/_category partial (present on categorized `Message`
  /// recordings, e.g. in the `/messages.json` aggregate feed).
  category: RecordingCategory

  /// Check-in grouping date (YYYY-MM-DD). Present on automatic check-in answer
  /// (`Question::Answer`) recordings — notably the `/checkins.json` aggregate
  /// feed, whose answer partial renders `group_on`.
  group_on: ISO8601Date

  /// Sender of an inbox forward. Present on `Inbox::Forward` recordings — notably
  /// the `/forwards.json` aggregate feed, whose forward partial renders `from`.
  from: String

  /// Reply count/URL for an inbox forward. Present on `Inbox::Forward`
  /// recordings — notably the `/forwards.json` aggregate feed.
  replies_count: Integer
  replies_url: String

  /// Ordinal position within the project's External links section. Present on
  /// `Door` (external-link) recordings.
  position: Integer

  /// Rich-text (HTML) description shown beneath an external link. Present only
  /// on `Door` recordings returned by the `type=Door` recordings query (the only
  /// endpoint that returns the full door shape). The external destination
  /// address is `url` (not this field); `app_url` is the Basecamp redirector.
  /// See `spec/api-gaps/external-links-doors.md`.
  description: String

  /// Metadata about the recognized external service the link's `url` points to
  /// (Figma, Dropbox, GitHub, …). Present only on `Door` recordings.
  service: DoorService

  /// Parent container of the recording. Optional because `Door` (external-link)
  /// recordings have no parent recording — the `type=Door` projection omits it,
  /// so a strict decoder must tolerate its absence.
  parent: RecordingParent
  @required
  bucket: RecordingBucket
  @required
  creator: Person

  /// Present on a message, document or comment (BC3 #15108, #15264): see
  /// `Message.content_version`, `Document.content_version` and
  /// `Comment.content_version`.
  content_version: String

  /// Backlinks only: when this recording was last saved with the link in it.
  referenced_at: ISO8601Timestamp

  /// Backlinks only: plain text around the link, up to ten words on each side,
  /// with `…` where it was cut. Null when the link's text isn't in the
  /// recording's text.
  excerpt: String

  /// Backlinks only: the link's text, to highlight in `excerpt`. Match it
  /// without regard to case. Null when `excerpt` is.
  excerpt_highlight: String

  /// Backlinks only: the Ping's name, when this recording is in a Ping. An
  /// unnamed Ping is named for the other people in it.
  ping_title: String
}

/// A message category (type) as rendered by the shared recordings/_category
/// partial: id, display name, and icon. Present on categorized Message
/// recordings.
structure RecordingCategory {
  @required
  id: Long
  @required
  name: String
  icon: String
}

/// Metadata describing the recognized external service backing an external link
/// (`Door` recording): its display name, a canonical example URL, a short code,
/// the URL patterns Basecamp recognizes for it, and human supporting text. `code`
/// is `other` for a generic link.
structure DoorService {
  name: String
  example_url: String
  code: String
  valid_patterns: StringList
  supporting_text: String
}

// ===== Door (External Link) Shapes =====

long DoorId

list DoorList {
  member: Door
}

/// An external link (`Door` recording), as ListDoors, GetDoor, CreateDoor and
/// UpdateDoor render it: the shared recording envelope plus the outside `url`,
/// the `service` struct and `description`. Docked, so it carries no `parent`.
structure Door {
  @required
  id: DoorId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String

  /// The external link's outside address (e.g. the Figma URL) — NOT this
  /// record's API URL. The door partial renders the shared recording partial
  /// and then `json.(recording.recordable, :url, :service, :description)`,
  /// which overwrites the recording's url key. `app_url` is still this record's
  /// Basecamp URL (a redirector to the outside address).
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String

  /// Ordinal position within the project's External links section.
  position: Integer

  @required
  bucket: RecordingBucket
  @required
  creator: Person

  /// The recognized external service the link points to.
  @required
  service: DoorService

  /// Rich-text (HTML) description shown beneath the link.
  description: String
}

// =============================================================================
// BATCH 9 - Checkins (Questionnaires, Questions, Answers)
// =============================================================================

// ===== Questionnaire Operations =====

/// Get a questionnaire (automatic check-ins container) by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/questionnaires/{questionnaireId}")
@basecampResourceRoute(kind: "Questionnaire", paths: ["buckets/{bucketId}/questionnaires/{questionnaireId}"])
operation GetQuestionnaire {
  input: GetQuestionnaireInput
  output: GetQuestionnaireOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetQuestionnaireInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionnaireId: QuestionnaireId
}

structure GetQuestionnaireOutput {

  questionnaire: Questionnaire
}

// ===== Question Operations =====

/// List all questions in a questionnaire
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/questionnaires/{questionnaireId}/questions.json")
operation ListQuestions {
  input: ListQuestionsInput
  output: ListQuestionsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListQuestionsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionnaireId: QuestionnaireId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListQuestionsOutput {

  questions: QuestionList
}

/// Get a single question by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/questions/{questionId}")
@basecampResourceRoute(kind: "Question", paths: ["buckets/{bucketId}/questions/{questionId}"])
operation GetQuestion {
  input: GetQuestionInput
  output: GetQuestionOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetQuestionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId
}

structure GetQuestionOutput {

  question: Question
}

/// Create a new question in a questionnaire
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/questionnaires/{questionnaireId}/questions.json", code: 201)
operation CreateQuestion {
  input: CreateQuestionInput
  output: CreateQuestionOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateQuestionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionnaireId: QuestionnaireId

  @required
  title: String

  @required
  schedule: QuestionScheduleInput

  visible_to_clients: Boolean
}

structure CreateQuestionOutput {

  question: Question
}

/// Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/questions/{questionId}")
operation UpdateQuestion {
  input: UpdateQuestionInput
  output: UpdateQuestionOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateQuestionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId

  /// The question text. An update carries a title, a schedule or both.
  title: String
  /// Replaces the whole schedule.
  schedule: QuestionScheduleInput
}

structure UpdateQuestionOutput {

  question: Question
}

/// Pause a check-in question (stops sending reminders)
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/questions/{questionId}/pause.json")
operation PauseQuestion {
  input: PauseQuestionInput
  output: PauseQuestionOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure PauseQuestionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId
}

structure PauseQuestionOutput {
  paused: Boolean
}

/// Resume a paused check-in question (resumes sending reminders)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/questions/{questionId}/pause.json")
operation ResumeQuestion {
  input: ResumeQuestionInput
  output: ResumeQuestionOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ResumeQuestionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId
}

structure ResumeQuestionOutput {
  paused: Boolean
}

/// Update notification settings for a check-in question
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/questions/{questionId}/notification_settings.json")
operation UpdateQuestionNotificationSettings {
  input: UpdateQuestionNotificationSettingsInput
  output: UpdateQuestionNotificationSettingsOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateQuestionNotificationSettingsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId

  /// Whether the authenticated user is asked this question. Omit to leave it unchanged.
  /// Turning it on also subscribes the user unless `subscribed: false` is sent with it.
  responding: Boolean

  /// Whether the authenticated user is notified when someone answers. Omit to leave it unchanged.
  subscribed: Boolean
}

structure UpdateQuestionNotificationSettingsOutput {
  responding: Boolean
  subscribed: Boolean
}

// ===== Answer Operations =====

/// List all answers for a question
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/questions/{questionId}/answers.json")
operation ListAnswers {
  input: ListAnswersInput
  output: ListAnswersOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListAnswersInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListAnswersOutput {

  answers: QuestionAnswerList
}

/// Get a single answer by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/question_answers/{answerId}")
@basecampResourceRoute(kind: "QuestionAnswer", paths: ["buckets/{bucketId}/question_answers/{answerId}"])
operation GetAnswer {
  input: GetAnswerInput
  output: GetAnswerOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetAnswerInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  answerId: AnswerId
}

structure GetAnswerOutput {

  answer: QuestionAnswer
}

/// Create a new answer for a question
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/questions/{questionId}/answers.json", code: 201)
operation CreateAnswer {
  input: CreateAnswerInput
  output: CreateAnswerOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateAnswerInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId

  @required
  @httpPayload
  question_answer: QuestionAnswerPayload
}

structure QuestionAnswerPayload {
  @required
  content: String

  group_on: ISO8601Date
}

structure CreateAnswerOutput {

  answer: QuestionAnswer
}

/// Update an existing answer
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/question_answers/{answerId}", code: 204)
operation UpdateAnswer {
  input: UpdateAnswerInput
  output: UpdateAnswerOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateAnswerInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  answerId: AnswerId

  @required
  @httpPayload
  question_answer: QuestionAnswerUpdatePayload
}

structure QuestionAnswerUpdatePayload {
  @required
  content: String

  group_on: ISO8601Date
}

structure UpdateAnswerOutput {}

/// List all people who have answered a question (answerers)
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/questions/{questionId}/answers/by.json")
operation ListQuestionAnswerers {
  input: ListQuestionAnswerersInput
  output: ListQuestionAnswerersOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListQuestionAnswerersInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId
}

structure ListQuestionAnswerersOutput {

  people: PersonList
}

/// Get all answers from a specific person for a question
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/questions/{questionId}/answers/by/{personId}")
operation GetAnswersByPerson {
  input: GetAnswersByPersonInput
  output: GetAnswersByPersonOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetAnswersByPersonInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  questionId: QuestionId

  @required
  @httpLabel
  personId: PersonId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetAnswersByPersonOutput {

  answers: QuestionAnswerList
}

/// Get pending check-in reminders for the current user
///
/// Returns questions that are pending a response from the authenticated user.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/my/question_reminders.json")
@basecampResourceRoute(kind: "QuestionReminders", queryFilters: true)
operation GetQuestionReminders {
  input: GetQuestionRemindersInput
  output: GetQuestionRemindersOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetQuestionRemindersInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetQuestionRemindersOutput {

  reminders: QuestionReminderList
}

// ===== Question Reminder Shapes =====

list QuestionReminderList {
  member: QuestionReminder
}

structure QuestionReminder {
  reminder_id: Long
  remind_at: ISO8601Timestamp
  group_on: ISO8601Date
  question: Question
}

// ===== Questionnaire Shapes =====

long QuestionnaireId

structure Questionnaire {
  @required
  id: QuestionnaireId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  questions_url: String
  questions_count: Integer
  @required
  name: String
  @required
  bucket: RecordingBucket
  @required
  creator: Person
}

// ===== Question Shapes =====

long QuestionId

list QuestionList {
  member: Question
}

structure Question {
  @required
  id: QuestionId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  @required
  parent: RecordingParent
  @required
  bucket: RecordingBucket
  @required
  creator: Person
  paused: Boolean
  schedule: QuestionSchedule
  answers_count: Integer
  answers_url: String
}

structure QuestionSchedule {
  frequency: String
  days: IntegerList
  hour: Integer
  minute: Integer
  week_instance: Integer
  week_interval: Integer
  month_interval: Integer
  start_date: ISO8601Date
  end_date: ISO8601Date
}

/// The schedule a question is created or updated with. BC3 reads the time of
/// day as a string ("5:00pm"); hour and minute appear only in responses.
structure QuestionScheduleInput {
  frequency: String
  days: IntegerList
  time_of_day: String
  week_instance: Integer
  start_date: ISO8601Date
}

list IntegerList {
  member: Integer
}

// ===== Answer Shapes =====

long AnswerId

list QuestionAnswerList {
  member: QuestionAnswer
}

structure QuestionAnswer {
  @required
  id: AnswerId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  @required
  type: String
  @required
  url: String
  @required
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  @required
  content: String
  @required
  content_attachments: RichTextAttachmentList
  group_on: ISO8601Date
  @required
  parent: RecordingParent
  @required
  bucket: RecordingBucket
  @required
  creator: Person
  boosts_count: Integer
  boosts_url: String
}

// =============================================================================
// BATCH 10 - Utilities (Search, Templates, Tools, Lineup)
// =============================================================================

// ===== Search Operations =====

/// Search for content across the account
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/search.json")
operation Search {
  input: SearchInput
  output: SearchOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure SearchInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpQuery("q")
  query: String

  /// Recording types to include. Use `key` values from the metadata
  /// endpoint's `recording_search_types`. Available since Basecamp 5.
  @httpQuery("type_names[]")
  typeNames: SearchTypeNameList

  /// Project IDs to filter by. Available since Basecamp 5.
  @httpQuery("bucket_ids[]")
  bucketIds: SearchBucketIdList

  /// Creator person IDs to filter by. Available since Basecamp 5.
  @httpQuery("creator_ids[]")
  creatorIds: SearchCreatorIdList

  /// Filter attachments by type. Use `key` values from the metadata
  /// endpoint's `file_search_types`.
  @httpQuery("file_type")
  fileType: String

  /// Set to true to exclude chat results.
  @httpQuery("exclude_chat")
  excludeChat: Boolean

  // No member documentation: the generators read the allowed values from
  // SearchSinceField's pipe-separated @documentation, and member text would
  // replace them (TypeScript's literal union, the Swift doc comment).
  @httpQuery("since")
  since: SearchSinceField

  /// With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC,
  /// included in full). The `since` presets match when a recording was last
  /// updated; `custom` matches when it was created, between `from` and
  /// `to`. If `from` or `to` is missing or unreadable, the search covers
  /// all time (BC3 #14236).
  @httpQuery("from")
  from: ISO8601Date

  /// With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC,
  /// included in full). Reversed dates are swapped, and dates after today
  /// are treated as today.
  @httpQuery("to")
  to: ISO8601Date

  @httpQuery("sort")
  sort: SearchSortField

  /// Deprecated: prefer type_names[].
  @deprecated(message: "Use typeNames (type_names[]) instead", since: "2026-07")
  @httpQuery("type")
  type: String

  /// Deprecated: prefer bucket_ids[].
  @deprecated(message: "Use bucketIds (bucket_ids[]) instead", since: "2026-07")
  @httpQuery("bucket_id")
  bucketId: ProjectId

  /// Deprecated: prefer creator_ids[].
  @deprecated(message: "Use creatorIds (creator_ids[]) instead", since: "2026-07")
  @httpQuery("creator_id")
  creatorId: PersonId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure SearchOutput {

  results: SearchResultList
}

/// Get search metadata (available filter options)
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/searches/metadata.json")
operation GetSearchMetadata {
  input: GetSearchMetadataInput
  output: GetSearchMetadataOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetSearchMetadataInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetSearchMetadataOutput {

  metadata: SearchMetadata
}

// ===== Template Operations =====

/// List all templates visible to the current user
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/templates.json")
operation ListTemplates {
  input: ListTemplatesInput
  output: ListTemplatesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListTemplatesInput {
  @required
  @httpLabel
  accountId: AccountId

  @httpQuery("status")
  status: TemplateStatus

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListTemplatesOutput {

  templates: TemplateList
}

/// Get a single template by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/templates/{templateId}")
@basecampResourceRoute(kind: "Template")
operation GetTemplate {
  input: GetTemplateInput
  output: GetTemplateOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetTemplateInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  templateId: TemplateId
}

structure GetTemplateOutput {

  template: Template
}

/// Create a new template
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/templates.json", code: 201)
operation CreateTemplate {
  input: CreateTemplateInput
  output: CreateTemplateOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTemplateInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  name: String

  description: String
}

structure CreateTemplateOutput {

  template: Template
}

/// Update an existing template
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/templates/{templateId}")
operation UpdateTemplate {
  input: UpdateTemplateInput
  output: UpdateTemplateOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateTemplateInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  templateId: TemplateId

  name: String

  description: String
}

structure UpdateTemplateOutput {

  template: Template
}

/// Delete a template (trash it)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/templates/{templateId}", code: 204)
operation DeleteTemplate {
  input: DeleteTemplateInput
  output: DeleteTemplateOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteTemplateInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  templateId: TemplateId
}

structure DeleteTemplateOutput {}

/// Create a project from a template (asynchronous)
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/templates/{templateId}/project_constructions.json", code: 201)
operation CreateProjectFromTemplate {
  input: CreateProjectFromTemplateInput
  output: CreateProjectFromTemplateOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateProjectFromTemplateInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  templateId: TemplateId

  @required
  project: ProjectConstructionAttributes
}

structure ProjectConstructionAttributes {
  @required
  name: String

  description: String

  /// Date the new project starts on. Template dates are relative to the start
  /// of the template's first week, and template weeks start on a Sunday, so
  /// the project's dates are anchored to the Sunday on or before this date.
  /// Omitted, they are anchored to the week in which the construction is
  /// processed.
  start_date: ISO8601Date

  /// Who can join the new project: invite, employee or team. Basecamp stores this with the construction
  /// and applies it when the project is built, so a value outside the enum
  /// isn't refused up front: the construction fails.
  admissions: AdmissionsPolicy

  /// Turn on the new project's timesheet. Basecamp ignores this when the
  /// caller can't use timesheets (the account lacks them, or the caller is a
  /// client).
  timesheet_enabled: Boolean
}

structure CreateProjectFromTemplateOutput {

  construction: ProjectConstruction
}

/// Get the status of a project construction
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/templates/{templateId}/project_constructions/{constructionId}")
@basecampResourceRoute(kind: "ProjectConstruction")
operation GetProjectConstruction {
  input: GetProjectConstructionInput
  output: GetProjectConstructionOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetProjectConstructionInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  templateId: TemplateId

  @required
  @httpLabel
  constructionId: ConstructionId
}

structure GetProjectConstructionOutput {

  construction: ProjectConstruction
}

// ===== Template Library Operations =====

/// Get the account's to-do list templates
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/template_library/todolists.json")
operation GetTemplateLibraryTodolists {
  input: GetTemplateLibraryTodolistsInput
  output: GetTemplateLibraryTodolistsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetTemplateLibraryTodolistsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetTemplateLibraryTodolistsOutput {
  library: TemplateLibraryTodolists
}

/// Get the account's card table templates
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/template_library/card_tables.json")
operation GetTemplateLibraryCardTables {
  input: GetTemplateLibraryCardTablesInput
  output: GetTemplateLibraryCardTablesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetTemplateLibraryCardTablesInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetTemplateLibraryCardTablesOutput {
  library: TemplateLibraryCardTables
}

/// Create a card table template with the default columns
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/template_library/card_tables.json", code: 201)
operation CreateTemplateLibraryCardTable {
  input: CreateTemplateLibraryCardTableInput
  output: CreateTemplateLibraryCardTableOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTemplateLibraryCardTableInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The template's name. Write-only: the response carries it as `title`.
  @required
  name: String
}

structure CreateTemplateLibraryCardTableOutput {
  card_table: CardTable
}

/// Create an empty to-do list template
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/template_library/todolists.json", code: 201)
operation CreateTemplateLibraryTodolist {
  input: CreateTemplateLibraryTodolistInput
  output: CreateTemplateLibraryTodolistOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTemplateLibraryTodolistInput {
  @required
  @httpLabel
  accountId: AccountId

  /// What to call the template.
  @required
  name: String

  /// Rich text describing the template.
  description: String
}

structure CreateTemplateLibraryTodolistOutput {
  todolist: Todolist
}

// ===== Templatification Operations =====

/// Templatify a to-do list or card table
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/recordings/{recordingId}/templatifications.json", code: 201)
operation CreateTemplatification {
  input: CreateTemplatificationInput
  output: CreateTemplatificationOutput
  errors: [FieldValidationError, NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTemplatificationInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  /// The to-do list or card table to templatify. Anything else is a 403.
  @required
  @httpLabel
  recordingId: RecordingId

  /// What to call the template. Defaults to the source recording's own title.
  template_name: String

  /// Carry the comments across.
  copy_comments: Boolean

  /// Carry assignees and the people involved across, adding them to the library
  /// if they are not already there.
  copy_assignments: Boolean

  /// Gather the cards into Triage. Card tables only, and ignored otherwise.
  move_cards_to_triage: Boolean
}

structure CreateTemplatificationOutput {
  templatification: Templatification
}

/// Get a templatification
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/recordings/{recordingId}/templatifications/{templatificationId}")
@basecampResourceRoute(kind: "Templatification")
operation GetTemplatification {
  input: GetTemplatificationInput
  output: GetTemplatificationOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetTemplatificationInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  @httpLabel
  templatificationId: TemplatificationId
}

structure GetTemplatificationOutput {
  templatification: Templatification
}

/// Start copying a to-do list or card table template into a project
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/template_library/copies.json", code: 201)
operation CreateTemplateLibraryCopy {
  input: CreateTemplateLibraryCopyInput
  output: CreateTemplateLibraryCopyOutput
  errors: [PeopleConfirmationRequiredError, NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateTemplateLibraryCopyInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The to-do list or card table in the library to copy.
  @required
  template_recording_id: RecordingId

  /// The destination project. Basecamp resolves the container from the
  /// template's kind, so a caller naming a project needs to know nothing about
  /// docks or to-do sets. Supply this or destination_parent_id; if both are
  /// sent, destination_parent_id wins.
  destination_project_id: ProjectId

  /// The container to copy into, for a caller that already holds one: the
  /// project's to-do set for a to-do list template, or its dock for a card
  /// table. A caller who may not edit it gets 404, not 403.
  destination_parent_id: RecordingId

  /// Confirm granting destination-project access to people referenced by the template.
  adding_people_confirmed: Boolean
}

structure CreateTemplateLibraryCopyOutput {
  copy: TemplateLibraryCopy
}

/// Get the current status of a to-do list template copy
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/template_library/copies/{copyId}")
@basecampResourceRoute(kind: "TemplateLibraryCopy")
operation GetTemplateLibraryCopy {
  input: GetTemplateLibraryCopyInput
  output: GetTemplateLibraryCopyOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetTemplateLibraryCopyInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  copyId: TemplateLibraryCopyId
}

structure GetTemplateLibraryCopyOutput {
  copy: TemplateLibraryCopy
}

// ===== Tool Operations =====

/// Get a dock tool by id
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/dock/tools/{toolId}")
@basecampResourceRoute(kind: "Tool", paths: ["buckets/{bucketId}/dock/tools/{toolId}"])
operation GetTool {
  input: GetToolInput
  output: GetToolOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetToolInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  toolId: ToolId
}

structure GetToolOutput {

  tool: Tool
}

/// Create a tool in a project dock
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/dock/tools.json", code: 201)
operation CreateTool {
  input: CreateToolInput
  output: CreateToolOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateToolInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  /// Tool type to add to the project dock. Values: Chat::Transcript|Inbox|Kanban::Board|Message::Board|Questionnaire|Schedule|Todoset|Vault.
  @required
  tool_type: String

  /// Title for the new tool. When omitted, Basecamp assigns the next available default title for the tool type.
  title: String

  /// Create the tool already visible to clients. Honored only for tool types that manage their own client visibility (Chat::Transcript, Kanban::Board), which otherwise start hidden; every other tool type ignores it and inherits the project default.
  visible_to_clients: Boolean
}

structure CreateToolOutput {

  tool: Tool
}

/// Update (rename) an existing tool
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/dock/tools/{toolId}")
operation UpdateTool {
  input: UpdateToolInput
  output: UpdateToolOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateToolInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  toolId: ToolId

  @required
  title: String
}

structure UpdateToolOutput {

  tool: Tool
}

/// Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool (returns 204 No Content either way).
/// Deleted: an external link, or a tool that is empty while the project has another
/// tool of the same type, enabled or disabled. Empty means nothing inside it at all,
/// not even in the trash; for a Card Table only cards count, not columns. A deleted
/// tool does not go to the trash: Basecamp permanently destroys it, with everything
/// inside it, about 30 days later. Until then, a deleted external link can be
/// restored in the Basecamp web app.
/// Disabled: every other tool, such as the only tool of its type or a tool with
/// anything inside it, archived, draft and trashed items included, exactly as
/// DisableTool does. It keeps its content, and EnableTool restores it. Items already
/// in the trash stay there and can still be restored for the rest of their 25 days.
/// To tell which happened, get the tool afterwards: a deleted tool has status "deleted",
/// while a disabled one keeps its status and has no position.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/dock/tools/{toolId}", code: 204)
operation DeleteTool {
  input: DeleteToolInput
  output: DeleteToolOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteToolInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  toolId: ToolId
}

structure DeleteToolOutput {}

/// Enable a tool (show it on the project dock)
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{toolId}/position.json", code: 201)
operation EnableTool {
  input: EnableToolInput
  output: EnableToolOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure EnableToolInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  toolId: ToolId
}

structure EnableToolOutput {}

/// Disable a tool (hide it from the project dock)
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/recordings/{toolId}/position.json", code: 204)
operation DisableTool {
  input: DisableToolInput
  output: DisableToolOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DisableToolInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  toolId: ToolId
}

structure DisableToolOutput {}

/// Reposition a tool on the project dock
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/recordings/{toolId}/position.json")
operation RepositionTool {
  input: RepositionToolInput
  output: RepositionToolOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure RepositionToolInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  toolId: ToolId

  @required
  position: Integer
}

structure RepositionToolOutput {}

// ===== Door (External Link) Operations =====
//
// An external link (historically a "door") is a dock tool pointing at an
// outside address: a Figma file, a Dropbox folder, a GitHub repository. These
// five return its full shape (Door: the outside `url`, the `service` struct and
// `description`). The generic dock-tool operations (GetTool, UpdateTool,
// DeleteTool) also reach a door, but return the plain recording envelope.
//
// The bucket-scoped GET /{accountId}/buckets/{bucketId}/dock/doors/{doorId} is
// NOT modelled and never will be: it is a 302 redirector to the door's outside
// URL, for people. GetDoor is the flat /dock/doors/{doorId} JSON resource. See
// spec/api-gaps/external-links-doors.md.

/// List the active external links in a project
/// They come in the order they appear in the project's External links section.
/// Not paginated: a project has a handful at most. Clients see only the
/// external links visible to them. Listing needs only access to the project,
/// not permission to edit it.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/buckets/{bucketId}/dock/doors.json")
operation ListDoors {
  input: ListDoorsInput
  output: ListDoorsOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListDoorsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId
}

structure ListDoorsOutput {
  doors: DoorList
}

/// Get an external link by id
/// A door hidden from a client, an unknown id, or the id of a recording that is
/// not a door is a 404.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/dock/doors/{doorId}")
@basecampResourceRoute(kind: "Door", paths: ["buckets/{bucketId}/dock/doors/{doorId}"])
operation GetDoor {
  input: GetDoorInput
  output: GetDoorOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetDoorInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  doorId: DoorId
}

structure GetDoorOutput {
  door: Door
}

/// Create an external link in a project
/// It goes at the end of the project's External links section. The link's
/// fields go under the `door` key and `visible_to_clients` sits beside it.
/// Omitting `visible_to_clients` keeps the link private to the team, whatever
/// the visibility of the project's other tools; a client caller always creates
/// a client-visible link. An unusable `url` (e.g. a `javascript:` address) is a
/// 422 with Rails' default error body, which names no field. Needs permission
/// to edit the project. The `door[image]`
/// thumbnail is multipart-only and not modelled.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/dock/doors.json", code: 201)
operation CreateDoor {
  input: CreateDoorInput
  output: CreateDoorOutput
  errors: [ValidationError, NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateDoorInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: ProjectId

  /// The external link's fields. bc3 reads them with
  /// `params.require(:door)`, so the wrapper is required.
  @required
  door: CreateDoorPayload

  /// Whether the project's clients can see the external link. Omitted means
  /// false: the link is private to the team. A client caller always creates a
  /// client-visible link regardless of what is sent.
  visible_to_clients: Boolean
}

structure CreateDoorPayload {
  /// Short identifier for the external service: figma, dropbox, google_drive,
  /// github, notion, trello, slack, zoom, airtable, jira, miro, … or `other`
  /// for a generic link.
  @required
  service: String

  /// The address the link points to. Supply an HTTP or HTTPS URL; a value
  /// without a scheme is prefixed with `https://`.
  @required
  url: String

  /// Name shown in the External links section. Defaults to "Untitled".
  title: String

  /// Rich-text (HTML) description shown beneath the title.
  description: String
}

structure CreateDoorOutput {
  door: Door
}

/// Update an external link
/// A partial update: every field is optional, and those left out keep their
/// values. Omit `door` entirely to change only `visible_to_clients`; omit
/// `visible_to_clients` to keep the current visibility. An unusable `url` is a
/// 422 with Rails' default error body, as for CreateDoor. Needs permission to
/// edit the project.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/dock/doors/{doorId}")
operation UpdateDoor {
  input: UpdateDoorInput
  output: UpdateDoorOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateDoorInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  doorId: DoorId

  /// The fields to change. Omit to change only `visible_to_clients`.
  door: UpdateDoorPayload

  /// Whether the project's clients can see the external link. Omitted keeps
  /// the current visibility.
  visible_to_clients: Boolean
}

structure UpdateDoorPayload {
  /// Short identifier for the external service, as for CreateDoor.
  service: String

  /// The address the link points to.
  url: String

  /// Name shown in the External links section.
  title: String

  /// Rich-text (HTML) description shown beneath the title.
  description: String
}

structure UpdateDoorOutput {
  door: Door
}

/// Delete an external link (returns 204 No Content)
/// Its status becomes "deleted" and it leaves the project's External links section. It does not
/// go to the trash: Basecamp permanently destroys it about 30 days later.
/// Needs permission to edit the project.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/dock/doors/{doorId}", code: 204)
operation DeleteDoor {
  input: DeleteDoorInput
  output: DeleteDoorOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DeleteDoorInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  doorId: DoorId
}

structure DeleteDoorOutput {}

// ===== Lineup Marker Operations =====

/// List all lineup markers for the account
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/lineup/markers.json")
operation ListLineupMarkers {
  input: ListLineupMarkersInput
  output: ListLineupMarkersOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListLineupMarkersInput {
  @required
  @httpLabel
  accountId: AccountId
}

list LineupMarkerList {
  member: LineupMarker
}

structure ListLineupMarkersOutput {
  markers: LineupMarkerList
}

/// Create a new lineup marker. Returns the created marker.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/lineup/markers.json", code: 201)
operation CreateLineupMarker {
  input: CreateLineupMarkerInput
  output: CreateLineupMarkerOutput
  errors: [BareFieldValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateLineupMarkerInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  name: String

  @required
  date: ISO8601Date
}

structure CreateLineupMarkerOutput {
  marker: LineupMarker
}

/// Update an existing lineup marker. Returns the updated marker.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/lineup/markers/{markerId}")
operation UpdateLineupMarker {
  input: UpdateLineupMarkerInput
  output: UpdateLineupMarkerOutput
  errors: [NotFoundError, BareFieldValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateLineupMarkerInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  markerId: MarkerId

  name: String
  date: ISO8601Date
}

structure UpdateLineupMarkerOutput {
  marker: LineupMarker
}

/// Delete a lineup marker
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/lineup/markers/{markerId}", code: 204)
operation DeleteLineupMarker {
  input: DeleteLineupMarkerInput
  output: DeleteLineupMarkerOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteLineupMarkerInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  markerId: MarkerId
}

structure DeleteLineupMarkerOutput {}

// ===== Timeline Operations =====

/// Get account-wide activity feed (progress report)
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/reports/progress.json")
@basecampResourceRoute(kind: "ProgressReport", queryFilters: true)
operation GetProgressReport {
  input: GetProgressReportInput
  output: GetProgressReportOutput
  errors: [BadRequestError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetProgressReportInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today.
  @httpQuery("date")
  date: ISO8601Date

  /// The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`.
  @httpQuery("since")
  since: ISO8601Date

  /// The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday.
  @httpQuery("until")
  until: ISO8601Date

  /// Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
  @httpQuery("project_ids[]")
  projectIds: ProjectIdList

  /// Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
  @httpQuery("people_ids[]")
  peopleIds: PersonIdList

  /// The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`.
  @httpQuery("filter")
  filter: ActivityTimelineFilter

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetProgressReportOutput {
  events: TimelineEventList
}

/// Get project timeline
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/projects/{projectId}/timeline.json")
@basecampResourceRoute(kind: "ProjectTimeline", queryFilters: true)
operation GetProjectTimeline {
  input: GetProjectTimelineInput
  output: GetProjectTimelineOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetProjectTimelineInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetProjectTimelineOutput {
  events: TimelineEventList
}

/// Get a person's activity timeline
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50, key: "events")
@http(method: "GET", uri: "/{accountId}/reports/users/progress/{personId}")
@basecampResourceRoute(kind: "PersonProgress", queryFilters: true)
operation GetPersonProgress {
  input: GetPersonProgressInput
  output: GetPersonProgressOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetPersonProgressInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  personId: PersonId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

// Both members are unconditional in BC3's projection —
// app/views/api/users/timelines/show.json.jbuilder is two bare `json.` lines
// with no `if` between them — so an absent one is a malformed body and never an
// empty result. Kotlin and Swift refuse it at runtime, in the request primitive,
// as SPEC §6's statusless api_error (#728). @required is the same statement in
// the model, which is where the other four have to make it: Go typed-decodes
// this envelope but `encoding/json` has no notion of a required member, and
// TypeScript, Ruby and Python do not typed-decode it at all. Without it they
// each describe a member that is always on the wire as optional.
structure GetPersonProgressOutput {
  @required
  person: Person

  @required
  events: TimelineEventList
}

// ===== Reports Operations =====

/// List people who can be assigned todos
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/reports/todos/assigned.json")
@basecampResourceRoute(kind: "AssignablePeople", queryFilters: true)
operation ListAssignablePeople {
  input: ListAssignablePeopleInput
  output: ListAssignablePeopleOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListAssignablePeopleInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListAssignablePeopleOutput {
  people: PersonList
}

/// Get todos assigned to a specific person
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/reports/todos/assigned/{personId}")
@basecampResourceRoute(kind: "AssignedTodos", queryFilters: true)
operation GetAssignedTodos {
  input: GetAssignedTodosInput
  output: GetAssignedTodosOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetAssignedTodosInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  personId: PersonId

  /// Group by "bucket" or "date"
  @httpQuery("group_by")
  group_by: String
}

structure GetAssignedTodosOutput {
  person: Person
  grouped_by: String
  todos: TodoItems
}

/// Get one page of overdue todos grouped by lateness, latest first.
///
/// Pages hold 15, 30, 50, then 100 to-dos, and each page fills the same four
/// groups with only its own to-dos, so a group can continue onto the next
/// page. A `Link: rel="next"` header names the next page and `X-Total-Count`
/// the total. This operation is not auto-paginated in any SDK: the response
/// is an object of four arrays, which no pagination key can name.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/reports/todos/overdue.json")
@basecampResourceRoute(kind: "OverdueTodos", queryFilters: true)
operation GetOverdueTodos {
  input: GetOverdueTodosInput
  output: GetOverdueTodosOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetOverdueTodosInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. This
  /// operation is not auto-paginated in any SDK, so a page is returned as
  /// asked for and later pages are not followed.
  @httpQuery("page")
  page: Integer
}

structure GetOverdueTodosOutput {
  under_a_week_late: TodoItems
  over_a_week_late: TodoItems
  over_a_month_late: TodoItems
  over_three_months_late: TodoItems
}

/// Get upcoming schedule entries and assignable items within a date window.
/// This endpoint is preserved as the canonical API path on BC5;
/// the BC5 `/calendar` web view is HTML-only.
///
/// The three arrays carry the report's own reduced projections —
/// UpcomingScheduleEntry and UpcomingAssignable — not the shared ScheduleEntry
/// and Todo/Card shapes. BC3 renders this report through
/// `app/views/api/schedules/calendar/_entry.json.jbuilder` and
/// `_assignable.json.jbuilder`, which emit a narrower key set than the
/// per-resource partials, plus keys those partials never emit. See
/// UpcomingScheduleEntry for the full accounting.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/reports/schedules/upcoming.json")
operation GetUpcomingSchedule {
  input: GetUpcomingScheduleInput
  output: GetUpcomingScheduleOutput
  errors: [BadRequestError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetUpcomingScheduleInput {
  @required
  @httpLabel
  accountId: AccountId

  // Both bounds are required, and required by BC3 rather than by convention.
  // `Reports::Schedules::UpcomingController#index` calls
  // `date_range_from_params(:window_starts_on, :window_ends_on)`, whose
  // `date_from_params` does `Date.strptime(params.require(name).to_s, ...)`.
  // A missing parameter raises `ActionController::ParameterMissing` and a
  // malformed one raises `Date::Error`; the controller rescues both into
  // `head :bad_request`. So an omitted window is a bodiless 400 — no all-time
  // default, no empty envelope — which is why modeling these as optional
  // described a call that never worked. A malformed-but-present date still
  // 400s, which is why the operation declares BadRequestError even so.
  //
  // Kept to one doc line each: the Kotlin service emitter inlines a member's
  // documentation into the method KDoc verbatim, so a multi-line one emits
  // unprefixed lines inside the comment block.

  /// Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
  @required
  @httpQuery("window_starts_on")
  window_starts_on: ISO8601Date

  /// Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
  @required
  @httpQuery("window_ends_on")
  window_ends_on: ISO8601Date

  // bc3 (PR 15090) zones only which timed entries and recurring occurrences
  // fall in the window: it runs from the zone's midnight on window_starts_on
  // to the end of window_ends_on in that zone. All-day entries, to-dos, cards
  // and steps are chosen by date regardless, and the response renders as it
  // does without the parameter. Without it, or empty, the window is cut at
  // UTC midnights, so a caller behind UTC loses timed events late on the last
  // local day. An unknown name is 400 (BadRequestError). Optional and
  // additive on the wire.

  /// IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown.
  @httpQuery("time_zone")
  time_zone: String
}

structure GetUpcomingScheduleOutput {
  /// Non-recurring entries starting in the window, chronological. Always
  /// present — `reports/schedules/upcoming/index.json.jbuilder` writes all
  /// three keys unconditionally, so an empty window is three empty arrays
  /// rather than a missing key.
  @required
  schedule_entries: UpcomingScheduleEntryList
  /// Realized occurrences of recurring entries falling in the window. Rendered
  /// through the same calendar entry partial as schedule_entries, so the two
  /// arrays carry the same shape; an occurrence is distinguished only by its
  /// `recurring` flag being true. Always present.
  @required
  recurring_schedule_entry_occurrences: UpcomingScheduleEntryList
  /// Dated to-dos, cards and steps falling in the window. Always present.
  @required
  assignables: UpcomingAssignableList
}

/// Get the current user's own upcoming schedule: the same report as
/// GetUpcomingSchedule, scoped to what is on the current person's calendar
/// (BC3's `Recording::Scheduled.for_person`) rather than to every active
/// project they are on. Both window bounds are required; an omitted or
/// malformed one answers `400 Bad Request`. The response has the same three
/// arrays, in the same shapes, as GetUpcomingSchedule.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/schedules/upcoming.json")
operation GetMyUpcomingSchedule {
  input: GetMyUpcomingScheduleInput
  output: GetMyUpcomingScheduleOutput
  errors: [BadRequestError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetMyUpcomingScheduleInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
  @required
  @httpQuery("window_starts_on")
  window_starts_on: ISO8601Date

  /// Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
  @required
  @httpQuery("window_ends_on")
  window_ends_on: ISO8601Date

  // bc3 (PR 15090) zones only which timed entries and recurring occurrences
  // fall in the window: it runs from the zone's midnight on window_starts_on
  // to the end of window_ends_on in that zone. All-day entries, to-dos, cards
  // and steps are chosen by date regardless, and the response renders as it
  // does without the parameter. Without it, or empty, the window is cut at
  // UTC midnights, so a caller behind UTC loses timed events late on the last
  // local day. An unknown name is 400 (BadRequestError). Optional and
  // additive on the wire.

  /// IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown.
  @httpQuery("time_zone")
  time_zone: String
}

/// Identical to GetUpcomingScheduleOutput, member for member.
structure GetMyUpcomingScheduleOutput {
  /// One-time entries the current user takes part in that overlap the window,
  /// chronological: one that started before the window and is still running is
  /// included. Always present.
  @required
  schedule_entries: UpcomingScheduleEntryList
  /// Occurrences of recurring entries that overlap the window. Always present.
  @required
  recurring_schedule_entry_occurrences: UpcomingScheduleEntryList
  /// To-dos, cards and steps assigned to the current user whose span, from
  /// their start date when they have one to their due date, overlaps the
  /// window. Always present.
  @required
  assignables: UpcomingAssignableList
}

// ===== Timeline Shapes =====

@documentation("everything|people|projects|starred_projects")
string ActivityTimelineFilter

list TimelineEventList {
  member: TimelineEvent
}

/// A timeline event's project: id, name and its two URLs, without the type a
/// recording's bucket carries.
structure TimelineBucket {
  @required
  id: ProjectId
  @required
  name: String
  url: String
  app_url: String
}

structure TimelineEvent {
  id: Long
  created_at: ISO8601Timestamp

  /// What kind of activity the event records. Open, non-exhaustive vocabulary —
  /// BC3 documents "common values include" and adds new kinds over time, so
  /// treat unrecognized values as valid. Common values include message_created,
  /// comment_created, todo_created, todo_completed, upload_created,
  /// document_created, google_document_created, schedule_entry_created,
  /// schedule_entry_rescheduled, question_created, question_answer_created,
  /// chat_transcript_rollup, kanban_card_created, kanban_card_completed,
  /// inbox_forward_created, client_correspondence_created, dock_created, and
  /// project_access_changed.
  kind: String

  parent_recording_id: Long
  url: String
  app_url: String
  creator: Person
  action: String
  target: String
  title: String
  summary_excerpt: String

  /// Avatar URLs of participants — populated for chat_transcript_rollup events
  /// (the people summarized in the rollup); an empty array otherwise.
  avatars_sample: StringList

  /// The project the event happened in. The timeline partial renders only
  /// id, name, url and app_url here; unlike a recording's bucket it carries
  /// no type.
  bucket: TimelineBucket

  /// Event-specific payload. Present only for schedule_entry_created and
  /// schedule_entry_rescheduled events, where it carries the entry's timing.
  data: TimelineEventData

  /// Files attached to the event's recording, when it has any. Heterogeneous:
  /// an upload-kind recording contributes its full Upload shape, while other
  /// recordings contribute rich-text attachment/blob partials. Modeled as an
  /// optional-field superset so a single element type decodes either variant;
  /// consumers should treat the per-variant fields as present-or-absent.
  attachments: TimelineAttachmentList
}

/// Schedule-entry timing carried on schedule_entry_* timeline events. starts_at
/// and ends_at are date-or-timestamp: a full ISO 8601 timestamp for timed
/// entries, or a bare date (YYYY-MM-DD) when all_day is true. Modeled as
/// ISO8601DateOrTimestamp (mirroring ScheduleEntry): no date format, so both
/// forms decode, and Go and Rust read them as FlexibleTime, the other SDKs as
/// strings (SPEC.md §10, Date/Time Fields).
structure TimelineEventData {
  /// Whether the entry is all-day. BC3 emits all three members unconditionally
  /// whenever the data object is present (schedule_entry_* events), so they are
  /// required within this struct.
  @required
  all_day: Boolean
  @required
  starts_at: ISO8601DateOrTimestamp
  @required
  ends_at: ISO8601DateOrTimestamp
}

list TimelineAttachmentList {
  member: TimelineAttachment
}

/// A single timeline-event attachment. This is an optional-field superset over
/// two wire variants — a full Upload recording (upload-kind recordings, rendered
/// by BC3's uploads/_upload partial: the complete recording projection + rich-
/// text description + the upload body) and a rich-text attachment/blob partial
/// (all other recordings) — so one element type decodes either. Every field is
/// optional; a given instance populates only the fields of the variant it
/// represents. The upload-recording variant enumerates the full documented
/// projection so no documented field is silently dropped on decode.
structure TimelineAttachment {
  /// Attachment or upload-recording id.
  id: Long

  // ----- shared by both variants -----
  /// MIME type of the file.
  content_type: String
  /// Size of the file in bytes.
  byte_size: Long
  /// Original filename.
  filename: String
  /// Authenticated download URL for the file.
  @basecampAuthRoutableUrl
  download_url: String
  /// Pixel width; null for non-image blobs and may be float-spelled (1024.0).
  width: Integer
  /// Pixel height; null for non-image blobs and may be float-spelled (1024.0).
  height: Integer

  // ----- upload-recording variant (full uploads/_upload projection) -----
  /// Recording type, e.g. "Upload" (upload-recording variant).
  type: String
  /// Title of the upload recording.
  title: String
  /// Publication status of the upload recording (e.g. "active").
  status: String
  /// Whether the recording inherits its status from its parent.
  inherits_status: Boolean
  /// When the upload recording was created.
  created_at: ISO8601Timestamp
  /// When the upload recording was last updated.
  updated_at: ISO8601Timestamp
  /// API URL of the upload recording.
  url: String
  /// Web URL of the upload recording.
  app_url: String
  /// Personal bookmark toggle URL for the current user.
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  /// Subscription URL; present only when the recording is subscribable.
  @basecampLink(kind: "Subscription")
  subscription_url: String
  /// Number of comments on the recording.
  comments_count: Integer
  /// API URL for the recording's comments.
  comments_url: String
  /// Number of boosts on the recording.
  boosts_count: Integer
  /// API URL for the recording's boosts.
  boosts_url: String
  /// Position within its parent; present only when the recording is positioned.
  position: Integer
  /// The recording's parent (message board, todolist, vault, …).
  parent: RecordingParent
  /// The bucket (project) the recording lives in.
  bucket: TodoBucket
  /// The person who created the recording.
  creator: Person
  /// Rich-text description of the upload (HTML), when present.
  description: UploadDescription
  /// Rich-text attachments referenced by the description.
  description_attachments: RichTextAttachmentList
  /// Web download URL (upload-recording variant).
  app_download_url: String
  /// Whether the upload recording is visible to clients.
  visible_to_clients: Boolean

  // ----- rich-text attachment/blob variant -----
  /// Signed global id of the attachable (attachment variant).
  attachable_sgid: String
  /// Signed global id of the attachment (attachment variant).
  sgid: String
  /// URL to poll attachment processing status (attachment variant).
  status_url: String
  /// Caption text, if any (attachment variant).
  caption: String
  /// Storage key of the underlying blob (attachment variant).
  key: String
  /// Whether the blob can be previewed (attachment variant).
  previewable: Boolean
  /// Full-size preview URL (attachment variant).
  preview_url: String
  /// Thumbnail preview URL (attachment variant).
  thumbnail_url: String
}

// ===== Reports Shapes =====

// ----- Upcoming schedule: the report's own reduced calendar projection -----
//
// GetUpcomingSchedule is the only operation that renders
// `app/views/api/schedules/calendar/`. Those partials are narrower than the
// per-resource ones and are NOT interchangeable with them, so this report gets
// its own shape family rather than borrowing ScheduleEntry / Todo / TodoBucket /
// TodoParent / Person. Modeling it the other way is what made a populated
// response undecodable in Swift: the calendar entry partial omits members
// ScheduleEntry marks @required, plus the nested `bucket.type`.

list UpcomingScheduleEntryList {
  member: UpcomingScheduleEntry
}

/// One schedule entry as the upcoming-schedule report renders it.
///
/// This is NOT the ScheduleEntry projection. BC3 renders this report through
/// `app/views/api/schedules/calendar/_entry.json.jbuilder`, a purpose-built
/// calendar partial, while GetScheduleEntry, GetScheduleEntryOccurrence,
/// ListScheduleEntries, CreateScheduleEntry and ReplaceScheduleEntry all render
/// `schedules/entries/_entry.json.jbuilder` on top of the shared recording
/// partial. The calendar partial does not render `recordings/_recording` at
/// all — it writes its own keys — so relative to ScheduleEntry it drops
/// `created_at`, `updated_at`, `title`, `inherits_status`,
/// `description_attachments`, `description`, `bookmark_url`,
/// `subscription_url`, `comments_url`, `join_url`, `boosts_count` and
/// `boosts_url`, narrows `bucket` to id + name and `parent` to id + title, and
/// adds `recurring`, which no other schedule-entry projection emits.
///
/// Every member here but `highlighted` is @required because the partial emits
/// every key unconditionally: there is no `if` in it. `highlighted` is the one
/// a server can lack (see it below).
structure UpcomingScheduleEntry {
  @required
  id: ScheduleEntryId
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  /// The entry's own Basecamp API URL. Unlike the ScheduleEntry projection,
  /// this report never carries the entry's join link, so `url` here has no
  /// `join_url` sibling to be confused with.
  @required
  url: String
  @required
  app_url: String
  /// Always the literal string "ScheduleEntry" — the calendar partial hardcodes
  /// it rather than deriving it from the recordable, so an occurrence reads
  /// back as "ScheduleEntry" too, not "Schedule::Entry::Occurrence".
  @required
  type: String
  @required
  summary: ScheduleEntrySummary
  /// Whether the entry occupies whole days rather than a time range.
  /// Discriminates the two renderings of starts_at/ends_at below.
  @required
  all_day: Boolean
  /// Whether the entry is highlighted on its schedule. An occurrence reports
  /// its recurring entry's highlight: the report renders a copy of the entry's
  /// recordable for each occurrence, as GetScheduleEntryOccurrence does.
  ///
  /// BC3 #14912 added it to the calendar partial. A server without that change
  /// omits the key, so it is optional rather than @required: a missing
  /// @required member fails a strict decoder on the whole response, which is
  /// how this report became undecodable in Swift before (#635). Read an absent
  /// value as unknown, not as false.
  highlighted: Boolean
  /// Whether the entry repeats. Emitted only by this partial —
  /// `recording.schedule_entry.recurring?`, i.e. whether the entry carries a
  /// recurrence schedule.
  ///
  /// It also discriminates the two envelope arrays: BC3 selects
  /// `schedule_entries` with `recurrence_schedule: nil` and
  /// `recurring_schedule_entry_occurrences` with `recurrence_schedule` NOT
  /// NULL, so this reads false throughout the first array and true throughout
  /// the second.
  @required
  recurring: Boolean
  /// A date for an all-day entry and a full timestamp for a timed one —
  /// `starts_at_date_or_time`, the same rendering ScheduleEntry documents.
  /// Treat it as opaque and round-trip it verbatim; the all_day sibling
  /// discriminates.
  @required
  starts_at: ISO8601DateOrTimestamp
  /// See starts_at for the date-vs-timestamp rendering.
  @required
  ends_at: ISO8601DateOrTimestamp
  @required
  creator: UpcomingSchedulePerson
  /// Everyone attending. Present and possibly empty, never absent.
  @required
  participants: UpcomingSchedulePersonList
  @required
  bucket: UpcomingScheduleBucket
  /// Comments on the entry — or, for an occurrence, on that occurrence.
  @required
  comments_count: Integer
  /// The schedule the entry belongs to: id and title only, the same shape an
  /// assignable's `parent` takes. A project can hold more than one schedule,
  /// and this is what tells their entries apart; `bucket` names only the
  /// project. The partial writes `json.(recording.parent, :id, :title)`
  /// unconditionally, and a schedule entry's recording is always filed under
  /// its schedule. BC3 has sent it since 3ebbaf29015.
  ///
  /// Declared last, after the wire order, so the members the last release had
  /// keep their positions in Kotlin's constructor, `copy` and `componentN`.
  /// Kotlin places the optional `highlighted`, new in the same release, after it.
  @required
  parent: UpcomingAssignableParent
}

/// The project an upcoming-schedule item belongs to: id and name only.
///
/// Both calendar partials write `json.(recording.bucket, :id, :name)`, so this
/// is TodoBucket minus `type`. That missing `type` is the first key a strict
/// decoder reaches on a populated response, ahead of any of the top-level
/// members the calendar entry partial drops.
structure UpcomingScheduleBucket {
  @required
  id: ProjectId
  @required
  name: String
}

list UpcomingSchedulePersonList {
  member: UpcomingSchedulePerson
}

/// A person as the calendar partials render them: id, name and avatar only.
///
/// `schedules/calendar/_person.json.jbuilder` delegates to
/// `people/_person_minimal.json.jbuilder`, the same three-key partial that
/// MyAssignmentAssignee and OutOfOfficePerson already model separately from the
/// full Person projection. Reusing Person here would decode — its only
/// @required members are id and name — but would advertise two dozen members
/// this report never sends.
structure UpcomingSchedulePerson {
  @required
  id: PersonId
  @required
  name: PersonName
  @required
  avatar_url: AvatarUrl
}

list UpcomingAssignableList {
  member: UpcomingAssignable
}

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
structure UpcomingAssignable {
  @required
  id: Long
  @required
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  /// The item's own Basecamp API URL.
  @required
  url: String
  @required
  app_url: String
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
  starts_on: ISO8601Date
  /// The item's due date, `null` when it has none. Optional-and-nullable for
  /// the same reason as starts_on.
  due_on: ISO8601Date
  /// The item's kind, LOWERCASE and singular: "todo", "card" or "step".
  /// `short_recordable_name` demodulizes and downcases the recordable class,
  /// so this does not match the CamelCase `type` other recording projections
  /// carry.
  @required
  type: String
  /// The item's text — `recordable.title`. Spelled `content`, not `title`:
  /// this partial names it after the Todo/Card content attribute rather than
  /// the recording's title.
  @required
  content: String
  /// Present and possibly empty, never absent.
  @required
  assignees: UpcomingSchedulePersonList
  @required
  bucket: UpcomingScheduleBucket
  @required
  parent: UpcomingAssignableParent
  /// Where to POST/PUT the item's completion.
  ///
  /// Only the to-do branch is an absolute URL: BC3 renders
  /// `completion_bucket_todo_url` for a to-do and
  /// `bucket_step_completions_path` for everything else, and a `_path` helper
  /// emits no host. Resolve this against the account base rather than assuming
  /// it is absolute.
  @required
  completion_url: String
  @required
  completed: Boolean
  /// Whether the item repeats.
  @required
  repeating: Boolean
  /// Who completed the item and when. The partial's one conditional key —
  /// emitted only when the recording actually has a completion, so it is
  /// absent (not null) on an incomplete item.
  completion: UpcomingAssignableCompletion
  @required
  comments_count: Integer
}

/// What an upcoming-schedule item is filed under: id and title only, with no
/// `type`, `url` or `app_url`.
///
/// For an assignable, the to-do list, card column or parent to-do. Its title
/// is not always the parent's own: for a to-do inside a grouped list,
/// `todolist_or_group_title` folds in the grandparent list's title as
/// "List: Group".
///
/// For a schedule entry or recurring occurrence, the schedule, under its own
/// title.
structure UpcomingAssignableParent {
  @required
  id: Long
  @required
  title: String
}

/// When an assignable was completed and by whom.
structure UpcomingAssignableCompletion {
  @required
  created_at: ISO8601Timestamp
  @required
  creator: UpcomingSchedulePerson
}

// ===== Search Shapes =====

@documentation("best_match|recency")
string SearchSortField

@documentation("last_7_days|last_30_days|last_90_days|last_12_months|custom|forever")
string SearchSinceField

list SearchTypeNameList {
  member: String
}

list SearchBucketIdList {
  member: ProjectId
}

list SearchCreatorIdList {
  member: PersonId
}

list SearchResultList {
  member: SearchResult
}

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
structure SearchResult {
  /// The recording id. Optional only because the file-attachment branch
  /// (`searches/_attachment.json.jbuilder`) skips the recording envelope and
  /// emits none of the top-level id/title/type/url/app_url keys; every other
  /// branch emits all five.
  id: Long
  status: String
  visible_to_clients: Boolean
  created_at: ISO8601Timestamp
  updated_at: ISO8601Timestamp
  /// See `id` — omitted by the file-attachment branch, emitted by every other
  /// branch.
  title: String
  inherits_status: Boolean
  /// See `id` — omitted by the file-attachment branch, emitted by every other
  /// branch. A file-attachment hit is therefore recognizable by the absence
  /// of this key (its file keys, `filename` through `app_download_url`, are
  /// the positive signal).
  type: String
  /// See `id` — omitted by the file-attachment branch, emitted by every other
  /// branch.
  url: String
  /// See `id` — omitted by the file-attachment branch, emitted by every other
  /// branch.
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  /// Subscription URL, emitted by the common recording envelope for any
  /// subscribable result — kanban lists and gauge needles among the special
  /// branches, plus subscribable generic-branch types (messages, todos, …).
  @basecampLink(kind: "Subscription")
  subscription_url: String

  /// URL of the Bubble Up record for this recording (BC5 addition). Optional
  /// here because this is a polymorphic projection:
  /// `recordings/_recording.json.jbuilder` emits the key only when the caller
  /// passes `local_assigns[:bubbleupable]`, and `todolists/_todolist` is the
  /// only partial that does. So a Todolist-shaped instance carries it and the
  /// other recording types do not.
  @basecampLink(kind: "BubbleUp")
  bubble_up_url: String
  parent: RecordingParent
  bucket: RecordingBucket
  creator: Person
  /// Always present, always null. `api/searches/show.json.jbuilder` renders the
  /// recording's own partial and then unconditionally overwrites `content` with
  /// `nil` to strip the large HTML body out of the search payload. The key is
  /// therefore guaranteed present on every result — required — and its value is
  /// guaranteed null. Read `plain_text_content` instead.
  ///
  /// BC3 also renders `content_version` on a message or document result. It is
  /// left out here on purpose: a version vouches for the content read with it,
  /// and a result carries none. Read the message or document before updating it.
  @required
  content: String
  /// Always present, always null — the description-attribute counterpart to
  /// `content`. Read `plain_text_description` instead.
  @required
  description: String
  /// A highlighted, truncated excerpt of the recording's content — **not** plain
  /// text despite the name. `excerpt_and_highlight_matches` converts the rich
  /// text with `to_plain_text`, escapes it with `html_escape_once`, then wraps
  /// each query match in `<mark class="circled-text"><span></span>…</mark>` and
  /// truncates the result to 300 characters. Treat it as an HTML fragment.
  ///
  /// Optional and non-nullable: emitted only when the underlying recordable
  /// responds to `content`, so a result whose type has no content attribute
  /// omits the key entirely rather than sending null.
  plain_text_content: String
  /// The description-attribute counterpart to `plain_text_content`, with the
  /// same highlighting, escaping, and 300-character truncation. Optional and
  /// non-nullable — omitted when the recordable has no description attribute.
  plain_text_description: String
  /// Rich-text companion arrays carried through the polymorphic search
  /// projection. A given result is one recording type, so it carries only
  /// the array matching its rich-text attribute (`content_attachments` for a
  /// Comment/Message, `description_attachments` for a Todo); a webhook-sourced
  /// result carries neither. Optional (no `@required`), non-nullable.
  content_attachments: RichTextAttachmentList
  /// See `content_attachments` — the description-attribute companion array.
  description_attachments: RichTextAttachmentList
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
  attachments: SearchResultAttachmentList
  subject: String

  // ----- chat-line branch (chats/lines/_line + per-kind partials) -----

  /// Boost count, emitted by the recording envelope when the branch passes
  /// `boostable` — chat lines and gauge needles.
  boosts_count: Integer
  /// See `boosts_count` — the companion URL.
  boosts_url: String
  /// Language of a code chat line (`chats/lines/_code.json.jbuilder`);
  /// validated present on the model, so never null when the key is emitted.
  language: String
  /// Image URL of a soundtracked (play-kind) chat line whose sound carries an
  /// image; such a line emits `image_url` in place of `content`.
  image_url: String
  /// Sound URL of a play-kind chat line; always emitted for that kind.
  sound_url: String
  /// The ID of the line a chat-line reply quotes (BC3 #14407).
  original_id: CampfireLineId
  /// The line a chat-line reply quotes, with `plain_text_content` added by
  /// `searches/_chat_line.json.jbuilder`. Absent once the quoted line is
  /// deleted.
  original: CampfireLineOriginal

  // ----- kanban-list branch (kanban/lists/_list.json.jbuilder) -----

  /// Everyone subscribed to the kanban list, as full Person projections.
  subscribers: PersonList
  /// Color of a kanban list, gauge needle, to-do list or Docs & Files item.
  /// Emitted unconditionally by those partials with a null value when unset, so
  /// it is nullable (the enhance pass layers `nullable: true` onto the OpenAPI).
  color: String
  /// Number of cards in the kanban list.
  cards_count: Integer
  /// Number of cards archived in the kanban list, on hold included
  /// (BC3 #14599).
  archived_cards_count: Integer
  /// Comment count of a kanban list, card or gauge needle (branch-partial key,
  /// singular `comment_count` — distinct from the envelope's
  /// `comments_count`, which a card and a needle also carry).
  comment_count: Integer
  /// API URL of the kanban list's cards.
  cards_url: String
  /// The kanban list's on-hold section, when present — the same shape the
  /// card-table column endpoints return.
  on_hold: CardColumnOnHold

  // ----- gauge-needle branch (gauges/needles/_needle.json.jbuilder) -----

  /// Comment count, emitted by the recording envelope when the branch passes
  /// `commentable` — gauge needles among the special branches, plus
  /// commentable generic-branch types.
  comments_count: Integer
  /// See `comments_count` — the companion URL.
  comments_url: String
  /// Position of the result. Two emitters share the key: the recording
  /// envelope emits list position for positioned recordings (kanban lists
  /// among the special branches), and the gauge-needle branch overwrites it
  /// with the needle's own 0–100 gauge position.
  position: Integer

  // ----- file-attachment branch (searches/_attachment.json.jbuilder) -----

  /// Filename of a file-attachment hit. This and the following file keys are
  /// emitted only by the file-attachment branch — the one branch that omits
  /// the id/title/type/url/app_url envelope keys.
  filename: String
  /// MIME type of a file-attachment hit.
  content_type: String
  /// Size in bytes of a file-attachment hit.
  byte_size: Long
  /// Whether the file can be previewed.
  previewable: Boolean
  /// Pixel width, emitted only when the file is previewable. May be
  /// float-spelled (`1024.0`) and nullable, like every other blob dimension —
  /// see `RichTextAttachment.width` for the cross-SDK typing note.
  width: Integer
  /// See `width` — same conditional emission and nullable/float-spelled
  /// behavior.
  height: Integer
  /// Full-size preview URL of a file-attachment hit.
  preview_url: String
  /// Thumbnail URL of a file-attachment hit.
  thumbnail_url: String
  /// Authenticated download URL of a file-attachment hit.
  @basecampAuthRoutableUrl
  download_url: String
  /// Web (app-host) download URL of a file-attachment hit.
  app_download_url: String

  // ----- generic-branch recordables (each through its own partial) -----

  /// Whether a to-do, card or subtask is done, or every to-do in a to-do list
  /// is. Absent on every other type of result.
  completed: Boolean
  /// Whether a schedule entry is all-day. Absent on every other type of result.
  all_day: Boolean
  /// When a schedule entry starts: a date for an all-day entry, else a
  /// timestamp, as ScheduleEntry's `starts_at` describes. Absent on every other
  /// type of result.
  starts_at: ISO8601DateOrTimestamp
  /// When a schedule entry ends. See `starts_at`.
  ends_at: ISO8601DateOrTimestamp
  /// Number of documents directly in a folder. Absent on every other type of
  /// result, like the two counts below. The three are not everything in the
  /// folder: Google documents and cloud files have no count of their own.
  documents_count: Integer
  /// Number of uploads directly in a folder. See `documents_count`.
  uploads_count: Integer
  /// Number of folders directly in a folder. See `documents_count`.
  vaults_count: Integer

  /// A schedule entry's title, as ScheduleEntry's `summary`; null when the entry
  /// has none. Absent on every other type of result.
  summary: String
  /// A to-do list's name, the same text as its `title`. Absent on every other
  /// type of result.
  name: String

  /// A message's category (type), when the message is filed under one. Absent on
  /// every other type of result.
  category: RecordingCategory
}

list SearchResultAttachmentList {
  member: SearchResultAttachment
}

/// A file attached to a search result, in either of two wire shapes.
///
/// This is an optional-field superset over the two variants the search
/// projection emits (the TimelineAttachment approach): the rich-text
/// attachment/blob shape rendered through `attachments/_attachment` +
/// `blobs/_blob` — the same emitters `RichTextAttachment` models — and the
/// aggregate a chat upload line builds inline in
/// `chats/lines/_upload.json.jbuilder`: a `title` and `url` over the same
/// `blobs/_blob` fields, since BC3 #14763. Only four keys are `@required`,
/// the ones both variants sent before that; `id`, `sgid` and `caption`
/// identify the rich-text variant, `title` and `url` the upload line.
structure SearchResultAttachment {
  /// Original filename (both variants).
  @required
  filename: String
  /// MIME type of the file (both variants).
  @required
  content_type: String
  /// Size of the file in bytes (both variants).
  @required
  byte_size: Long
  /// Authenticated download URL for the file (both variants).
  @required
  @basecampAuthRoutableUrl
  download_url: String

  // ----- rich-text attachment and blob fields -----

  /// Attachment id (rich-text variant).
  id: Long
  /// Signed global id of the attachment (rich-text variant).
  sgid: String
  /// Whether the blob can be previewed (both variants).
  previewable: Boolean
  /// Full-size preview URL (both variants).
  preview_url: String
  /// Thumbnail URL (both variants).
  thumbnail_url: String
  /// Pixel width (both variants) — null for non-image blobs and may be
  /// float-spelled (`1024.0`); see `RichTextAttachment.width`.
  width: Integer
  /// See `width` (both variants).
  height: Integer

  // ----- chat upload-line variant -----

  /// Title of the attachment recording (chat upload-line variant).
  title: String
  /// Browser preview URL of the blob (chat upload-line variant).
  url: String

  /// The caption its author gave the file, null without one (rich-text
  /// variant).
  caption: String
}

structure SearchMetadata {
  @required
  recording_search_types: SearchTypeList
  @required
  file_search_types: SearchTypeList
  @required
  default_creator_label: String
  @required
  default_bucket_label: String
  @required
  default_circle_label: String
  @required
  default_file_type_label: String
  @required
  default_type_label: String
}

list SearchTypeList {
  member: SearchType
}

/// A selectable search filter option. `key` is the value passed back as a
/// filter parameter (null represents the default "everything" option); `value`
/// is the human-readable label.
structure SearchType {
  /// Always present on the wire; `null` for the default "everything" option.
  /// `@required` models the presence; nullability of the value is layered on in
  /// the OpenAPI (smithy-build.json jsonAdd -> type: ["string", "null"]) since
  /// Smithy has no native required-and-nullable.
  @required
  key: String
  @required
  value: String
}

// ===== Template Shapes =====

long TemplateId
long ConstructionId

@documentation("active|archived|trashed")
string TemplateStatus

list TemplateList {
  member: Template
}

structure Template {
  @required
  id: TemplateId
  status: ProjectStatus
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  name: String
  description: String
  url: String
  app_url: String
  dock: DockItemList
}

structure ProjectConstruction {
  @required
  id: ConstructionId
  @required
  status: ProjectConstructionStatus
  url: String
  project: Project
}

// ===== To-do List Template Library Shapes =====

long TemplateLibraryCopyId

structure TemplateLibraryTodolists {
  @required
  bucket: RecordingBucket

  @required
  todoset: RecordingParent

  @required
  todolists: TodolistList
}

structure TemplateLibraryCardTables {
  @required
  bucket: RecordingBucket

  /// The container holding the card table templates, `null` until the first one
  /// is created. Required-and-nullable is layered on in the OpenAPI, as for
  /// Wormhole.destination_url, since Smithy cannot spell it.
  @required
  kanban_boardset: RecordingParent

  /// Active templates in title order, as recording projections: read one through
  /// GetCardTable to see its columns.
  @required
  card_tables: RecordingList
}

structure TemplateLibraryCopy {
  @required
  id: TemplateLibraryCopyId

  @required
  status: FilingStatus

  @required
  source_recording_id: RecordingId

  @required
  destination_parent_id: RecordingId

  @required
  url: String

  /// The copied to-do list.
  destination_todolist: Todolist

  /// The copied card table. Exactly one destination is present once the copy
  /// completes, according to the kind copied, and neither before.
  destination_card_table: CardTable
}

// ===== Filing Shapes =====

long FilingId

/// Progress of an asynchronous move, copy, template-library copy or
/// templatification: each answers with its Filing. Values from bc3
/// app/models/filing.rb (`enum :status`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum FilingStatus {
    PENDING = "pending"
    PROCESSING = "processing"
    COMPLETED = "completed"
    FAILED = "failed"
}

@documentation("Move|Copy")
string FilingType

/// A move or copy of a recording into another project, as MoveRecording,
/// CopyRecording and GetFiling answer it.
structure Filing {
  @required
  id: FilingId

  @required
  status: FilingStatus

  @required
  type: FilingType

  @required
  source_recording_id: RecordingId

  /// The filing's own API URL, for polling.
  @required
  url: String

  /// The recording the move or copy made. Present only once the filing is
  /// completed.
  destination_recording: FilingDestinationRecording
}

structure FilingDestinationRecording {
  @required
  id: RecordingId

  /// The recordable type, such as `Kanban::Card`, `Todo` or `Message`.
  @required
  type: RecordingType

  @required
  url: String

  @required
  app_url: String
}

list TemplateLibraryConfirmationPersonList {
  member: TemplateLibraryConfirmationPerson
}

structure TemplateLibraryConfirmationPerson {
  @required
  id: PersonId

  @required
  @basecampSensitive(category: "pii", redact: true)
  name: PersonName

  @required
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl
}

/// The copy requires confirmation before granting destination-project access
/// to people referenced by the template.
@error("client")
@httpError(422)
structure PeopleConfirmationRequiredError {
  @required
  error: String

  @required
  people: TemplateLibraryConfirmationPersonList
}

long TemplatificationId

/// The record of templatifying a recording into the library. Carries no
/// destination parent, unlike a copy: the destination is always the library.
structure Templatification {
  @required
  id: TemplatificationId

  @required
  status: FilingStatus

  @required
  source_recording_id: RecordingId

  @required
  url: String

  /// Exactly one destination is present once the save completes, according to
  /// the kind saved, and neither before.
  destination_todolist: Todolist

  destination_card_table: CardTable
}

// ===== Tool Shapes =====

long ToolId

// The dock-tool projection is the bare recordings/recording partial:
// api/docks/tools/show.json.jbuilder renders it and adds nothing. Every member
// below through `creator` is a key that partial emits; the sibling dock-tool
// projections (Todoset, MessageBoard, Schedule, Questionnaire, Vault) render
// the same partial through a recordable-specific wrapper and model the same
// envelope. The two trailing members, `name` and `enabled`, are the exception:
// the partial emits neither, and they survive only because #650 relaxed them
// rather than removing them. Their doc comments say so.
structure Tool {
  @required
  id: ToolId
  status: RecordingStatus
  @required
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  title: String
  @required
  inherits_status: Boolean
  /// The tool's recordable type, e.g. `Chat::Transcript`, `Todoset`, `Vault`.
  @required
  type: String
  url: String
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  /// Absent for tool types that are not subscribable.
  @basecampLink(kind: "Subscription")
  subscription_url: String
  /// Emitted only for a positioned recording. For a docked tool that makes an
  /// absent position the disabled signal — disabling removes the tool from the
  /// dock without deleting it. Positioning is independent of dockedness, so
  /// this does not generalize: a nested vault is not docked and is positioned.
  position: Integer
  /// Absent for a docked tool. Present only for a nested recording reachable
  /// through this route: the dock-tool lookup scopes by recordable type, so a
  /// vault nested inside another vault resolves here and is not docked.
  parent: RecordingParent
  bucket: RecordingBucket
  @required
  creator: Person

  /// Not emitted by this projection. The dock array on a project
  /// (`DockItem$name`) carries the tool's slug; this key is absent from every
  /// GetTool/CreateTool/UpdateTool response.
  name: String

  /// Not emitted by this projection. The dock array on a project
  /// (`DockItem$enabled`) is the authoritative enabled flag; on a docked tool's
  /// own response, an absent `position` is the equivalent signal.
  enabled: Boolean
}

// ===== Lineup Marker Shapes =====

long MarkerId

structure LineupMarker {
  @required
  id: MarkerId
  @required
  name: String
  @required
  date: ISO8601Date
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
}

// =============================================================================
// BATCH 12: Boosts
// =============================================================================

// ===== Boost Operations =====

long BoostId

/// List boosts on a recording
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/boosts.json")
operation ListRecordingBoosts {
  input: ListRecordingBoostsInput
  output: ListRecordingBoostsOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ListRecordingBoostsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListRecordingBoostsOutput {
  boosts: BoostList
}

/// List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/events/{eventId}/boosts.json")
operation ListEventBoosts {
  input: ListEventBoostsInput
  output: ListEventBoostsOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure ListEventBoostsInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  @httpLabel
  eventId: EventId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListEventBoostsOutput {
  boosts: BoostList
}

/// Get a single boost
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/boosts/{boostId}")
@basecampResourceRoute(kind: "Boost", paths: ["buckets/{bucketId}/boosts/{boostId}"])
operation GetBoost {
  input: GetBoostInput
  output: GetBoostOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetBoostInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  boostId: BoostId
}

structure GetBoostOutput {
  boost: Boost
}

/// Create a boost on a recording
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/boosts.json", code: 201)
operation CreateRecordingBoost {
  input: CreateRecordingBoostInput
  output: CreateRecordingBoostOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateRecordingBoostInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  @length(max: 16)
  content: String
}

structure CreateRecordingBoostOutput {
  boost: Boost
}

/// Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/events/{eventId}/boosts.json", code: 201)
operation CreateEventBoost {
  input: CreateEventBoostInput
  output: CreateEventBoostOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateEventBoostInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  @httpLabel
  eventId: EventId

  @required
  @length(max: 16)
  content: String
}

structure CreateEventBoostOutput {
  boost: Boost
}

/// Replace the content of a boost. Only the boost's creator may update it: an
/// admin updating someone else's boost gets 403 Forbidden, as does any caller
/// when comments are closed on the boosted recording. A boost on a deleted
/// recording, or in another account, answers 404. A missing or invalid
/// `content` answers a bodiless 422. There is no bucket-scoped route.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/boosts/{boostId}")
operation UpdateBoost {
  input: UpdateBoostInput
  output: UpdateBoostOutput
  errors: [NotFoundError, BareValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateBoostInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  boostId: BoostId

  @required
  @length(max: 16)
  content: String
}

structure UpdateBoostOutput {
  boost: Boost
}

/// Delete a boost
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/boosts/{boostId}", code: 204)
operation DeleteBoost {
  input: DeleteBoostInput
  output: DeleteBoostOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteBoostInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  boostId: BoostId
}

structure DeleteBoostOutput {}

// ===== Boost Shapes =====

list BoostList {
  member: Boost
}

structure Boost {
  @required
  id: BoostId
  content: String
  @required
  created_at: ISO8601Timestamp
  booster: Person
  // The boosted recording on the feeds that embed it (my/boosts); absent on
  // the per-recording boosts list. Kept as the shared RecordingParent
  // (unchanged public type) so this additive coverage does not break existing
  // Boost callers; RecordingParent carries an optional `bucket` so a
  // feed-embedded boost keeps its project context.
  recording: RecordingParent
}

// =============================================================================
// BATCH 13 - Account
// =============================================================================

// ===== Account Operations =====

/// Get the account for the current access token
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/account.json")
operation GetAccount {
  input: GetAccountInput
  output: GetAccountOutput
  errors: [UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetAccountInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetAccountOutput {

  account: Account
}

/// Rename the current account. Only account owners can use this endpoint.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/account/name.json")
operation UpdateAccountName {
  input: UpdateAccountNameInput
  output: UpdateAccountNameOutput
  errors: [BadRequestError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure UpdateAccountNameInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  name: String
}

structure UpdateAccountNameOutput {

  account: Account
}

/// Remove the account logo. Only administrators and account owners can use this endpoint.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/account/logo.json", code: 204)
operation RemoveAccountLogo {
  input: RemoveAccountLogoInput
  output: RemoveAccountLogoOutput
  errors: [ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure RemoveAccountLogoInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure RemoveAccountLogoOutput {}

/// Upload or replace the account logo.
/// Accepted formats: PNG, JPEG, GIF, WebP, AVIF, HEIC. Maximum 5 MB.
/// Owners and admins only.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampMultipart(field: "logo")
@http(method: "PUT", uri: "/{accountId}/account/logo.json", code: 204)
operation UpdateAccountLogo {
  input: UpdateAccountLogoInput
  output: UpdateAccountLogoOutput
  errors: [ValidationError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure UpdateAccountLogoInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpPayload
  data: Blob
}

structure UpdateAccountLogoOutput {}

// ===== Account Shapes =====

structure Account {
  @required
  id: Long
  @required
  name: String
  owner_name: String
  active: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  trial: Boolean
  trial_ends_on: ISO8601Date
  frozen: Boolean
  paused: Boolean
  limits: AccountLimits
  subscription: AccountSubscription
  settings: AccountSettings
  logo: AccountLogo
}

structure AccountLimits {
  can_create_projects: Boolean
  can_pin_projects: Boolean
  can_create_users: Boolean
  can_upload_files: Boolean

  /// Whether the plan can archive projects and put them in the trash. When
  /// false, ArchiveProject answers 403, and TrashProject deletes the project
  /// permanently.
  can_archive_and_trash_projects: Boolean
}

structure AccountSubscription {
  short_name: String
  proper_name: String
  project_limit: Integer
  teams: Boolean
  clients: Boolean
  templates: Boolean
  logo: Boolean
  timesheet: Boolean
}

structure AccountSettings {
  company_hq_enabled: Boolean
  teams_enabled: Boolean
  projects_enabled: Boolean
}

structure AccountLogo {
  url: String
}

// =============================================================================
// BATCH 14 - Gauges
// =============================================================================

// ===== Gauge Operations =====

/// List gauges across all projects the authenticated user has access to.
/// Gauges are sorted by risk level (red, yellow, green), then alphabetically.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/reports/gauges.json")
@basecampResourceRoute(kind: "Gauges", queryFilters: true)
operation ListGauges {
  input: ListGaugesInput
  output: ListGaugesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListGaugesInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Comma-separated list of project IDs. When provided, results are returned
  /// in the order specified instead of by risk level.
  @httpQuery("bucket_ids")
  bucket_ids: String

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListGaugesOutput {

  gauges: GaugeList
}

/// List gauge needles for a project, ordered newest first.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/projects/{projectId}/gauge/needles.json")
operation ListGaugeNeedles {
  input: ListGaugeNeedlesInput
  output: ListGaugeNeedlesOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListGaugeNeedlesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListGaugeNeedlesOutput {

  needles: GaugeNeedleList
}

/// Get a gauge needle by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/gauge_needles/{needleId}")
@basecampResourceRoute(kind: "GaugeNeedle", paths: ["projects/{bucketId}/gauge/needles/{needleId}"])
operation GetGaugeNeedle {
  input: GetGaugeNeedleInput
  output: GetGaugeNeedleOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetGaugeNeedleInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  needleId: GaugeNeedleId
}

structure GetGaugeNeedleOutput {

  needle: GaugeNeedle
}

/// Create a gauge needle (progress update) for a project
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/projects/{projectId}/gauge/needles.json", code: 201)
operation CreateGaugeNeedle {
  input: CreateGaugeNeedleInput
  output: CreateGaugeNeedleOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateGaugeNeedleInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  @required
  gauge_needle: GaugeNeedlePayload

  /// Who to notify: "everyone", "default" (the project's existing
  /// subscribers), or "custom" (the people in `subscriptions`). Omit for
  /// nobody: bc3 defaults `notify` to "custom", which with no `subscriptions`
  /// notifies no one, and any unrecognized value (`Subscribers#find_subscribers`
  /// accepts exactly these three) falls through to nobody as well.
  notify: String

  /// Array of people IDs to notify (only used when notify is "custom")
  subscriptions: PersonIdList
}

structure GaugeNeedlePayload {
  /// Position of the needle (0-100)
  @required
  position: Integer

  /// Status color: green (default), yellow, or red
  color: String

  /// Rich text (HTML) description of the progress update
  description: String
}

structure CreateGaugeNeedleOutput {

  needle: GaugeNeedle
}

/// Update a gauge needle's description. Position and color are immutable.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/gauge_needles/{needleId}")
operation UpdateGaugeNeedle {
  input: UpdateGaugeNeedleInput
  output: UpdateGaugeNeedleOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateGaugeNeedleInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  needleId: GaugeNeedleId

  /// Required by bc3, not just by convention: `Gauges::NeedlesController#needle_params`
  /// opens with `params.require(:gauge_needle)`, so a body without the wrapper
  /// is a 400, not a no-op update. Same rule as CreateGaugeNeedle.
  @required
  gauge_needle: GaugeNeedleUpdatePayload
}

structure GaugeNeedleUpdatePayload {
  /// Rich text (HTML) description. Required: it is the only member bc3's
  /// update accepts (`needle_params.except(:color, :position)`), and
  /// `params.require(:gauge_needle)` rejects an empty wrapper as missing, so a
  /// payload without it is the same 400 as no wrapper at all.
  @required
  description: String
}

structure UpdateGaugeNeedleOutput {

  needle: GaugeNeedle
}

/// Destroy a gauge needle
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/gauge_needles/{needleId}", code: 204)
operation DestroyGaugeNeedle {
  input: DestroyGaugeNeedleInput
  output: DestroyGaugeNeedleOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DestroyGaugeNeedleInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  needleId: GaugeNeedleId
}

structure DestroyGaugeNeedleOutput {}

/// Enable or disable the gauge for a project. Only project admins can toggle gauges.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/projects/{projectId}/gauge.json")
operation ToggleGauge {
  input: ToggleGaugeInput
  output: ToggleGaugeOutput
  errors: [NotFoundError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure ToggleGaugeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  projectId: ProjectId

  @required
  gauge: GaugeTogglePayload
}

structure GaugeTogglePayload {
  @required
  enabled: Boolean
}

structure ToggleGaugeOutput {}

// ===== Gauge Shapes =====

long GaugeNeedleId

list GaugeList {
  member: Gauge
}

list GaugeNeedleList {
  member: GaugeNeedle
}

structure Gauge {
  @required
  id: Long
  status: RecordingStatus
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  title: String
  inherits_status: Boolean
  type: String
  url: String
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  bucket: RecordingBucket
  creator: Person
  description: String
  /// Optional (no `@required`): the type-specific partial renders the
  /// companion array only when the gauge has needles (bc3 `if
  /// gauge.any_needles?`), so a needle-less gauge omits the key entirely.
  /// Non-nullable — never served as JSON `null`.
  description_attachments: RichTextAttachmentList
  enabled: Boolean
  last_needle_color: String
  last_needle_position: Integer
  /// Emitted alongside the other needle keys (so optional, like them), and
  /// JSON `null` for a gauge whose only needle is its first — there is no
  /// previous position yet. The enhance pass layers `nullable: true` onto the
  /// OpenAPI so the static SDKs type the value as nullable rather than
  /// flattening the first needle's null into a real 0.
  previous_needle_position: Integer
}

structure GaugeNeedle {
  @required
  id: GaugeNeedleId
  status: RecordingStatus
  visible_to_clients: Boolean
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  title: String
  inherits_status: Boolean
  type: String
  url: String
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  boosts_count: Integer
  boosts_url: String
  parent: RecordingParent
  bucket: RecordingBucket
  creator: Person
  description: String
  @required
  description_attachments: RichTextAttachmentList
  color: String
  position: Integer
  /// Comment count of the needle: the singular branch-partial key that
  /// gauges/needles/_needle.json.jbuilder emits unconditionally, distinct from
  /// the envelope's plural `comments_count`, which a needle also carries. The
  /// same pair SearchResult models.
  @required
  comment_count: Integer
}

// =============================================================================
// BATCH 15 - My Assignments
// =============================================================================

// ===== My Assignment Operations =====

/// Get the current user's active assignments grouped into priorities and non_priorities.
/// Card table steps are normalized to their parent card with steps as children.
/// This endpoint is not paginated.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/assignments.json")
@basecampResourceRoute(kind: "MyAssignments", queryFilters: true)
operation GetMyAssignments {
  input: GetMyAssignmentsInput
  output: GetMyAssignmentsOutput
  errors: [UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMyAssignmentsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetMyAssignmentsOutput {
  @required
  priorities: MyAssignmentList
  @required
  non_priorities: MyAssignmentList
}

/// Add a recording to Up Next — the current user's ordered list of prioritized
/// assignments (the priorities returned by GetMyAssignments). Identify the item
/// by the recording id that carries the priority; for a card table step
/// surfaced under its parent card, that is the entry's priority_recording_id.
/// Idempotent: re-prioritizing an already-prioritized recording is a no-op.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/my/priorities.json", code: 204)
operation PrioritizeAssignment {
  input: PrioritizeAssignmentInput
  output: PrioritizeAssignmentOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure PrioritizeAssignmentInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The recording id to prioritize.
  @required
  id: RecordingId
}

structure PrioritizeAssignmentOutput {}

/// Remove a recording from Up Next (returns 204 No Content). Exact-target:
/// only the priority carried by the identified recording is cleared, and
/// deleting an absent priority is a no-op 204 — so the DELETE is idempotent
/// and safe to retry (BC3 #12483). Address a surfaced card table step by its
/// priority_recording_id, not its parent card's id.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/my/priorities/{recordingId}", code: 204)
operation DeprioritizeAssignment {
  input: DeprioritizeAssignmentInput
  output: DeprioritizeAssignmentOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DeprioritizeAssignmentInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure DeprioritizeAssignmentOutput {}

/// Move an already-prioritized recording to a new 1-based position in Up Next
/// (returns 204 No Content). NOT idempotent: a positional move's meaning
/// shifts as the list changes, so a retry can land the item somewhere else —
/// no retry gating is declared. Errors: 400 for a missing or non-integer
/// position, 422 (flat {error} body) for an out-of-range position or an
/// unprioritized recording, and a bare bodyless 404 for an inaccessible
/// recording.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/my/priority_moves.json", code: 204)
operation ReorderUpNext {
  input: ReorderUpNextInput
  output: ReorderUpNextOutput
  errors: [BareNotFoundError, BadRequestError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ReorderUpNextInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The recording id to move, chosen the same way as when prioritizing.
  @required
  source_id: RecordingId

  /// The 1-based position to move it to.
  @required
  position: Integer
}

structure ReorderUpNextOutput {}

/// Get the current user's completed assignments.
/// Archived and trashed recordings are excluded. This operation is not paginated:
/// it returns every completed assignment in one array. To read them a page at a
/// time, use `ListMyCompletedAssignments`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/assignments/completed.json")
@basecampResourceRoute(kind: "MyCompletedAssignments", queryFilters: true)
operation GetMyCompletedAssignments {
  input: GetMyCompletedAssignmentsInput
  output: GetMyCompletedAssignmentsOutput
  errors: [UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMyCompletedAssignmentsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetMyCompletedAssignmentsOutput {

  assignments: MyAssignmentList
}

/// Get the current user's assignments filtered by due date scope.
/// Defaults to overdue when no scope is provided. This endpoint is not paginated.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/assignments/due.json")
@basecampResourceRoute(kind: "MyDueAssignments", queryFilters: true)
operation GetMyDueAssignments {
  input: GetMyDueAssignmentsInput
  output: GetMyDueAssignmentsOutput
  errors: [BadRequestError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMyDueAssignmentsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Filter by due date range: overdue, due_today, due_tomorrow,
  /// due_later_this_week, due_next_week, due_later
  @httpQuery("scope")
  scope: String
}

structure GetMyDueAssignmentsOutput {

  assignments: MyAssignmentList
}

// ----- My Tasks by project, and the assignments I gave to others -----
//
// bc3 calls the assignments a person gave to other people "assignings". The two
// by-project lists and the overdue list page by an opaque cursor that only a
// `Link` URL carries, so none of them declares a `page` input.

/// List the current user's active assignments that aren't in Up Next, grouped
/// as the My Tasks page groups them: by project, then by list. Projects come
/// starred first, then by name; lists and the assignments in them come in their
/// position order.
///
/// An assignment's `children` are the current user's own steps on it, for
/// to-dos and cards, in their position order. A to-do or card listed only for
/// those steps can be assigned to someone else.
///
/// **A project can repeat.** Basecamp cuts pages by assignments, not by
/// projects, so a page can end inside a project, or inside one of its lists.
/// The next page then starts with the same project `id` (and the same list
/// `id`), holding the rest. Reading every page returns those entries as they
/// came: merge projects by `id`, then each project's lists by `id`. A limit on
/// the number of items counts project entries, not assignments.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL to
/// fetch additional pages. Its `page` is an opaque cursor, not a number. The
/// response carries no total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link")
@http(method: "GET", uri: "/{accountId}/my/assignments/buckets.json")
operation ListMyAssignmentsByProject {
  input: ListMyAssignmentsByProjectInput
  output: ListMyAssignmentsByProjectOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMyAssignmentsByProjectInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListMyAssignmentsByProjectOutput {
  projects: MyAssignmentProjectItems
}

/// List the to-dos and cards the current user assigned to other people that
/// aren't completed or overdue, grouped by project and list in the same shape
/// and order as ListMyAssignmentsByProject.
///
/// An assignment's `children` are the steps on it that the current user
/// assigned to other people. A to-do or card listed only for those steps can
/// have other assignees, or none, and can be overdue or completed itself.
///
/// **A project can repeat.** Basecamp cuts pages by assignments, not by
/// projects, so a page can end inside a project, or inside one of its lists.
/// The next page then starts with the same project `id` (and the same list
/// `id`), holding the rest. Reading every page returns those entries as they
/// came: merge projects by `id`, then each project's lists by `id`. A limit on
/// the number of items counts project entries, not assignments.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL to
/// fetch additional pages. Its `page` is an opaque cursor, not a number. The
/// response carries no total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link")
@http(method: "GET", uri: "/{accountId}/my/assignings/buckets.json")
operation ListMyAssigningsByProject {
  input: ListMyAssigningsByProjectInput
  output: ListMyAssigningsByProjectOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMyAssigningsByProjectInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListMyAssigningsByProjectOutput {
  projects: MyAssignmentProjectItems
}

/// List the overdue to-dos, cards and steps the current user assigned to other
/// people that aren't completed: oldest due date first, then by project name,
/// with the assignments of one list together.
///
/// `children` is always empty: a step is listed on its own, not under its
/// to-do or card.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL to
/// fetch additional pages. Its `page` is an opaque cursor, not a number. The
/// response carries no total count. When assignments are completed or
/// rescheduled between two page requests, the next page can list one again, so
/// tell them apart by `id`. It can also miss one that moved to a place an
/// earlier page covered, until the list is read again.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", maxPageSize: 128)
@http(method: "GET", uri: "/{accountId}/my/assignings/overdue.json")
operation ListMyOverdueAssignings {
  input: ListMyOverdueAssigningsInput
  output: ListMyOverdueAssigningsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMyOverdueAssigningsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListMyOverdueAssigningsOutput {
  assignments: MyAssignmentList
}

/// List the completed to-dos, cards and steps the current user assigned to
/// other people, most recently completed first (paginated). Archived and
/// trashed recordings are excluded. `children` is always empty.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 100)
@http(method: "GET", uri: "/{accountId}/my/assignings/completed.json")
operation ListMyCompletedAssignings {
  input: ListMyCompletedAssigningsInput
  output: ListMyCompletedAssigningsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMyCompletedAssigningsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListMyCompletedAssigningsOutput {
  assignments: MyAssignmentList
}

/// List the current user's completed assignments, most recently completed
/// first, a page at a time (paginated). `GetMyCompletedAssignments` reads the
/// same route and returns everything in one array: without a `page`, Basecamp
/// sends the whole list. This operation fixes `page=1` in its request, so
/// Basecamp answers with the first page and a `next` link to the one after it.
/// Archived and trashed recordings are excluded. An assignment's `children`
/// are the steps on it, as in `GetMyCompletedAssignments`.
///
/// A Basecamp that doesn't page this route yet ignores `page` and returns the
/// whole list with no `next` link and no total count.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL to
/// fetch additional pages. `X-Total-Count` header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 100)
@http(method: "GET", uri: "/{accountId}/my/assignments/completed.json?page=1")
operation ListMyCompletedAssignments {
  input: ListMyCompletedAssignmentsInput
  output: ListMyCompletedAssignmentsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMyCompletedAssignmentsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListMyCompletedAssignmentsOutput {
  assignments: MyAssignmentList
}

// =============================================================================
// BATCH 15b - Everything Aggregates (flat family)
// =============================================================================
//
// Account-wide recording listings served by the everything/*_controller.rb
// namespace under flat top-level paths (the /everything/... segment is the
// Rails controller namespace, not part of the URL). Documented by BC3 #11627 in
// doc/api/sections/everything.md. This is the flat family: six recency-ordered,
// Link-paginated roots plus two unpaginated oldest-first overdue lists. The
// bucket-grouped todo/card filter sub-routes are a separate family. Never model
// the bare /todos.json or /cards.json roots (HTML shells) or the internal
// /<resource>/recent.json feeds.

/// Get every message across all accessible projects, newest-first (paginated).
/// Each item embeds its `bucket` for project context.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/messages.json")
operation GetEverythingMessages {
  input: GetEverythingMessagesInput
  output: GetEverythingMessagesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEverythingMessagesInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetEverythingMessagesOutput {
  recordings: RecordingList
}

/// Get every comment across all accessible projects, newest-first (paginated).
/// Each item embeds its `bucket`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/comments.json")
operation GetEverythingComments {
  input: GetEverythingCommentsInput
  output: GetEverythingCommentsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEverythingCommentsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetEverythingCommentsOutput {
  recordings: RecordingList
}

/// Get every automatic check-in answer across all accessible projects, newest-first.
/// Paginated; each item embeds its `bucket`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/checkins.json")
operation GetEverythingCheckins {
  input: GetEverythingCheckinsInput
  output: GetEverythingCheckinsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEverythingCheckinsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetEverythingCheckinsOutput {
  recordings: RecordingList
}

/// Get every inbox forward across all accessible projects, newest-first (paginated).
/// Each item embeds its `bucket`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/forwards.json")
operation GetEverythingForwards {
  input: GetEverythingForwardsInput
  output: GetEverythingForwardsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEverythingForwardsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetEverythingForwardsOutput {
  recordings: RecordingList
}

/// Get every file recording across all accessible projects, newest-first (paginated).
/// Heterogeneous: uploads and Basecamp documents carry their
/// standard recording shapes, while rich-text attachments are wrapped in a
/// recording envelope plus an `attachable_sgid` and blob metadata. Modeled as
/// an optional-field superset (EverythingFile) so one element type decodes any
/// variant.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/files.json")
operation GetEverythingFiles {
  input: GetEverythingFilesInput
  output: GetEverythingFilesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEverythingFilesInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Filter by file kind: all (default), images, pdfs, documents, or videos.
  @httpQuery("kind")
  kind: String

  /// Restrict to files created by the given people (repeatable).
  @httpQuery("people_ids[]")
  people_ids: PersonIdList

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetEverythingFilesOutput {
  files: EverythingFileList
}

/// Get every overdue to-do across all accessible projects, oldest-due-date-first.
/// A complete, unpaginated array; each item embeds its `bucket`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/todos/overdue.json")
operation GetEverythingOverdueTodos {
  input: GetEverythingOverdueTodosInput
  output: GetEverythingOverdueTodosOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEverythingOverdueTodosInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Restrict to tasks assigned to at least one of the given people (repeatable).
  /// Assignees on nested steps are not considered.
  @httpQuery("assignee_ids[]")
  assignee_ids: PersonIdList

  /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
  @httpQuery("due")
  due: String
}

structure GetEverythingOverdueTodosOutput {
  todos: TodoItems
}

/// Get every overdue card across all accessible projects, oldest-due-date-first.
/// A complete, unpaginated array; each item embeds its `bucket`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/cards/overdue.json")
operation GetEverythingOverdueCards {
  input: GetEverythingOverdueCardsInput
  output: GetEverythingOverdueCardsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEverythingOverdueCardsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Restrict to tasks assigned to at least one of the given people (repeatable).
  /// Assignees on nested steps are not considered.
  @httpQuery("assignee_ids[]")
  assignee_ids: PersonIdList

  /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
  @httpQuery("due")
  due: String
}

structure GetEverythingOverdueCardsOutput {
  cards: CardList
}

// ===== Everything File Shapes =====

list EverythingFileList {
  member: EverythingFile
}

/// A single item in the /files.json feed. An optional-field superset over three
/// wire variants — a full Upload recording, a Basecamp Document recording, and a
/// rich-text attachment wrapped in a recording envelope (distinguished by
/// `attachable_sgid` and blob metadata). Every field is optional; a given
/// instance populates only the fields of the variant it represents. Unknown
/// fields are ignored by every SDK decoder, so the superset need not enumerate
/// every field of the Upload/Document recordings.
structure EverythingFile {
  /// Recording (Upload/Document) or attachment id.
  id: Long
  status: RecordingStatus
  visible_to_clients: Boolean
  created_at: ISO8601Timestamp
  updated_at: ISO8601Timestamp
  title: String
  inherits_status: Boolean
  /// "Upload", "Document", or "Attachment".
  type: String
  url: String
  app_url: String
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  @basecampLink(kind: "Subscription")
  subscription_url: String
  comments_count: Integer
  comments_url: String
  boosts_count: Integer
  boosts_url: String
  position: Integer
  parent: RecordingParent
  bucket: RecordingBucket
  creator: Person

  /// Present on the rich-text attachment variant: signed global id of the
  /// attachment (uploads/documents omit it).
  attachable_sgid: String

  // ----- blob/file metadata (uploads and attachments) -----
  content_type: String
  byte_size: Long
  filename: String
  @basecampAuthRoutableUrl
  download_url: String
  app_download_url: String
  /// Pixel width; null for non-image blobs and may be float-spelled (1024.0).
  width: Integer
  /// Pixel height; null for non-image blobs and may be float-spelled (1024.0).
  height: Integer

  /// Rich-text description (upload/document variants).
  description: String
  description_attachments: RichTextAttachmentList

  /// Rich-text body of the Document variant (uploads/attachments omit it).
  content: DocumentContent
  content_attachments: RichTextAttachmentList

  /// Color label in Docs & Files, on the Upload and Document variants: white,
  /// red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Null
  /// and white both mean no label (BC3 #14775). Attachments omit it.
  color: String

  /// Present on a document (BC3 #15108): see `Document.content_version`.
  content_version: String

  /// Whether Basecamp can draw a preview of the file. Attachment variant only;
  /// uploads and documents omit it.
  previewable: Boolean
  /// URL of a full-size preview image of the file (attachment variant only).
  preview_url: String
  /// URL of a thumbnail image of the file, sized for a card (attachment variant
  /// only).
  thumbnail_url: String
}

// =============================================================================
// BATCH 15c - Everything Aggregates (bucket-grouped todo/card filter family)
// =============================================================================
//
// The todo/card filter sub-routes return a paginated array of buckets, each
// entry grouping the matching recordings (with their steps) under their parent
// project. Documented by BC3 #11627 in doc/api/sections/everything.md. The bare
// /todos.json and /cards.json roots stay HTML shells and are never modeled.

/// Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
/// Each bucket entry carries the matching to-dos and their steps.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/todos/open.json")
operation GetEverythingOpenTodos {
  input: EverythingTodosFilterInput
  output: EverythingTodosGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Completed to-dos across all accessible projects, grouped by project (paginated).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/todos/completed.json")
operation GetEverythingCompletedTodos {
  input: EverythingTodosFilterInput
  output: EverythingTodosGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Open, unassigned to-dos across all accessible projects, grouped by project (paginated).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/todos/unassigned.json")
operation GetEverythingUnassignedTodos {
  input: EverythingTodosFilterInput
  output: EverythingTodosGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Open to-dos with no due date across all accessible projects, grouped by project (paginated).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/todos/no_due_date.json")
operation GetEverythingNoDueDateTodos {
  input: EverythingTodosFilterInput
  output: EverythingTodosGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
/// Each bucket entry carries the matching cards and their steps.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/cards/open.json")
operation GetEverythingOpenCards {
  input: EverythingCardsFilterInput
  output: EverythingCardsGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Completed cards across all accessible projects, grouped by project (paginated).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/cards/completed.json")
operation GetEverythingCompletedCards {
  input: EverythingCardsFilterInput
  output: EverythingCardsGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Open, unassigned cards across all accessible projects, grouped by project (paginated).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/cards/unassigned.json")
operation GetEverythingUnassignedCards {
  input: EverythingCardsFilterInput
  output: EverythingCardsGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Open cards with no due date across all accessible projects, grouped by project (paginated).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/cards/no_due_date.json")
operation GetEverythingNoDueDateCards {
  input: EverythingCardsFilterInput
  output: EverythingCardsGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

/// Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 5)
@http(method: "GET", uri: "/{accountId}/cards/not_now.json")
operation GetEverythingNotNowCards {
  input: EverythingCardsFilterInput
  output: EverythingCardsGroupOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure EverythingTodosFilterInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Restrict to tasks assigned to at least one of the given people (repeatable).
  /// Assignees on nested steps are not considered.
  @httpQuery("assignee_ids[]")
  assignee_ids: PersonIdList

  /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
  @httpQuery("due")
  due: String

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure EverythingTodosGroupOutput {
  buckets: BucketTodosGroupList
}

structure EverythingCardsFilterInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Restrict to tasks assigned to at least one of the given people (repeatable).
  /// Assignees on nested steps are not considered.
  @httpQuery("assignee_ids[]")
  assignee_ids: PersonIdList

  /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
  @httpQuery("due")
  due: String

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure EverythingCardsGroupOutput {
  buckets: BucketCardsGroupList
}

// ===== Everything Bucket-Group Shapes =====

list BucketTodosGroupList {
  member: BucketTodosGroup
}

/// One project's slice of a filtered to-do listing: the parent project and the
/// matching to-dos (each carrying its steps).
structure BucketTodosGroup {
  @required
  bucket: RecordingBucket
  @required
  todos: TodoItems
}

list BucketCardsGroupList {
  member: BucketCardsGroup
}

/// One project's slice of a filtered card listing: the parent project and the
/// matching cards (each carrying its steps).
structure BucketCardsGroup {
  @required
  bucket: RecordingBucket
  @required
  cards: CardList
}

// ===== My Assignment Shapes =====

list MyAssignmentList {
  member: MyAssignment
}

structure MyAssignment {
  @required
  id: Long
  /// The assignment's web address, to open in Basecamp or a browser.
  @required
  app_url: String
  /// The assignment's title, as plain text. A to-do's is cut to 100 characters.
  @required
  content: String
  starts_on: ISO8601Date
  due_on: ISO8601Date
  @required
  bucket: MyAssignmentBucket
  @required
  completed: Boolean
  /// `todo`, `card` or `step`, in lower case: not the `type` a `Recording` has,
  /// such as `Todo` or `Kanban::Card`.
  @required
  type: String
  @required
  assignees: MyAssignmentAssigneeList
  @required
  comments_count: Integer
  @required
  has_description: Boolean
  /// Present on priority items
  priority_recording_id: Long
  @required
  parent: MyAssignmentParent
  /// The steps on this to-do or card that are part of the same list, such as the
  /// ones assigned to you. Not every step it has. A card can be listed only
  /// because a step on it is yours, so check `assignees` before calling the card
  /// itself yours.
  @required
  children: MyAssignmentList
}

list MyAssignmentProjectItems {
  member: MyAssignmentProject
}

/// One project's slice of a by-project assignment list. The same project can
/// come again at the start of the next page with the rest of its lists; merge
/// by `id`. Every key is emitted unconditionally, so all are required.
structure MyAssignmentProject {
  @required
  id: Long
  @required
  name: String
  @required
  app_url: String
  /// Whether the current user starred the project. Always false for an agent.
  @required
  starred: Boolean
  @required
  lists: MyAssignmentProjectListItems
}

list MyAssignmentProjectListItems {
  member: MyAssignmentProjectList
}

/// One list's slice of a project's assignments. The same list can come again
/// at the start of the next page with the rest of its assignments; merge by
/// `id`, not by `title`.
structure MyAssignmentProjectList {
  @required
  id: Long
  /// What `id` is: `Todolist` for a to-do list or a group in one, `Todoset`
  /// for to-dos outside any list, `Kanban::Triage`, `Kanban::NotNowColumn`,
  /// `Kanban::Column` or `Kanban::DoneColumn` for a card table column, or
  /// `Kanban::OnHold` for a column's on hold section.
  @required
  type: RecordingType
  /// The heading My Tasks shows: `List`, `List: Group` or
  /// `Card table: Column`.
  @required
  title: String
  @required
  app_url: String
  @required
  assignments: MyAssignmentList
}

structure MyAssignmentBucket {
  @required
  id: Long
  @required
  name: String
  @required
  app_url: String
}

structure MyAssignmentParent {
  @required
  id: Long
  @required
  title: String
  @required
  app_url: String
}

/// A person as bc3's `people/_person_minimal.json.jbuilder` renders them —
/// the same three-key partial behind UpcomingSchedulePerson and
/// OutOfOfficePerson. All three keys are emitted unconditionally, so all
/// three are required.
structure MyAssignmentAssignee {
  @required
  id: PersonId
  @required
  name: PersonName
  @required
  avatar_url: AvatarUrl
}

list MyAssignmentAssigneeList {
  member: MyAssignmentAssignee
}

// =============================================================================
// Internal operations (first-party clients only)
// =============================================================================
//
// Operations Basecamp's first-party clients (its apps and CLI) call and no
// other client may. Each carries
// @basecampVisibility("internal") and the Internal tag, and the generators
// refuse either without the other (SPEC.md section 5, "Internal Operations").
// BC3 answers 404 to personal access tokens and third-party OAuth clients. No stability
// promise: these may change or disappear in any release.

/// Get the navigation menu's Pings: the current user's unread Pings and, when
/// they have any, their most recently active Pings. Internal: what Basecamp's
/// own apps render in their Pings menu.
///
/// `unreads` is every unread Ping, each with its reading state and the latest
/// line's excerpt and author. `recents` holds up to `limit` active Pings that
/// have a line, most recently updated first, and is absent (not empty) when
/// there are none. Both entry shapes are the Ping projection GetPing returns,
/// flattened together with the extra keys.
///
/// Answers `403 Forbidden` when the caller cannot ping.
@readonly
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/navigation/pings.json")
operation GetNavigationPings {
  input: GetNavigationPingsInput
  output: GetNavigationPingsOutput
  errors: [UnauthorizedError, ForbiddenError, NotFoundError, RateLimitError, InternalServerError]
}

structure GetNavigationPingsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range.
  @httpQuery("limit")
  @range(min: 1, max: 100)
  limit: Integer
}

structure GetNavigationPingsOutput {
  /// Every unread Ping.
  @required
  unreads: NavigationPingUnreadList

  /// The most recently active Pings, up to limit. Absent when there are none.
  recents: NavigationPingRecentList
}

list NavigationPingUnreadList {
  member: NavigationPingUnread
}

list NavigationPingRecentList {
  member: NavigationPingRecent
}

/// An unread Ping in the navigation menu: the Ping projection (see Ping) plus
/// the reading's unread state and the latest line's excerpt and author.
structure NavigationPingUnread {
  /// The Ping's id, which is also its bucket's id.
  @required
  id: PingId

  @required
  created_at: ISO8601Timestamp

  @required
  updated_at: ISO8601Timestamp

  @required
  title: String

  @required
  named: Boolean

  image_url: String

  @required
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl

  @required
  url: String

  @required
  app_url: String

  @required
  @basecampLink(kind: "Bookmark")
  bookmark_url: String

  @required
  room_url: String

  edit_title_url: String

  @required
  links: PingLinks

  @required
  people: PersonList

  /// Unread lines in the Ping.
  unread_count: Integer

  unread_at: ISO8601Timestamp

  read_at: ISO8601Timestamp

  /// Marks the Ping read (or unread) for the current user.
  @basecampLink(kind: "Unread")
  unread_url: String

  /// Plain-text excerpt of the latest line.
  text_excerpt: String

  /// Who wrote the latest line.
  text_excerpt_author: Person
}

/// A recently active Ping in the navigation menu: the Ping projection (see
/// Ping) plus the latest line's excerpt and author.
structure NavigationPingRecent {
  /// The Ping's id, which is also its bucket's id.
  @required
  id: PingId

  @required
  created_at: ISO8601Timestamp

  @required
  updated_at: ISO8601Timestamp

  @required
  title: String

  @required
  named: Boolean

  image_url: String

  @required
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl

  @required
  url: String

  @required
  app_url: String

  @required
  @basecampLink(kind: "Bookmark")
  bookmark_url: String

  @required
  room_url: String

  edit_title_url: String

  @required
  links: PingLinks

  @required
  people: PersonList

  /// Plain-text excerpt of the latest line.
  text_excerpt: String

  /// Who wrote the latest line.
  text_excerpt_author: Person

  /// Marks the Ping's transcript read (or unread) for the current user.
  @basecampLink(kind: "Unread")
  unread_url: String
}

/// Get the navigation menu's assignments: the current user's prioritized
/// assignments and up to ten more that are due soon, recently due, or
/// undated. Internal: what Basecamp's own apps render in their assignments
/// menu. This endpoint is not paginated.
///
/// Entries are the MyAssignment shape GetMyAssignments returns, built from
/// the same partial. The difference is the selection: a step is shown as the
/// card that holds it, and an item already among the priorities is left out of
/// non_priorities.
@readonly
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/navigation/assignment.json")
operation GetNavigationAssignments {
  input: GetNavigationAssignmentsInput
  output: GetNavigationAssignmentsOutput
  errors: [UnauthorizedError, ForbiddenError, NotFoundError, RateLimitError, InternalServerError]
}

structure GetNavigationAssignmentsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetNavigationAssignmentsOutput {
  /// Prioritized assignments, in Up Next order; each carries priority_recording_id.
  @required
  priorities: MyAssignmentList

  /// Up to ten other assignments: due recently or soon, then undated.
  @required
  non_priorities: MyAssignmentList
}

/// Get the time zone to offer a device in another one, or nothing if none is.
///
/// Internal: Basecamp's own apps ask with their own alert, and change the zone
/// with UpdateMyPreferences. There is no zone to offer when the device's clock
/// agrees with the current user's for the coming year, or Basecamp doesn't know
/// the device's zone.
@readonly
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampEmptyAnswer(status: 204)
@http(method: "GET", uri: "/{accountId}/my/time_zone_suggestion.json")
operation GetTimeZoneSuggestion {
  input: GetTimeZoneSuggestionInput
  output: GetTimeZoneSuggestionOutput
  errors: [UnauthorizedError, ForbiddenError, NotFoundError, RateLimitError, InternalServerError]
}

structure GetTimeZoneSuggestionInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The device's IANA time zone, such as `Asia/Tokyo`.
  @required
  @httpQuery("device_time_zone_name")
  device_time_zone_name: String
}

structure GetTimeZoneSuggestionOutput {
  time_zone_suggestion: TimeZoneSuggestion
}

/// A time zone to offer the current user in place of the one Basecamp has.
structure TimeZoneSuggestion {
  /// The zone to offer, as UpdateMyPreferences takes it.
  @required
  time_zone_name: String

  /// The offered zone, to show.
  @required
  time_zone_label: String

  /// The zone Basecamp uses now, to show.
  @required
  current_time_zone_label: String

  /// The day the two clocks part, on the device's calendar. Null when they
  /// differ already.
  parts_on: ISO8601Date

  /// How many seconds apart the clocks will then be. Null when they differ
  /// already.
  difference: Integer
}

// ----- Device registration (internal) -----
//
// bc3's Internal::DevicesController, on the API host. Unlike the operations
// above, which serve_first_party_clients_only and answer 404, it gates with
// ensure_trusted_oauth_client: a token from an OAuth client bc3 does not trust
// (a third-party app) and a browser session are answered 401 with no body
// (BareUnauthorizedError). A personal access token passes: bc3 provisions its
// issuer, bc-personal-access, as a trusted client.

/// Register this device for push notifications on the current user in this
/// account, or refresh its registration. Internal: what Basecamp's own apps
/// call on sign-in and whenever the platform hands them a new push token.
///
/// An upsert keyed on the caller and `uuid`: a uuid the caller already
/// registered answers that device, with `name`, `token` and `platform` updated
/// to what was sent; a new uuid makes a new device. The body is flat, as
/// Basecamp's apps send it (bc3 wraps it under `device` itself).
///
/// Answers `401 Unauthorized` with no body, not 404, to a client bc3 does not
/// trust, and to a Basecamp-issued token whose grant has ended; a personal
/// access token passes. `422` when `platform` is not one bc3 knows or `token`
/// is blank.
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/internal/devices.json")
operation CreateDevice {
  input: CreateDeviceInput
  output: CreateDeviceOutput
  errors: [ValidationError, NotFoundError, BareUnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateDeviceInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The device's name as the person would recognize it ("Annie's iPhone").
  @required
  name: String

  /// The push token APNs or FCM issued for this install.
  @required
  @basecampSensitive(category: "pii", redact: true, bearer: true)
  token: PushToken

  /// Which push service `token` belongs to.
  @required
  platform: DevicePlatform

  /// A stable identifier the app keeps for this install; the upsert key.
  @required
  uuid: String
}

structure CreateDeviceOutput {
  device: Device
}

/// Get one of the current user's registered devices. Internal: Basecamp's own
/// apps read their registration back by the id CreateDevice answered.
///
/// Answers `404` for a device that is not the caller's, and `401 Unauthorized`
/// with no body, not 404, to a client bc3 does not trust; a personal access
/// token passes.
@readonly
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/internal/devices/{deviceId}")
operation GetDevice {
  input: GetDeviceInput
  output: GetDeviceOutput
  errors: [NotFoundError, BareUnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetDeviceInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  deviceId: DeviceId
}

structure GetDeviceOutput {
  device: Device
}

/// Update one of the current user's registered devices: only the members sent
/// change. Internal: Basecamp's own apps send a new push token here for a
/// device they registered. Answers `204 No Content`; read the device back with
/// GetDevice.
///
/// Send at least one member: bc3 answers `400` to a body with none. Answers
/// `404` for a device that is not the caller's, `422` for a `platform` bc3 does
/// not know or a blank `token`, and `401 Unauthorized` with no body, not 404,
/// to a client bc3 does not trust; a personal access token passes.
@idempotent
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/internal/devices/{deviceId}", code: 204)
operation UpdateDevice {
  input: UpdateDeviceInput
  output: UpdateDeviceOutput
  errors: [BadRequestError, NotFoundError, ValidationError, BareUnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateDeviceInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  deviceId: DeviceId

  /// The device's name as the person would recognize it.
  name: String

  /// The push token APNs or FCM issued for this install.
  @basecampSensitive(category: "pii", redact: true, bearer: true)
  token: PushToken

  /// Which push service `token` belongs to.
  platform: DevicePlatform

  /// The install's stable identifier, the key CreateDevice upserts on.
  uuid: String
}

structure UpdateDeviceOutput {}

/// Unregister one of the current user's devices, so it gets no more push
/// notifications from this account. Internal: what Basecamp's own apps call
/// on sign-out. Answers `204 No Content`.
///
/// Answers `404` for a device that is not the caller's, and `401 Unauthorized`
/// with no body, not 404, to a client bc3 does not trust; a personal access
/// token passes.
@idempotent
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/internal/devices/{deviceId}", code: 204)
operation DeleteDevice {
  input: DeleteDeviceInput
  output: DeleteDeviceOutput
  errors: [NotFoundError, BareUnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DeleteDeviceInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  deviceId: DeviceId
}

structure DeleteDeviceOutput {}

long DeviceId

/// The push service a device's token belongs to. Values from bc3
/// app/models/device.rb (`validates :platform, inclusion:`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum DevicePlatform {
    IOS = "ios"
    ANDROID = "android"
}

/// A device registered for push notifications: every column of bc3's
/// `devices` row, as `render json: @device` serializes it.
structure Device {
  @required
  id: DeviceId

  /// bc3's id for the user (the person in this account) the device belongs
  /// to. Not a person id: no other operation takes or answers it.
  @required
  user_id: Long

  @required
  name: String

  /// The push token for `platform`'s service.
  @required
  @basecampSensitive(category: "pii", redact: true, bearer: true)
  token: PushToken

  /// Which push service `token` belongs to. Null on a row registered before
  /// bc3 required it.
  platform: DevicePlatform

  /// The install's stable identifier. Null on a row registered before bc3
  /// keyed devices on it.
  uuid: String

  @required
  created_at: ISO8601Timestamp

  @required
  updated_at: ISO8601Timestamp
}

// ----- Push direct reply (internal) -----
//
// bc3's Internal::RepliesController, on the API host. It gates as the device
// operations do, with ensure_trusted_oauth_client: a token from an OAuth
// client bc3 does not trust and a browser session are answered 401 with no
// body (BareUnauthorizedError); a personal access token passes.

/// Reply to a recording from its push notification. 204 even when nothing is made.
///
/// Internal: what Basecamp's own apps call when a person answers a
/// notification without opening it. The notification carries this path as `reply_url`, without the `.json` the SDK
/// sends; bc3 routes both spellings to the same action.
///
/// What it makes depends on the recording: a message gets a new comment; a
/// comment gets a new comment on the recording it comments on; a Campfire or
/// Ping line gets a new line in the same chat, a plain line rather than a
/// reply that quotes it. Any other recording gets nothing, and the answer is
/// the same. Answers `204 No Content` either way; nothing made is returned.
///
/// The recording is looked up in this account and must be one the caller can
/// see: `404` for one in another account, in a project the caller cannot see,
/// or deleted. `403` for a line in an archived Ping. `401 Unauthorized` with
/// no body, not 404, to a client bc3 does not trust; a personal access token
/// passes. Each call makes something new, so it is not idempotent.
@basecampVisibility("internal")
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/internal/replies/{recordingId}", code: 204)
operation CreateReply {
  input: CreateReplyInput
  output: CreateReplyOutput
  errors: [NotFoundError, BareUnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateReplyInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The recording the notification is about.
  @required
  @httpLabel
  recordingId: RecordingId

  /// The reply's text: the new comment's content, or the new chat line's.
  @required
  content: String
}

structure CreateReplyOutput {}


// =============================================================================
// BATCH 16 - My Notifications
// =============================================================================

// ===== Notification Operations =====

/// Get the current user's notifications (the "Hey!" menu in Basecamp 4).
/// Notifications are grouped into unreads, reads, bubble-ups, and
/// scheduled bubble-ups (`memories` remains as an always-empty
/// placeholder on BC5). Reads are paginated (50 per page). Unreads are
/// capped at 100. Bubble-ups are capped per `limit_bubble_ups`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/readings.json")
@basecampResourceRoute(kind: "MyNotifications", queryFilters: true)
operation GetMyNotifications {
  input: GetMyNotificationsInput
  output: GetMyNotificationsOutput
  errors: [UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMyNotificationsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through read items. Defaults to 1. This
  /// operation is not auto-paginated in any SDK, so a page is returned as
  /// asked for and later pages are not followed.
  @httpQuery("page")
  page: Integer

  /// Set to true to cap `bubble_ups` at 2 current bubble-ups and omit the
  /// `scheduled_bubble_ups` key entirely. Defaults to false. Use the dedicated
  /// bubble-ups endpoint (GetBubbleUps) to page through all current and
  /// scheduled bubble-ups.
  @httpQuery("limit_bubble_ups")
  limit_bubble_ups: Boolean
}

structure GetMyNotificationsOutput {
  @required
  unreads: NotificationList
  @required
  reads: NotificationList

  /// Total number of current bubble-ups, for notification UI counts
  /// (independent of the `limit_bubble_ups` cap on the `bubble_ups` array).
  @required
  bubble_ups_count: Integer

  /// Total number of scheduled bubble-ups, for notification UI counts
  /// (present even when `limit_bubble_ups` omits the `scheduled_bubble_ups`
  /// array).
  @required
  scheduled_bubble_ups_count: Integer

  /// Legacy "save forever" collection. Permanently `[]` on BC5 by documented
  /// contract (`doc/api/sections/my_notifications.md`, codified by BC3 #11628):
  /// an always-empty placeholder superseded by `bubble_ups`. BC4 (the `four`
  /// branch) still populates it — an accepted BC4→BC5 subtractive delta
  /// recorded in `spec/api-gaps/memories-emptied-regression.md`. New
  /// integrations should use `bubble_ups` / `scheduled_bubble_ups` and must
  /// not rely on `memories` on BC5.
  @required
  memories: NotificationList

  /// Items the user has saved with Bubble Up (BC5 addition). Roughly the
  /// successor to `memories` but with optional scheduling — see
  /// `scheduled_bubble_ups` for the time-deferred subset.
  @required
  bubble_ups: NotificationList

  /// Bubble Ups scheduled to resurface in the future (BC5 addition).
  scheduled_bubble_ups: NotificationList
}

/// Get what is unread for the current user, one short entry each: enough to
/// badge or clear items an app already shows, where GetMyNotifications carries
/// everything a notifications menu shows. All of it is answered at once; this
/// endpoint is not paginated.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/unreads.json")
operation GetMyUnreads {
  input: GetMyUnreadsInput
  output: GetMyUnreadsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetMyUnreadsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetMyUnreadsOutput {
  unreads: UnreadList
}

list UnreadList {
  member: Unread
}

/// One thing that is unread for the current user.
structure Unread {
  /// The part of the notifications menu it belongs to, as `Notification.section`.
  @required
  section: String

  /// Its signed global id, the same value as `Notification.readable_sgid`. Pass
  /// it to MarkAsRead or MarkReadableRead.
  @required
  readable: String

  /// Names what is unread, the same value as `Notification.readable_identifier`.
  @required
  identifier: String
}

/// Mark specified items as read
///
/// A batch is capped at 500 readables; a larger one is refused with 422
/// before any per-item work (bc3 `f3437f5c732`).
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/my/unreads.json")
operation MarkAsRead {
  input: MarkAsReadInput
  output: MarkAsReadOutput
  errors: [ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure MarkAsReadInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Array of readable_sgid values identifying the items to mark as read.
  /// At most 500 per request.
  @required
  @length(max: 500)
  readables: StringList
}

structure MarkAsReadOutput {}

/// Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
/// Current bubble-ups are returned first, ordered by most recently bubbled up;
/// scheduled bubble-ups follow, ordered by scheduled bubble-up time. Each item
/// uses the same notification object shape as GetMyNotifications.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/my/readings/bubble_ups.json")
@basecampResourceRoute(kind: "BubbleUps", queryFilters: true)
operation GetBubbleUps {
  input: GetBubbleUpsInput
  output: GetBubbleUpsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetBubbleUpsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure GetBubbleUpsOutput {
  bubble_ups: NotificationList
}

// ===== Calendar Operations =====

/// Get a calendar by its bucket id. A Calendar is a top-level BC5 bucketable
/// (distinct from a project) exposing display metadata and a link to its
/// underlying schedule resource. Shipped scope is show + update only.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/calendars/{calendarId}")
@basecampResourceRoute(kind: "Calendar")
operation GetCalendar {
  input: GetCalendarInput
  output: CalendarOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetCalendarInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  calendarId: Long
}

/// Update a calendar's display color. An unknown color returns 422 with a JSON
/// errors payload keyed by field ({"errors": {"color": ["is not a valid
/// color"]}}) — the controller rejects invalid enum values up front.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/calendars/{calendarId}")
operation UpdateCalendar {
  input: UpdateCalendarInput
  output: CalendarOutput
  errors: [NotFoundError, FieldValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateCalendarInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  calendarId: Long

  @required
  calendar: CalendarAttributes
}

/// The writable calendar payload — the wire body is the nested
/// {calendar: {color}} envelope.
structure CalendarAttributes {
  /// One of: white, red, orange, yellow, green, blue, aqua, purple, gray,
  /// pink, brown.
  @required
  color: String
}

structure CalendarOutput {
  calendar: Calendar
}

/// A per-account calendar (wire type Calendar), keyed by its own bucket id.
structure Calendar {
  @required
  id: Long
  @required
  type: String
  @required
  name: String
  /// One of: white, red, orange, yellow, green, blue, aqua, purple, gray,
  /// pink, brown. Always sent, and `null` until someone picks a color.
  /// Required-and-nullable, like Folder.color.
  @required
  color: String
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  url: String
  @required
  app_url: String
  /// API URL of the calendar's underlying schedule resource.
  @required
  schedule_url: String
}

// ===== My Notes (Scratchpad) Operations =====

/// Get the authenticated user's note — a per-person notebook singleton at
/// /my/notes.json. If the user has not yet written anything, the shape is the
/// same with empty content and null id/created_at/updated_at; the record is
/// created on first update.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/notes.json")
@basecampResourceRoute(kind: "MyNote", paths: ["my/navigation/notes"])
operation GetMyNote {
  input: GetMyNoteInput
  output: MyNoteOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetMyNoteInput {
  @required
  @httpLabel
  accountId: AccountId
}

/// Replace the note's content, recording a new revision server-side.
/// The first update also creates the underlying notebook if the user did not
/// have one yet. Returns the updated note. Rejections arrive as a field-keyed
/// 422 ({"errors": {"content": ["can't be blank"]}}), not the flat {error}
/// body.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/my/notes.json")
operation UpdateMyNote {
  input: UpdateMyNoteInput
  output: MyNoteOutput
  errors: [FieldValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateMyNoteInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  note: MyNoteAttributes
}

/// The writable note payload — the wire body is the nested {note: {content}}
/// envelope, the ProjectConstructionAttributes treatment.
structure MyNoteAttributes {
  /// The note's rich-text body (HTML).
  @required
  content: String
}

structure MyNoteOutput {
  note: MyNote
}

/// The per-user notebook note (wire type Notebook::Note). Before the first
/// write, id/created_at/updated_at are present-but-null (required-nullable,
/// layered in the OpenAPI via jsonAdd) and content is empty.
structure MyNote {
  /// Null until the note is first written.
  @required
  id: Long
  @required
  type: String
  /// Null until the note is first written.
  @required
  created_at: ISO8601Timestamp
  /// Null until the note is first written.
  @required
  updated_at: ISO8601Timestamp
  @required
  content: String
  @required
  content_attachments: RichTextAttachmentList
  @required
  url: String
  @required
  app_url: String
}

// ===== My Drafts Operations =====

/// List the current user's drafts across their active projects, most recently
/// updated first (paginated, capped at 250 like /my/assignments). Five draft
/// kinds are returned: messages, documents, uploads, client approvals, and
/// client correspondences. Drafts under archived or trashed projects are
/// excluded.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/my/drafts.json")
@basecampResourceRoute(kind: "MyDrafts", queryFilters: true)
operation ListMyDrafts {
  input: ListMyDraftsInput
  output: ListMyDraftsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMyDraftsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListMyDraftsOutput {
  drafts: DraftList
}

list DraftList {
  member: Draft
}

/// A draft envelope: a message, document, upload, or client approval/
/// correspondence saved but not yet published. Flat and purpose-built —
/// NOT the shared recording projection.
structure Draft {
  @required
  id: Long
  @required
  app_url: String
  @required
  title: String
  /// Short recordable name: message, document, upload, client_approval,
  /// or client_correspondence.
  @required
  type: String
  @required
  bucket: DraftBucket
  /// Parent recording the draft is filed under. Always present on the wire,
  /// `null` for drafts filed directly under their bucket. `@required` models
  /// the presence; value nullability is layered in the OpenAPI
  /// (smithy-build.json jsonAdd) — the Wormhole.destination_url treatment.
  @required
  parent: DraftParent
  /// Up to 300 characters of plain text; empty string when the draft has no body.
  @required
  excerpt: String
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  /// Always present; `null` unless the draft is scheduled to publish later.
  /// Required-presence with nullable value, like `parent`.
  @required
  scheduled_posting_at: ISO8601Timestamp
}

/// The project a draft lives in (drafts-specific projection: id, name, app_url).
structure DraftBucket {
  @required
  id: Long
  @required
  name: String
  @required
  app_url: String
}

/// The parent recording a draft is filed under (id, title, app_url).
structure DraftParent {
  @required
  id: Long
  @required
  title: String
  @required
  app_url: String
}

// ===== My Bookmarks Operations =====

/// List the current user's bookmarks, most recently bookmarked first (paginated).
/// A bookmark is a personal link between the current user and a single recording,
/// visible only to its creator; each entry wraps the shared recording projection.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/my/bookmarks.json")
@basecampResourceRoute(kind: "MyBookmarks", queryFilters: true)
operation ListMyBookmarks {
  input: ListMyBookmarksInput
  output: ListMyBookmarksOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListMyBookmarksInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListMyBookmarksOutput {
  bookmarks: BookmarkList
}

list BookmarkList {
  member: Bookmark
}

/// A personal bookmark: the current user's link to a single recording.
/// The wrapped recording is the shared recording projection, whose `parent`
/// is optional (docked recordings and doors omit it).
structure Bookmark {
  @required
  id: Long
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp
  @required
  recording: Recording
}

/// Report whether the current user has bookmarked the recording.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampLinkAction(kind: "Bookmark", pathSuffix: "my/bookmarks/*")
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/bookmark.json")
operation GetBookmark {
  input: GetBookmarkInput
  output: GetBookmarkOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetBookmarkInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure GetBookmarkOutput {
  bookmark_status: BookmarkStatus
}

/// The current user's bookmark state for one recording.
structure BookmarkStatus {
  @required
  bookmarked: Boolean
}

/// Bookmark a recording for the current user.
/// Idempotent: re-bookmarking returns the existing bookmark, never a duplicate.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/bookmark.json", code: 201)
operation CreateBookmark {
  input: CreateBookmarkInput
  output: CreateBookmarkOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateBookmarkInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure CreateBookmarkOutput {
  bookmark: Bookmark
}

/// Remove the current user's bookmark from a recording (returns 204 No Content).
/// Idempotent: deleting an absent bookmark also returns 204.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Bookmark", pathSuffix: "my/bookmarks/*")
@http(method: "DELETE", uri: "/{accountId}/recordings/{recordingId}/bookmark.json", code: 204)
operation DeleteBookmark {
  input: DeleteBookmarkInput
  output: DeleteBookmarkOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DeleteBookmarkInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure DeleteBookmarkOutput {}

/// Report whether the recording is bubbled up for the current user, and when a
/// scheduled bubble-up will resurface it.
///
/// `bubbled` is true while the recording is bubbled up now, and false when the
/// current user has no reading of it. `bubble_up_at` is when a scheduled
/// bubble-up resurfaces it, and `null` when none is scheduled: a recording
/// bubbled up "now" answers `bubbled: true` with a null `bubble_up_at`, one
/// scheduled for later `bubbled: false` with its time.
///
/// Answers `404 Not Found` for a recording the current user can't see. Every
/// person reads their own bubble-up, never anyone else's.
///
/// By link: a recording's `bubble_up_url` (`Recording`, `Todolist`,
/// `SearchResult`) answers this read. A notification's `bubble_up_url` names a
/// reading, whose bubble-up takes POST and DELETE only and answers this read
/// `404 Not Found`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampLinkAction(kind: "BubbleUp", pathSuffix: "bubble_up")
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/bubble_up.json")
operation GetBubbleUp {
  input: GetBubbleUpInput
  output: GetBubbleUpOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetBubbleUpInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure GetBubbleUpOutput {
  bubble_up_status: BubbleUpStatus
}

/// The current user's bubble-up of one recording.
structure BubbleUpStatus {
  /// True while the recording is bubbled up for the current user.
  @required
  bubbled: Boolean

  /// When a scheduled bubble-up resurfaces the recording. Always present;
  /// `null` when none is scheduled, including while it is bubbled up now.
  /// Required-presence with nullable value, like `Draft.scheduled_posting_at`.
  @required
  bubble_up_at: ISO8601Timestamp
}

/// Bubble up a recording for the current user, resurfacing it in the current
/// user's readings (the BC5 successor to "save"). Returns 204 No Content with
/// no body.
///
/// The `at` field controls timing. Send `"now"` to bubble up immediately, or a
/// scheduling keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or
/// an ISO8601 date (e.g. `"2026-09-10"`) to schedule it to resurface later.
/// NOTE: bc3 currently requires `at` — omitting it raises on the server
/// (`Date.iso8601(nil)`), so send `"now"` for the immediate case. The field is
/// modeled optional (not `@required`) so a future bc3 default (`params[:at] ||=
/// "now"`) makes omission mean "now" without an SDK change.
///
/// Idempotent: bubbling up an already-bubbled recording is set-membership and
/// still returns 204.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "BubbleUp", pathSuffix: "bubble_up")
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/bubble_up.json", code: 204)
operation CreateBubbleUp {
  input: CreateBubbleUpInput
  output: CreateBubbleUpOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateBubbleUpInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling
  /// keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601
  /// date (e.g. `"2026-09-10"`) schedules it to resurface later. bc3 requires a
  /// value — omitting `at` errors server-side (`Date.iso8601(nil)`) — so send
  /// `"now"` for the immediate case.
  at: String
}

structure CreateBubbleUpOutput {}

/// Remove the current user's bubble-up from a recording (returns 204 No Content).
/// Idempotent: popping an absent bubble-up also returns 204.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "BubbleUp", pathSuffix: "bubble_up")
@http(method: "DELETE", uri: "/{accountId}/recordings/{recordingId}/bubble_up.json", code: 204)
operation DeleteBubbleUp {
  input: DeleteBubbleUpInput
  output: DeleteBubbleUpOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DeleteBubbleUpInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId
}

structure DeleteBubbleUpOutput {}

// ===== Readable Bookmark, Unread and Star Operations =====
//
// These are the operations the server-provided links of SPEC.md §24 address
// that had no id-addressed equivalent: a bookmark by readable sgid (the route
// every `bookmark_url` names), a reading's unread state by readable sgid (the
// route every `unread_url` names), and a bucket's star (`star_url`). Each is
// also callable by sgid or id, like any operation.

/// Bookmark a readable (a recording or a project) for the current user, by
/// its `readable_sgid`. Returns 204 No Content. Idempotent: bookmarking an
/// already-bookmarked readable is set-membership and still returns 204.
///
/// This is the route a `bookmark_url` names; prefer the link method on the
/// model's typed bookmark link. Unlike CreateBookmark it answers no body and
/// accepts any readable visible to the current user, not only a bookmarkable
/// recording.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Bookmark", pathSuffix: "my/bookmarks/*")
@http(method: "PUT", uri: "/{accountId}/my/bookmarks/{readableSgid}", code: 204)
operation BookmarkReadable {
  input: BookmarkReadableInput
  output: BookmarkReadableOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure BookmarkReadableInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The readable's signed global id (`readable_sgid`).
  @required
  @httpLabel
  readableSgid: String
}

structure BookmarkReadableOutput {}

/// Mark one readable unread for the current user, by its `readable_sgid`.
/// Answers 200 with an empty body. A readable already unread is left as is.
///
/// This is the route an `unread_url` names; prefer the link method on the
/// notification's typed unread link.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Unread", pathSuffix: "my/unreads/*")
@http(method: "POST", uri: "/{accountId}/my/unreads/{readableSgid}", code: 200)
operation MarkReadableUnread {
  input: MarkReadableUnreadInput
  output: MarkReadableUnreadOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure MarkReadableUnreadInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The readable's signed global id (`readable_sgid`).
  @required
  @httpLabel
  readableSgid: String
}

structure MarkReadableUnreadOutput {}

/// Mark one readable read for the current user, by its `readable_sgid`.
/// Answers 200 with an empty body. A readable already read is left as is.
///
/// This is the route an `unread_url` names; prefer the link method on the
/// notification's typed unread link. MarkAsRead marks a batch.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Unread", pathSuffix: "my/unreads/*")
@http(method: "DELETE", uri: "/{accountId}/my/unreads/{readableSgid}", code: 200)
operation MarkReadableRead {
  input: MarkReadableReadInput
  output: MarkReadableReadOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure MarkReadableReadInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The readable's signed global id (`readable_sgid`).
  @required
  @httpLabel
  readableSgid: String
}

structure MarkReadableReadOutput {}

/// Get the current user's notification settings: whether notifications are on,
/// and how they are shown. The notifications themselves are GetMyNotifications.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/notifications.json")
operation GetMyNotificationSettings {
  input: GetMyNotificationSettingsInput
  output: GetMyNotificationSettingsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetMyNotificationSettingsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetMyNotificationSettingsOutput {

  settings: NotificationSettings
}

/// Choose whether Pings come first among the current user's notifications.
/// Returns the settings. `sort_pings_first` is the only setting this changes,
/// and it must be sent: without a value for it, the answer is 400.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/my/notifications.json")
operation UpdateMyNotificationSettings {
  input: UpdateMyNotificationSettingsInput
  output: UpdateMyNotificationSettingsOutput
  errors: [BadRequestError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateMyNotificationSettingsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Whether Pings sort above other notifications.
  @required
  sort_pings_first: Boolean
}

structure UpdateMyNotificationSettingsOutput {

  settings: NotificationSettings
}

/// Turn the current user's notifications on. The answered `state` may still be off.
///
/// Ends a snooze, or an off they chose with DisableMyNotifications, and
/// returns the settings. It changes nothing else, so the answered `state` is not always `on`: it is
/// `off_by_schedule` outside the person's scheduled hours, and `off_de_facto`
/// when their email, push and web notifications are each turned off.
/// Naturally idempotent: turning on notifications that are on changes nothing
/// and answers the same settings. Answers `403` to a caller that is not a
/// user, an agent included.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/my/notifications.json")
operation EnableMyNotifications {
  input: EnableMyNotificationsInput
  output: EnableMyNotificationsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure EnableMyNotificationsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure EnableMyNotificationsOutput {

  settings: NotificationSettings
}

/// Turn the current user's notifications off until they turn them on again.
///
/// EnableMyNotifications turns them on. Returns the settings, with `state`
/// `off_by_choice`; a snooze in progress ends with it.
///
/// Naturally idempotent: turning off notifications that are off changes
/// nothing and answers the same settings. Answers `403` to a caller that is
/// not a user, an agent included.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/my/notifications.json", code: 200)
operation DisableMyNotifications {
  input: DisableMyNotificationsInput
  output: DisableMyNotificationsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure DisableMyNotificationsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure DisableMyNotificationsOutput {

  settings: NotificationSettings
}

/// Snooze the current user's notifications for `duration` seconds.
/// Replaces an earlier snooze or a choice to turn them off. Returns the
/// settings: `state` is `snoozed`, and `refresh_at` is when the snooze ends. A
/// `duration` of 0 or less ends a snooze or an off by choice instead, as
/// EnableMyNotifications does. Repeating it makes no second snooze: the one
/// snooze restarts, so it ends that much later. Answers `403` to a caller that is
/// not a user, an agent included.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/my/notifications/snooze.json")
operation SnoozeMyNotifications {
  input: SnoozeMyNotificationsInput
  output: SnoozeMyNotificationsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure SnoozeMyNotificationsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// How long to snooze for, in seconds.
  @required
  duration: Integer
}

structure SnoozeMyNotificationsOutput {

  settings: NotificationSettings
}

/// Whether a person's notifications are on, and if not, why. Values from bc3
/// app/models/user/notifications_setting.rb (`#state`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
enum NotificationSettingsState {
    ON = "on"
    /// Paused until `refresh_at`.
    SNOOZED = "snoozed"
    /// Turned off by the person, until they turn them on again.
    OFF_BY_CHOICE = "off_by_choice"
    /// Outside the person's scheduled hours, until `refresh_at`.
    OFF_BY_SCHEDULE = "off_by_schedule"
    /// Email, push and web notifications are each turned off.
    OFF_DE_FACTO = "off_de_facto"
}

/// The current user's notification settings.
structure NotificationSettings {
  @required
  state: NotificationSettingsState

  /// Whether unread badges leave out the count.
  @required
  hide_badge_counts: Boolean

  /// Whether Pings sort above other notifications.
  @required
  sort_pings_first: Boolean

  /// Seconds until `refresh_at`, rounded up. Sent only with it.
  refresh_in: Integer

  /// When the current snooze or off-hours period ends, and so when to read the
  /// settings again. Absent when neither is running.
  refresh_at: ISO8601Timestamp
}

/// Star a bucket (a project or a folder) on the current user's home page.
/// Returns 204 No Content. 403 when the account cannot pin projects.
///
/// This is the route a `star_url` names; prefer the link method on the
/// model's typed star link.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Star", pathSuffix: "stars")
@http(method: "POST", uri: "/{accountId}/buckets/{bucketId}/stars.json", code: 204)
operation StarBucket {
  input: StarBucketInput
  output: StarBucketOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure StarBucketInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: Long
}

structure StarBucketOutput {}

/// Remove the current user's star from a bucket (a project or a folder).
/// Returns 204 No Content. 403 when the account cannot pin projects.
///
/// This is the route a `star_url` names; prefer the link method on the
/// model's typed star link.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "Star", pathSuffix: "stars")
@http(method: "DELETE", uri: "/{accountId}/buckets/{bucketId}/stars.json", code: 204)
operation UnstarBucket {
  input: UnstarBucketInput
  output: UnstarBucketOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UnstarBucketInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  bucketId: Long
}

structure UnstarBucketOutput {}

// ===== Notification Shapes =====

list NotificationList {
  member: Notification
}

list StringList {
  member: String
}

structure Notification {
  @required
  id: Long
  @required
  created_at: ISO8601Timestamp
  @required
  updated_at: ISO8601Timestamp

  /// The notification category: `inbox`, `chats`, `pings`, `bubbles`,
  /// or `mentions`.
  @required
  section: String
  @required
  unread_count: Integer
  unread_at: ISO8601Timestamp
  read_at: ISO8601Timestamp
  @required
  readable_sgid: String
  @required
  readable_identifier: String
  @required
  title: String
  @required
  type: String

  /// The icon a client shows for the item, finer-grained than `type`:
  /// `todo_added`, `todo_scheduled`, `kanban` or `subtask` for to-do,
  /// card and step events, and otherwise the readable's type in snake case
  /// (`recording`, `event`, …) (`My::ReadingsHelper#readable_icon_type`).
  /// Open-ended, so match the values you draw and fall back for the rest.
  @required
  icon_type: String

  @required
  bucket_name: String
  @required
  creator: Person
  content_excerpt: String
  @required
  app_url: String
  @required
  @basecampLink(kind: "Unread")
  unread_url: String
  @required
  @basecampLink(kind: "Bookmark")
  bookmark_url: String
  memory_url: String

  /// URL for the Bubble Up record covering this notification (BC5 addition).
  /// Eligibility-gated — only present on items the current user can bubble up.
  @basecampLink(kind: "BubbleUp")
  bubble_up_url: String

  /// Scheduled resurfacing time when this item is queued as a scheduled
  /// Bubble Up (BC5 addition). Absent when there is no scheduled time.
  bubble_up_at: ISO8601Timestamp

  @basecampLink(kind: "Subscription")
  subscription_url: String
  @required
  subscribed: Boolean
  previewable_attachments: PreviewableAttachmentList
  /// Present on ping notifications
  participants: PersonList
  /// Whether the ping has a custom name (pings only)
  named: Boolean
  /// Custom image URL (pings only)
  image_url: String

  /// The one image that stands for the ping (pings only): its custom image
  /// when one is set, the other person's avatar in a one-on-one, and
  /// otherwise the first four other people tiled into a circle, with a count
  /// of everyone when there are more. Absent on BC4.
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl

  /// The web address a link announcement points to, usually outside Basecamp;
  /// present only when the item is a link announcement.
  external_url: String
}

list PreviewableAttachmentList {
  member: PreviewableAttachment
}

/// A previewable file in a notification's content: an image, or a video or
/// document Basecamp can draw a thumbnail for. A notification carries at most
/// the first 10.
structure PreviewableAttachment {
  /// The attachment's id.
  id: Long

  @deprecated(message: "Never sent by Basecamp; read download_url for the file, or preview_url for an image of it", since: "2026-12")
  url: String

  @deprecated(message: "Never sent by Basecamp; read the notification's app_url instead", since: "2026-12")
  app_url: String

  content_type: String
  filename: String

  @deprecated(message: "Never sent by Basecamp; read byte_size instead", since: "2026-12")
  filesize: Long

  /// Pixel width of the original. Basecamp sends null when it doesn't know it.
  width: Integer
  /// Pixel height of the original. Basecamp sends null when it doesn't know it.
  height: Integer

  /// The caption written under the file. Null when it has none.
  caption: String

  /// Size of the file in bytes.
  byte_size: Long

  /// URL of the original file.
  @basecampAuthRoutableUrl
  download_url: String

  /// URL of a full-size preview image of the file.
  preview_url: String

  /// URL of a thumbnail image of the file, sized for a card.
  thumbnail_url: String

  /// Whether Basecamp can draw a preview of the file. Always true here, since a
  /// notification lists only previewable attachments.
  previewable: Boolean

  /// True while Basecamp is still making the preview, so the preview and
  /// thumbnail URLs may not show the file yet. Absent otherwise.
  processing_preview: Boolean

  /// Signed global ID for embedding the file in rich text. Same value as `sgid`.
  attachable_sgid: String

  /// Signed global ID for embedding the file in rich text.
  sgid: String

  /// URL to poll just after an upload for whether the preview is still being
  /// made. Basecamp answers it with 403 once the file is in use, as one in a
  /// notification is.
  status_url: String

  /// Basecamp's storage key for the file, the one its preview and download URLs
  /// are built from.
  key: String
}

// =============================================================================
// BATCH 17 - Out of Office
// =============================================================================

// ===== Out of Office Operations =====

/// Get the out of office status for a person
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/people/{personId}/out_of_office.json")
operation GetOutOfOffice {
  input: GetOutOfOfficeInput
  output: GetOutOfOfficeOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetOutOfOfficeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  personId: PersonId
}

structure GetOutOfOfficeOutput {

  outOfOffice: OutOfOffice
}

/// Enable or replace out of office for a person.
/// Admins on Pro Pack accounts can manage others; otherwise self only.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/people/{personId}/out_of_office.json")
operation EnableOutOfOffice {
  input: EnableOutOfOfficeInput
  output: EnableOutOfOfficeOutput
  errors: [ValidationError, ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure EnableOutOfOfficeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  personId: PersonId

  @required
  out_of_office: OutOfOfficePayload
}

structure OutOfOfficePayload {
  /// Start date in ISO 8601 format (YYYY-MM-DD)
  @required
  start_date: ISO8601Date

  /// End date in ISO 8601 format (YYYY-MM-DD)
  @required
  end_date: ISO8601Date
}

structure EnableOutOfOfficeOutput {

  outOfOffice: OutOfOffice
}

/// Disable out of office for a person.
/// Admins on Pro Pack accounts can manage others; otherwise self only.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/people/{personId}/out_of_office.json", code: 204)
operation DisableOutOfOffice {
  input: DisableOutOfOfficeInput
  output: DisableOutOfOfficeOutput
  errors: [ForbiddenError, UnauthorizedError, RateLimitError, InternalServerError]
}

structure DisableOutOfOfficeInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  personId: PersonId
}

structure DisableOutOfOfficeOutput {}

// ===== Out of Office Shapes =====

/// When out of office is not enabled, `enabled` is `false` and
/// `start_date`, `end_date`, and `back_on_date` are omitted.
structure OutOfOffice {
  person: OutOfOfficePerson
  enabled: Boolean
  ongoing: Boolean
  start_date: ISO8601Date
  end_date: ISO8601Date

  /// First working day after the out-of-office window ends.
  /// Omitted when out of office is not enabled.
  back_on_date: ISO8601Date
}

/// A person as bc3's `people/_person_minimal.json.jbuilder` renders them —
/// the same three-key partial behind UpcomingSchedulePerson and
/// MyAssignmentAssignee. All three keys are emitted unconditionally, so all
/// three are required.
structure OutOfOfficePerson {
  @required
  id: PersonId
  @required
  name: PersonName
  @required
  avatar_url: AvatarUrl
}

// =============================================================================
// BATCH 18 - People (Profile & Preferences)
// =============================================================================

// ===== Profile & Preferences Operations =====

/// Get the current user's preferences
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/preferences.json")
@basecampResourceRoute(kind: "MyPreferences")
operation GetMyPreferences {
  input: GetMyPreferencesInput
  output: GetMyPreferencesOutput
  errors: [UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetMyPreferencesInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure GetMyPreferencesOutput {

  preferences: Preferences
}

/// Update the current user's preferences.
/// Rejections arrive as a field-keyed 422
/// ({"errors": {"time_zone_name": ["is not included in the list"]}}), not the
/// flat {error} body.
@idempotent
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/my/preferences.json")
operation UpdateMyPreferences {
  input: UpdateMyPreferencesInput
  output: UpdateMyPreferencesOutput
  errors: [FieldValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure UpdateMyPreferencesInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  person: PreferencesPayload
}

structure PreferencesPayload {
  /// Time zone name. Accepts any valid Rails time zone name (e.g.
  /// "London", "UTC") as well as IANA identifiers (e.g.
  /// "America/Chicago"), which are normalized to the matching
  /// Rails-style name before saving.
  time_zone_name: String

  /// First day of the week: Sunday, Monday, Tuesday, etc.
  first_week_day: String

  /// Time display format: twelve_hour or twenty_four_hour
  time_format: String
}

structure UpdateMyPreferencesOutput {

  preferences: Preferences
}

// ===== Preferences Shapes =====

structure Preferences {
  url: String
  app_url: String

  /// Returned as a Rails-style name (e.g. "Central Time (US & Canada)").
  time_zone_name: String
  first_week_day: String
  time_format: String
}


// ===== Folders Operations =====
//
// Product noun vs. wire noun: the product calls these **folders**, the wire
// still says **stack**. Both spellings are load-bearing and neither is a typo —
// the operations, structures and generated methods use `Folder`, while the URI
// segment (`/stacks.json`) and the `type` discriminator (`"Stack"`) keep the
// original name. Anything matching on `type` must match `"Stack"`.
//
// Folders are per-user: they group projects on one person's home screen, and
// filing a project away for yourself changes nothing for anyone else. There is
// no account-wide folder, which is why the collection is flat rather than
// bucket-scoped.

/// List the authenticated user's folders in home-screen order.
///
/// Returns a bare array with no pagination envelope. Items are the base folder
/// shape: they carry `bucket_ids` but **not** the expanded `projects`, which
/// only the single-folder operations return.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/stacks.json")
operation ListFolders {
  input: ListFoldersInput
  output: ListFoldersOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListFoldersInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListFoldersOutput {
  folders: FolderList
}

/// Get one folder, with the projects grouped inside it expanded under `projects`.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/stacks/{folderId}")
@basecampResourceRoute(kind: "Folder")
operation GetFolder {
  input: GetFolderInput
  output: GetFolderOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetFolderInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  folderId: FolderId
}

structure GetFolderOutput {
  folder: FolderWithProjects
}

/// Create a folder for the authenticated user and file the given projects into it.
///
/// Returns 201 with the new folder and its expanded `projects`, placed at the
/// top of the home screen. Filing an all-access project the user has not joined
/// **grants** them access to it. Every id is preflighted: if any is archived,
/// trashed, or an invitation-only project the user is not on, the whole request
/// fails with 404 and nothing is created — there is no partial success.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/stacks.json", code: 201)
operation CreateFolder {
  input: CreateFolderInput
  output: CreateFolderOutput
  errors: [NotFoundError, FieldValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateFolderInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The folder's name. Defaults to `New folder` when blank, null, or omitted.
  name: String

  /// IDs of the projects to file into the folder — the same ids the folder
  /// reports back as `bucket_ids` and expands as `projects`. This does not
  /// round-trip under its own name. Omit it, or send null or an empty array,
  /// for an empty folder.
  project_ids: ProjectIdList
}

structure CreateFolderOutput {
  folder: FolderWithProjects
}

/// Rename a folder.
///
/// `name` is the only writable attribute; a folder's projects, ordering, and
/// image are managed elsewhere and an image parameter sent here is ignored.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/stacks/{folderId}")
operation UpdateFolder {
  input: UpdateFolderInput
  output: UpdateFolderOutput
  errors: [NotFoundError, FieldValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateFolderInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  folderId: FolderId

  /// The folder's new name. Blank is rejected with 422 — unlike create, update
  /// does not fall back to a default name.
  @required
  name: String
}

structure UpdateFolderOutput {
  folder: FolderWithProjects
}

/// Delete a folder and unpin its projects from the home screen (returns 204 No Content).
///
/// The projects themselves are not deleted and are not moved back out onto the
/// home screen; they simply stop appearing there until pinned again.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/stacks/{folderId}", code: 204)
operation DeleteFolder {
  input: DeleteFolderInput
  output: DeleteFolderOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteFolderInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  folderId: FolderId
}

structure DeleteFolderOutput {}

// ===== Folder Shapes =====

long FolderId

list ProjectIdList {
  member: ProjectId
}

list FolderList {
  member: Folder
}

/// A folder as the list returns it: the base shape, without expanded projects.
///
/// Deliberately distinct from FolderWithProjects. A single shape with an
/// optional `projects` member would make every list item declare a field the
/// list response never populates.
structure Folder {
  @required
  id: FolderId

  @required
  name: String

  /// Always the string `Stack` — the wire type kept its pre-rename name.
  @required
  type: String

  @required
  created_at: ISO8601Timestamp

  @required
  updated_at: ISO8601Timestamp

  /// IDs of the projects filed into this folder. Same ids as `project_ids` on
  /// create, and the ids FolderWithProjects expands under `projects`.
  @required
  bucket_ids: ProjectIdList

  @required
  is_emoji_only_name: Boolean

  @required
  @basecampLink(kind: "Star")
  star_url: String

  /// The API's gauges list for this folder's projects (ListGauges, filtered by
  /// `bucket_ids`); always emitted, `null` when none of them is gauged.
  /// `@required` models the presence — the nullability is layered on in the
  /// OpenAPI (smithy-build.json jsonAdd -> type: ["string","null"]), so Go types
  /// it *string because the value is nullable, not because the key is optional.
  @required
  gauges_url: String

  /// The viewer's colour customization for this folder; always emitted, `null`
  /// when unset. Required-and-nullable, like gauges_url.
  @required
  color: String

  /// The viewer's folder image; always emitted, `null` when unset. Read-only:
  /// there is no image create or update in v1. Required-and-nullable, like
  /// gauges_url.
  @required
  image_url: String

  @required
  url: String

  /// True when the folder is pinned on the current user's home screen. Only
  /// GetHome's `stacks` carry it; ListFolders and the single-folder operations
  /// omit it.
  bookmarked: Boolean

  /// The same gauges as gauges_url, as a web page (Mission Control) on the web
  /// host, for a person to open; `null` when `gauges_url` is. Optional, unlike
  /// gauges_url, so a server from before bc3 sent it still reads: absent and
  /// `null` both mean there is no page to open. Last in the shape so Kotlin's
  /// positional constructor arguments keep their places.
  gauges_app_url: String
}

/// One folder plus the projects grouped inside it, as get/create/update return it.
///
/// The `projects` entries are the shared project projection, minus the
/// `bookmarked` flag that only the projects index adds.
structure FolderWithProjects {
  @required
  id: FolderId

  @required
  name: String

  /// Always the string `Stack` — the wire type kept its pre-rename name.
  @required
  type: String

  @required
  created_at: ISO8601Timestamp

  @required
  updated_at: ISO8601Timestamp

  /// IDs of the projects filed into this folder — the same set `projects`
  /// expands.
  @required
  bucket_ids: ProjectIdList

  @required
  is_emoji_only_name: Boolean

  @required
  @basecampLink(kind: "Star")
  star_url: String

  /// The API's gauges list for this folder's projects; always emitted, `null`
  /// when none of them is gauged. Required-and-nullable (see Folder.gauges_url).
  @required
  gauges_url: String


  /// The viewer's colour customization for this folder; always emitted, `null`
  /// when unset. Required-and-nullable.
  @required
  color: String

  /// The viewer's folder image; always emitted, `null` when unset. Read-only.
  /// Required-and-nullable.
  @required
  image_url: String

  @required
  url: String

  /// The projects filed into this folder, expanded. Always emitted; empty for
  /// an empty folder.
  @required
  projects: ProjectList

  /// The same gauges as gauges_url, as a web page (Mission Control); `null`
  /// when `gauges_url` is. Optional and last (see Folder.gauges_app_url).
  gauges_app_url: String
}

// =============================================================================
// BATCH 21: Subtasks
// =============================================================================
//
// A subtask is a checklist item under a to-do or a card. It was born as a
// Kanban card step, and the wire keeps that history: the payload's `type` is
// `"Kanban::Step"` permanently and the shape is the `Subtask` structure
// (formerly `CardStep`), which to-dos and cards also embed under `steps`.
// These are the canonical flat routes bc3 documents in
// `doc/api/sections/subtasks.md` (BC3 #12659); the card-scoped
// `/card_tables/steps` spellings the CardSteps operations model stay served
// indefinitely as legacy aliases of the same records.

// ===== Subtask Operations =====

long SubtaskId

/// List a recording's subtasks, in position order
///
/// Only to-dos and cards hold subtasks; check for `subtasks_count` and
/// `subtasks_url` on the parent's JSON.
///
/// **Pagination**: Uses Link header (RFC5988). Follow the `next` rel URL
/// to fetch additional pages. X-Total-Count header provides total count.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampPagination(style: "link", totalCountHeader: "X-Total-Count", maxPageSize: 50)
@http(method: "GET", uri: "/{accountId}/recordings/{recordingId}/subtasks.json")
operation ListSubtasks {
  input: ListSubtasksInput
  output: ListSubtasksOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListSubtasksInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
  @httpQuery("page")
  page: Integer
}

structure ListSubtasksOutput {
  subtasks: SubtaskList
}

/// Get a subtask by ID
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/subtasks/{subtaskId}")
@basecampResourceRoute(kind: "Subtask", paths: ["buckets/{bucketId}/subtasks/{subtaskId}"])
operation GetSubtask {
  input: GetSubtaskInput
  output: GetSubtaskOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure GetSubtaskInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  subtaskId: SubtaskId
}

structure GetSubtaskOutput {
  subtask: Subtask
}

/// Create a subtask under a to-do or a card
///
/// Any other recording answers `403 Forbidden`.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/recordings/{recordingId}/subtasks.json", code: 201)
operation CreateSubtask {
  input: CreateSubtaskInput
  output: CreateSubtaskOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateSubtaskInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  recordingId: RecordingId

  @required
  title: String

  due_on: ISO8601Date
  assignee_ids: PersonIdList
}

structure CreateSubtaskOutput {
  subtask: Subtask
}

/// Update a subtask
///
/// A partial update: every omitted parameter is left unchanged. Clearing a
/// value takes an explicit send — `"due_on": null` clears the due date (an
/// empty string is accepted too, and is what the Ruby, Python and TypeScript
/// SDKs send, since they drop nil, None and undefined from the body);
/// `"assignee_ids": []` removes every assignee. Send at least one parameter:
/// an empty body is refused with `400 Bad Request`.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/subtasks/{subtaskId}")
operation UpdateSubtask {
  input: UpdateSubtaskInput
  output: UpdateSubtaskOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UpdateSubtaskInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  subtaskId: SubtaskId

  title: String
  @basecampClearable
  due_on: ISO8601Date
  assignee_ids: PersonIdList
}

structure UpdateSubtaskOutput {
  subtask: Subtask
}

/// Mark a subtask as completed
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "SubtaskCompletion", pathSuffix: "subtasks/*/completion")
@http(method: "POST", uri: "/{accountId}/subtasks/{subtaskId}/completion.json", code: 204)
operation CompleteSubtask {
  input: CompleteSubtaskInput
  output: CompleteSubtaskOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CompleteSubtaskInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  subtaskId: SubtaskId
}

structure CompleteSubtaskOutput {}

/// Mark a subtask as not completed
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@basecampLinkAction(kind: "SubtaskCompletion", pathSuffix: "subtasks/*/completion")
@http(method: "DELETE", uri: "/{accountId}/subtasks/{subtaskId}/completion.json", code: 204)
operation UncompleteSubtask {
  input: UncompleteSubtaskInput
  output: UncompleteSubtaskOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure UncompleteSubtaskInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  subtaskId: SubtaskId
}

structure UncompleteSubtaskOutput {}

/// Move a subtask to a new position among its siblings
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "PUT", uri: "/{accountId}/subtasks/{subtaskId}/position.json", code: 204)
operation RepositionSubtask {
  input: RepositionSubtaskInput
  output: RepositionSubtaskOutput
  errors: [NotFoundError, ValidationError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure RepositionSubtaskInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  subtaskId: SubtaskId

  /// The 1-based position to move it to
  @required
  position: Integer
}

structure RepositionSubtaskOutput {}

/// Delete a subtask
///
/// On accounts where deleting is limited to admins and the creator, everyone
/// else gets `403 Forbidden`.
@idempotent
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@basecampIdempotent(natural: true)
@http(method: "DELETE", uri: "/{accountId}/subtasks/{subtaskId}", code: 204)
operation DeleteSubtask {
  input: DeleteSubtaskInput
  output: DeleteSubtaskOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, InternalServerError]
}

structure DeleteSubtaskInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  subtaskId: SubtaskId
}

structure DeleteSubtaskOutput {}

// ===== Pings =====

/// A Ping's id is the id of the bucket that holds it (the bucket type is
/// "Circle", which is also the wire path), so the `bucket.id` a Ping's
/// recordings carry is the id GetPing takes.
long PingId

/// A Ping: a private conversation between people, held in its own bucket with
/// one Campfire. The Campfire's lines are read and written through the
/// Campfires service; `room_url` and `links.lines` name it.
structure Ping {
  /// The Ping's id, which is also its bucket's id.
  @required
  id: PingId

  @required
  created_at: ISO8601Timestamp

  @required
  updated_at: ISO8601Timestamp

  /// The Ping's name for the caller: its given name when `named`, else the
  /// names of the other people in it.
  @required
  title: String

  /// Whether someone gave the Ping a name.
  @required
  named: Boolean

  /// The Ping's own image, present only when one was uploaded.
  image_url: String

  @required
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl

  @required
  url: String

  @required
  app_url: String

  @required
  @basecampLink(kind: "Bookmark")
  bookmark_url: String

  /// The Ping's Campfire (`/buckets/{bucketId}/chats/{campfireId}.json`).
  @required
  room_url: String

  /// Present only when the Ping can be renamed: a group Ping, also when only
  /// one other person is left in it.
  edit_title_url: String

  @required
  links: PingLinks

  /// The people in the Ping other than the caller; the caller alone when
  /// nobody else is in it.
  @required
  people: PersonList
}

/// The Ping's Campfire endpoints, so a client need not derive them from
/// `room_url`. The wire object also repeats `url`, `app_url`, `bookmark_url`
/// and `edit_title_url` as `self`, `app`, `bookmark` and `edit_title`; those
/// are read from the Ping's own fields.
structure PingLinks {
  /// The Campfire's lines (`/buckets/{bucketId}/chats/{campfireId}/lines.json`).
  @required
  lines: String

  /// The Campfire's uploads.
  @required
  files: String
}

list PingList {
  member: Ping
}

/// Get Pings: the caller's active Pings that have a line in them, most
/// recently updated first, in one unpaginated response. Archived Pings, and
/// Pings no one has posted in yet, are not listed; GetPing reads either by id.
///
/// Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
/// caller cannot ping.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/circles.json")
operation ListPings {
  input: ListPingsInput
  output: ListPingsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListPingsInput {
  @required
  @httpLabel
  accountId: AccountId
}

structure ListPingsOutput {
  pings: PingList
}

/// Get a Ping by its id, which is its bucket's id.
///
/// Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
/// caller cannot ping, and `404 Not Found` for a bucket that is not a Ping the
/// caller is in.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/circles/{pingId}")
@basecampResourceRoute(kind: "Ping")
operation GetPing {
  input: GetPingInput
  output: GetPingOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetPingInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  pingId: PingId
}

structure GetPingOutput {
  ping: Ping
}

/// List the people, groups and Pings the current user can start a Ping with:
/// the Pings people-picker. One unpaginated array, people first.
///
/// Entries are polymorphic on `type`:
///
/// - `person`: `value` is the person's id as a JSON **integer**.
/// - `group`: a user group, or a Ping rendered as a group of its people; `value` is a **string** of comma-joined person ids (`"1,2,3"`).
/// - `circle`: an existing group Ping, offered only with `include_circle_entries`; `value` is the **string** `"circle:<id>"`.
///
/// Because `value` changes JSON type with `type`, it is modeled as a document
/// (raw JSON); switch on `type` before reading it. The entry is one shape
/// with the person-only keys optional, not a union: the array is internally
/// tagged on `type`, and none of the SDK generators decodes a tagged union. `rank` (1 for people, 2
/// for groups and Pings) is present only with `include_circle_entries`.
/// `out_of_office` dates are display strings localized for the viewer
/// (`Jan 5`), not ISO dates. A circle entry's `url` is a path, not a URL.
///
/// A public operation: any client may call it, third-party OAuth clients and
/// personal access tokens included. The gate is the caller's person: BC3
/// answers `403 Forbidden` when that person cannot ping.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/autocompletables/circles/people.json")
operation ListPingAutocompletables {
  input: ListPingAutocompletablesInput
  output: ListPingAutocompletablesOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure ListPingAutocompletablesInput {
  @required
  @httpLabel
  accountId: AccountId

  // BC3 casts people_only as a boolean, like its two siblings (bc3 #14803):
  // "false" or omitting it includes existing Pings.

  /// Leave out existing Pings; groups of the offered people stay. False or omitted includes them.
  @httpQuery("people_only")
  people_only: Boolean

  /// Offer existing group Pings as `circle` entries and add `rank` to every entry.
  @httpQuery("include_circle_entries")
  include_circle_entries: Boolean

  /// With include_circle_entries, also offer group Pings nobody has named.
  @httpQuery("include_unnamed_circles")
  include_unnamed_circles: Boolean
}

structure ListPingAutocompletablesOutput {
  autocompletables: PingAutocompletableList
}

list PingAutocompletableList {
  member: PingAutocompletable
}

/// One entry of a people picker, as bc3's `Autocompletables::PeopleSerializer`
/// renders it for the Pings picker (ListPingAutocompletables) and a project's
/// mention and assignee pickers (ListProjectAutocompletables). Which keys are
/// present depends on `type`; see ListPingAutocompletables.
structure PingAutocompletable {
  /// `person`, `group` or `circle`.
  @required
  type: String

  /// What a picker sends back: an integer person id for `person`, a string
  /// for `group` (`"1,2,3"`) and `circle` (`"circle:<id>"`). Raw JSON
  /// because its type changes with `type`.
  @required
  value: smithy.api#Document

  /// Display name. For a group or a named Ping it ends in the member count,
  /// `"Design (4)"`.
  @required
  @basecampSensitive(category: "pii", redact: true)
  name: PersonName

  @required
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl

  /// 1 for people, 2 for groups and Pings; only with include_circle_entries.
  rank: Integer

  /// Person only.
  client: Boolean

  /// Person only: true for an agent.
  agent: Boolean

  /// Person only.
  employee: Boolean

  /// Person only; `null` when the person has no company.
  company_id: Long

  /// Person only; `null` when the person has no company.
  @basecampSensitive(category: "pii", redact: true)
  company_name: CompanyName

  /// Person only: what a rich-text mention of them carries.
  mentionable: PingAutocompletableMentionable

  /// Person only: `removed` for a deleted person, else absent.
  status: String

  /// Person only, and only while they are out of office.
  out_of_office: PingAutocompletableOutOfOffice

  /// Circle only: the names of the Ping's other people, comma-separated.
  @basecampSensitive(category: "pii", redact: true)
  description: PersonName

  /// Circle only: the Ping's path in the web sidebar, not a full URL.
  url: String
}

structure PingAutocompletableMentionable {
  @required
  sgid: String

  @required
  gid: String

  @required
  @basecampSensitive(category: "pii", redact: true)
  name: PersonName

  /// Always `person`.
  @required
  type: String
}

/// Out-of-office dates as display strings localized for the viewer, such as
/// `Jan 5`, not ISO dates: bc3 renders them with `l(date, format: :short)`.
structure PingAutocompletableOutOfOffice {
  @required
  start_date: String

  @required
  end_date: String

  @required
  back_on_date: String
}

/// Find the group Pings that already hold everyone someone is about to ping,
/// so they can pick one up instead of starting another.
///
/// `matches` are the caller's active group Pings with all of `person_ids` in
/// them, whoever else they hold, most recently updated first, at most ten. The
/// Ping CreatePing would return for exactly these people is left out of it;
/// `forkable` is true when there is one, and is what makes CreatePing's
/// `new_group` worth offering.
///
/// `matches` is empty and `forkable` false when the people and the caller
/// don't make a group (more than one other person), when there are none, when
/// there are more than 20, and when the caller cannot reach any one of them.
///
/// Answers `403 Forbidden` when the caller cannot ping.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/my/sidebar/circles/group_matches.json")
operation GetMatchingPingGroups {
  input: GetMatchingPingGroupsInput
  output: GetMatchingPingGroupsOutput
  errors: [UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetMatchingPingGroupsInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Person ids of the people to ping, at most 20. The caller is counted in
  /// whether or not their own id is among them.
  @required
  @httpQuery("person_ids[]")
  person_ids: PersonIdList
}

structure GetMatchingPingGroupsOutput {
  /// Whether a Ping with exactly these people already exists, the one
  /// CreatePing returns unless `new_group` is true.
  @required
  forkable: Boolean

  /// Other group Pings with all of these people in them.
  @required
  matches: PingGroupMatchList
}

list PingGroupMatchList {
  member: PingGroupMatch
}

/// A group Ping GetMatchingPingGroups offers. A Ping without its Campfire, links
/// and bookmark; GetPing reads the rest by `id`.
structure PingGroupMatch {
  /// The Ping's id, which is also its bucket's id.
  @required
  id: PingId

  @required
  created_at: ISO8601Timestamp

  @required
  updated_at: ISO8601Timestamp

  /// The Ping's name for the caller: its given name when `named`, else the
  /// names of the other people in it.
  @required
  title: String

  /// Whether someone gave the Ping a name.
  @required
  named: Boolean

  /// The Ping's own image, present only when one was uploaded.
  image_url: String

  @required
  @basecampSensitive(category: "pii", redact: true)
  avatar_url: AvatarUrl

  @required
  url: String

  @required
  app_url: String

  /// The people in the Ping other than the caller.
  @required
  people: PersonList
}

/// Create a Ping with people, or return the one that already holds exactly
/// them.
///
/// The caller is always included. Without `new_group`, an existing active
/// Ping with exactly these people (the oldest, if several) is returned rather
/// than a second one created; with `new_group: true` and more than one other
/// person, a new group is created every time. Either way the answer is
/// `201 Created` with the Ping.
///
/// Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
/// caller cannot ping, and a bodiless `422` when nobody in the Ping would be a
/// person who can ping.
@basecampRetry(maxAttempts: 2, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "POST", uri: "/{accountId}/circles.json", code: 201)
operation CreatePing {
  input: CreatePingInput
  output: CreatePingOutput
  errors: [BareValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreatePingInput {
  @required
  @httpLabel
  accountId: AccountId

  /// Person ids of the people to ping. People the caller cannot reach are
  /// dropped.
  @required
  user_ids: PersonIdList

  /// Create a new group even when a Ping with exactly these people exists.
  new_group: Boolean
}

structure CreatePingOutput {
  ping: Ping
}

/// An embed's signed global id, an opaque string.
string EmbedSgid

/// Content from another site, such as a YouTube video, that rich text shows
/// inline. Put it in rich text as `<bc-attachment sgid="SGID"></bc-attachment>`
/// once its status is `active`; an embed that is not active shows as a link to
/// its URL.
structure Embed {
  @required
  url: String

  /// `pending` while Basecamp asks the provider about the URL, then `active`,
  /// or `not_found` when the provider has nothing to embed.
  @required
  status: EmbedStatus

  @required
  sgid: EmbedSgid

  /// The provider's oEmbed type, such as `video`, `rich` or `photo`. Present
  /// only when the embed is active.
  type: String

  /// Such as `embed/youtube-video`. Present only when the embed is active.
  content_type: String

  /// Present only when the embed is active, and null when the provider gave no
  /// image.
  image_url: String

  /// The provider's HTML, sanitized. Present only when the embed is active and
  /// the provider gave HTML; may be empty.
  content: String
}

/// Create an embed for a URL, or return the one Basecamp already has for it.
///
/// Answers `200 OK` with the embed either way. A new embed's status is
/// `pending`; get it about once a second until its status is `active` or
/// `not_found`.
///
/// Answers `422` (`{"error": "Basecamp can't embed this URL. Link to it
/// instead."}`) for a URL no provider embeds. Past 100 new embeds in an hour,
/// creating another answers `429` (`{"error": "Too many new embeds. Try again
/// later."}`) with no Retry-After; asking for an embed Basecamp already has
/// still works. That 429 is a verdict for the rest of the hour, not
/// throttling, so this operation declares `retryOn: [503]` and the 429
/// surfaces on the first attempt.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [503])
@basecampIdempotent(natural: true)
@http(method: "POST", uri: "/{accountId}/embeds.json")
operation CreateEmbed {
  input: CreateEmbedInput
  output: CreateEmbedOutput
  errors: [BadRequestError, ValidationError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateEmbedInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The URL of the content to embed.
  @required
  url: String
}

structure CreateEmbedOutput {
  embed: Embed
}

/// Get a web page's title, description and picture, or nothing if it has none.
///
/// To show a pasted link as a card. A page has no preview when it can't be
/// read, or gives no title or no description. For content that plays in place,
/// such as a video, see CreateEmbed.
///
/// Past 50 previews in an hour, asking for another answers `429` with no
/// Retry-After. That is a verdict for the rest of the hour, not throttling, so
/// this operation declares `retryOn: [503]` and the 429 surfaces on the first
/// attempt.
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [503])
@basecampIdempotent(natural: true)
@basecampEmptyAnswer(status: 204)
@http(method: "POST", uri: "/{accountId}/unfurl_link.json")
operation CreateLinkPreview {
  input: CreateLinkPreviewInput
  output: CreateLinkPreviewOutput
  errors: [BadRequestError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure CreateLinkPreviewInput {
  @required
  @httpLabel
  accountId: AccountId

  /// The address of the page.
  @required
  url: String
}

structure CreateLinkPreviewOutput {
  link_preview: LinkPreview
}

/// What a web page says about itself.
structure LinkPreview {
  @required
  title: String

  /// The page's own address for itself, or the one asked for when it gives no
  /// valid one.
  @required
  url: String

  @required
  description: String

  /// Null when the page names no picture.
  image: String
}

/// Get an embed by its sgid.
///
/// Answers `404 Not Found` for an sgid that does not name an embed.
@readonly
@basecampRetry(maxAttempts: 3, baseDelayMs: 1000, backoff: "exponential", retryOn: [429, 503])
@http(method: "GET", uri: "/{accountId}/embeds/{sgid}")
operation GetEmbed {
  input: GetEmbedInput
  output: GetEmbedOutput
  errors: [NotFoundError, UnauthorizedError, ForbiddenError, RateLimitError, InternalServerError]
}

structure GetEmbedInput {
  @required
  @httpLabel
  accountId: AccountId

  @required
  @httpLabel
  sgid: EmbedSgid
}

structure GetEmbedOutput {
  embed: Embed
}
