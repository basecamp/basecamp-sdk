/**
 * Basecamp TypeScript SDK
 *
 * Type-safe client for the Basecamp API.
 *
 * @example
 * ```ts
 * import { createBasecampClient } from "@37signals/basecamp";
 *
 * const client = createBasecampClient({
 *   accountId: "12345",
 *   accessToken: process.env.BASECAMP_TOKEN!,
 * });
 *
 * // High-level service methods
 * const projects = await client.projects.list();
 * const todo = await client.todos.create(todolistId, {
 *   content: "Ship the feature",
 *   assigneeIds: [userId],
 * });
 *
 * // Or use low-level typed API calls
 * const { data, error } = await client.GET("/projects.json");
 *
 * if (data) {
 *   console.log(data.map(p => p.name));
 * }
 * ```
 *
 * @packageDocumentation
 */

// Main client factory
export {
  createBasecampClient,
  VERSION,
  API_VERSION,
  type BasecampClient,
  type BasecampClientOptions,
  type TokenProvider,
  type RawClient,
} from "./client.js";

// Per-call request options (SPEC §13)
export { requestOptionsFor, type RequestOptions } from "./request-options.js";
export { CACHE_POLICY, type CachePolicy, type Observed, type ObservedPages } from "./cache.js";
export {
  FRESHNESS_MODE,
  NotConfirmedError,
  type FreshnessMode,
  type Freshness,
  type FreshAfterJar,
} from "./fresh-after.js";
export { PAGE_WALK, type PageWalk, type PageWalkStaging } from "./page-walk.js";
export {
  defaultExecutor,
  isNotModified,
  markNotModified,
  markWalkTag,
  walkTagOf,
  CacheMissError,
  TimeoutError,
  type DefaultExecutorOptions,
  type ExecutorRequest,
  type ExecutorRequestBody,
  type RequestBody,
  type RequestBodySource,
  type RequestExecutor,
  type RetryPolicy,
} from "./executor.js";

// Authentication strategies
export { type AuthStrategy, BearerAuth, bearerAuth } from "./auth-strategy.js";

// Pagination helpers
export { fetchAllPages, paginateAll } from "./client.js";

// Pagination types and utilities
export { ListResult, parseTotalCount, type ListMeta, type PaginationOptions, type Page, type PageReadOptions } from "./pagination.js";
export { parseNextLink, resolveURL, isSameOrigin } from "./pagination-utils.js";

// Download
export { type DownloadResult, filenameFromURL } from "./download.js";

// Server-provided links (SPEC section 24): one branded link type per kind
// (BookmarkLink, UnreadLink, ...) and its constructor (bookmarkLink(url), ...),
// all generated from the spec's link kinds.
export * from "./generated/links.js";
// URL resolution (SPEC section 25): client.resolveUrl's result types, and the
// generated kind union with each kind's operation and params.
export type {
  ResolvedUrl,
  ResolveUrlOptions,
  ResourceRef,
  ResourceKind,
  ResourceOperations,
  ResourceParams,
} from "./resolve-url.js";

// Errors
export {
  BasecampError,
  OutcomeUnknownError,
  PeopleConfirmationRequiredError,
  ContentVersionConflictError,
  Errors,
  errorFromParsedBody,
  errorFromResponse,
  isBasecampError,
  isErrorCode,
  type ErrorCode,
  type BasecampErrorOptions,
  type TemplateLibraryConfirmationPerson,
} from "./errors.js";

// Hooks
export {
  chainHooks,
  consoleHooks,
  noopHooks,
  safeInvoke,
  type BasecampHooks,
  type OperationInfo,
  type RequestInfo,
  type RequestResult,
  type OperationResult,
  type ConsoleHooksOptions,
} from "./hooks.js";

// =============================================================================
// Services - Generated from OpenAPI spec (spec-driven)
// =============================================================================

// Base service (for extending) - hand-written infrastructure
export { BaseService, type FetchResponse } from "./services/base.js";

// Authorization service - hand-written (OAuth flows not in OpenAPI spec)
export {
  AuthorizationService,
  type Identity,
  type AuthorizedAccount,
  type AuthorizationInfo,
  type GetAuthorizationInfoOptions,
} from "./services/authorization.js";

// Core services - generated
export {
  ProjectsService,
  type Project,
  type ListProjectOptions,
  type ListPageProjectOptions,
  type UpdateProjectWallpaperProjectOptions,
  type CreateProjectRequest,
  type UpdateProjectRequest,
  type ProjectDirectoryEntry,
  type ListProjectsDirectoryProjectOptions,
  type ListProjectsDirectoryPageProjectOptions,
} from "./generated/services/projects.js";

export {
  TodosService,
  type UpdateTodoRequest,
  type TodoFields,
  type TodoRepetitionScheduleAttributes,
} from "./services/todos-extensions.js";
export {
  type Todo,
  type ListTodoOptions,
  type ListTodosetTodosTodoOptions,
  type ListTodosetTodosPageTodoOptions,
  type ListPageTodoOptions,
  type CreateTodoRequest,
  type CreateTodosetTodoTodoRequest,
  type ReplaceTodoRequest,
  type RepositionTodoRequest,
} from "./generated/services/todos.js";

export {
  TodolistsService,
  type UpdateTodolistRequest,
  type TodolistFields,
} from "./services/todolists-extensions.js";
export {
  type Todolist,
  type GetTodolistOptions,
  type ListTodolistOptions,
  type ListPageTodolistOptions,
  type CreateTodolistRequest,
  type ReplaceTodolistRequest,
  type RepositionTodolistRequest,
} from "./generated/services/todolists.js";

export {
  TodosetsService,
  type Todoset,
} from "./generated/services/todosets.js";

export {
  HillChartsService,
  type UpdateSettingsHillChartRequest,
  type ListVersionsHillChartOptions,
  type ListVersionsPageHillChartOptions,
  type CreateVersionHillChartRequest,
} from "./generated/services/hill-charts.js";

export {
  PeopleService,
  type Person,
  type UpdateProjectAccessPeopleRequest,
  type UpdateProjectClientAccessPeopleRequest,
  type ListPingablePagePeopleOptions,
  type ListPagePeopleOptions,
  type ListForProjectPagePeopleOptions,
  type ListProjectAutocompletablesPeopleOptions,
} from "./generated/services/people.js";

// Communication services - generated
export {
  MessagesService,
  type Message,
  type CreateMessageRequest,
  type UpdateMessageRequest,
  type ListPageMessageOptions,
} from "./generated/services/messages.js";

// The plain name belongs to the mention composites (SPEC §18, Appendix F);
// everything else on the service is the generated surface.
export {
  CommentsService,
  type MentionPeopleSource,
} from "./services/comments-extensions.js";
export {
  type Comment,
  type CreateCommentRequest,
  type UpdateCommentRequest,
  type ListPageCommentOptions,
} from "./generated/services/comments.js";

// Mention helpers over Basecamp rich text: the read side describes what a text
// says it mentions, the write side renders a mention from a person the API
// returned. See src/services/mentions.ts for the trust boundary between them.
export {
  mentionedPersonIds,
  readMentions,
  personIdFromSGID,
  mentionMarkup,
  withMentions,
} from "./services/mentions.js";

export {
  CampfiresService,
  type Campfire,
  type CampfireLine,
  type Chatbot,
  type CreateChatbotCampfireRequest,
  type UpdateChatbotCampfireRequest,
  type CreateLineCampfireRequest,
  type CreateUploadCampfireOptions,
  type ListChatbotsPageCampfireOptions,
  type ListPageCampfireOptions,
  type ListLinesPageCampfireOptions,
  type ListUploadsPageCampfireOptions,
} from "./generated/services/campfires.js";

// Card services (kanban boards) - generated
export {
  CardTablesService,
  type CardTable,
} from "./generated/services/card-tables.js";

export {
  type Card,
  type AssignCardRequest,
  type CreateCardRequest,
  type UpdateVerbatimCardRequest,
  type MoveCardRequest,
  type ListPageCardOptions,
} from "./generated/services/cards.js";

// The plain names belong to the presence-aware composite. UpdateCardRequest is
// strictly wider than the generated shape: its dueOn also accepts null, to ask
// for an explicit clear, which goes on the wire as "due_on": "".
// UpdateVerbatimCardRequest above is the raw generated shape.
export {
  CardsService,
  type UpdateCardRequest,
} from "./services/cards-extensions.js";

export {
  CardColumnsService,
  type CardColumn,
  type CreateCardColumnRequest,
  type UpdateCardColumnRequest,
  type MoveCardColumnRequest,
  type SetColorCardColumnRequest,
} from "./generated/services/card-columns.js";

export {
  CardStepsService,
  type CreateCardStepRequest,
  type UpdateCardStepRequest,
} from "./generated/services/card-steps.js";

export {
  WormholesService,
  type Wormhole,
  type CreateWormholeRequest,
  type UpdateWormholeRequest,
} from "./generated/services/wormholes.js";

// Message services - generated
export {
  MessageBoardsService,
  type MessageBoard,
} from "./generated/services/message-boards.js";

export {
  MessageTypesService,
  type MessageType,
  type CreateMessageTypeRequest,
  type UpdateMessageTypeRequest,
  type ListPageMessageTypeOptions,
} from "./generated/services/message-types.js";

// Forwards service - generated
export {
  ForwardsService,
  type Inbox,
  type Forward,
  type ForwardReply,
  type ListRepliesPageForwardOptions,
  type ListPageForwardOptions,
} from "./generated/services/forwards.js";

// Checkins service - generated
export {
  CheckinsService,
  type Questionnaire,
  type Question,
  type Answer,
  type CreateQuestionCheckinRequest,
  type UpdateQuestionCheckinRequest,
  type CreateAnswerCheckinRequest,
  type UpdateAnswerCheckinRequest,
  type UpdateNotificationSettingsCheckinRequest,
  type RemindersPageCheckinOptions,
  type ListQuestionsPageCheckinOptions,
  type ListAnswersPageCheckinOptions,
  type AnswerersPageCheckinOptions,
  type ByPersonPageCheckinOptions,
} from "./generated/services/checkins.js";

// Client Portal services - generated
export {
  ClientApprovalsService,
  type ClientApproval,
  type ListPageClientApprovalOptions,
} from "./generated/services/client-approvals.js";

export {
  ClientCorrespondencesService,
  type ClientCorrespondence,
  type ListPageClientCorrespondenceOptions,
} from "./generated/services/client-correspondences.js";

export {
  ClientRepliesService,
  type ClientReply,
  type ListPageClientReplyOptions,
} from "./generated/services/client-replies.js";

export {
  ClientVisibilityService,
} from "./generated/services/client-visibility.js";

// Webhooks service - generated
export {
  WebhooksService,
  type Webhook,
  type CreateWebhookRequest,
  type UpdateWebhookRequest,
  type ListPageWebhookOptions,
} from "./generated/services/webhooks.js";

// Webhook Receiving Infrastructure (hand-written, uses generated types)
export {
  WebhookReceiver,
  WebhookVerificationError,
  type WebhookEventHandler,
  type WebhookMiddleware,
  type WebhookReceiverOptions,
  type HeaderAccessor,
} from "./webhooks/handler.js";
export { verifyWebhookSignature, signWebhookPayload } from "./webhooks/verify.js";
export {
  parseEventKind,
  WebhookEventKind,
  type WebhookEvent,
  type WebhookDelivery,
  type WebhookDeliveryRequest,
  type WebhookDeliveryResponse,
  type WebhookCopy,
} from "./webhooks/events.js";
export { createNodeHandler, type NodeHandlerOptions } from "./webhooks/adapters/node-http.js";

export {
  BookmarksService,
  type Bookmark,
  type BookmarkStatus,
  type ListMyBookmarksBookmarkOptions,
  type ListMyBookmarksPageBookmarkOptions,
} from "./generated/services/bookmarks.js";

export {
  EventFeedService,
  type PollEventsEventFeedOptions,
  type PollInboxEventFeedOptions,
} from "./generated/services/event-feed.js";

export {
  BubbleUpsService,
  type BubbleUpStatus,
  type CreateBubbleUpBubbleUpRequest,
} from "./generated/services/bubble-ups.js";

export {
  FoldersService,
  type Folder,
  type FolderWithProjects,
  type CreateFolderFolderRequest,
  type UpdateFolderFolderRequest,
} from "./generated/services/folders.js";

export {
  DraftsService,
  type Draft,
  type ListMyDraftsDraftOptions,
  type ListMyDraftsPageDraftOptions,
} from "./generated/services/drafts.js";

export {
  CalendarsService,
  type Calendar,
  type UpdateCalendarCalendarRequest,
} from "./generated/services/calendars.js";

export {
  MyNotesService,
  type MyNote,
  type UpdateMyNoteMyNoteRequest,
} from "./generated/services/my-notes.js";

export {
  SubscriptionsService,
  type Subscription,
  type GetSubscriptionOptions,
  type UpdateSubscriptionRequest,
} from "./generated/services/subscriptions.js";

export {
  EventsService,
  type Event,
  type ListPageEventOptions,
} from "./generated/services/events.js";

// File services
export {
  AttachmentsService,
  UploadedAttachment,
  type UploadSource,
  type UploadStreamSource,
  type UploadAttachmentOptions,
} from "./services/attachments-extensions.js";
export {
  type CreateDirectUploadAttachmentRequest,
} from "./generated/services/attachments.js";

export {
  VaultsService,
  type Vault,
  type CreateVaultRequest,
  type UpdateVaultRequest,
  type ListPageVaultOptions,
} from "./generated/services/vaults.js";

export {
  DocumentsService,
  type UpdateDocumentRequest,
  type DocumentFields,
} from "./services/documents-extensions.js";
export {
  type Document,
  type CreateDocumentRequest,
  type ReplaceDocumentRequest,
  type ListPageDocumentOptions,
} from "./generated/services/documents.js";

export {
  CloudFilesService,
  type CloudFile,
  type ListCloudFilesCloudFileOptions,
  type ListCloudFilesPageCloudFileOptions,
  type CreateCloudFileCloudFileRequest,
  type UpdateCloudFileCloudFileRequest,
} from "./generated/services/cloud-files.js";

export {
  GoogleDocumentsService,
  type GoogleDocument,
  type ListGoogleDocumentsGoogleDocumentOptions,
  type ListGoogleDocumentsPageGoogleDocumentOptions,
  type CreateGoogleDocumentGoogleDocumentRequest,
  type UpdateGoogleDocumentGoogleDocumentRequest,
} from "./generated/services/google-documents.js";

export { UploadsService } from "./services/uploads-extensions.js";
export {
  type Upload,
  type UploadVersion,
  type CreateUploadRequest,
  type UpdateUploadRequest,
  type CreateVersionUploadRequest,
  type ListVersionsPageUploadOptions,
  type ListPageUploadOptions,
} from "./generated/services/uploads.js";

// Schedule & Time services
export {
  SchedulesService,
  type UpdateScheduleEntryRequest,
  type ScheduleEntryFields,
} from "./services/schedules-extensions.js";
export {
  type Schedule,
  type ScheduleEntry,
  type CreateEntryScheduleRequest,
  type ReplaceEntryScheduleRequest,
  type ReplaceEntryOccurrenceScheduleRequest,
  type UpdateSettingsScheduleRequest,
  type ListEntriesScheduleOptions,
  type ListEntriesPageScheduleOptions,
} from "./generated/services/schedules.js";

export {
  TimesheetsService,
  type TimesheetEntry,
  type ForRecordingTimesheetOptions,
  type ForRecordingPageTimesheetOptions,
  type ForProjectTimesheetOptions,
  type ForProjectPageTimesheetOptions,
  type ReportTimesheetOptions,
} from "./generated/services/timesheets.js";

// TimelineEvent is declared by both timeline.ts and reports.ts (ReportsService
// returns the same entity). It is re-exported here once — from either module a
// second export would be a duplicate identifier.
export {
  TimelineService,
  type TimelineEvent,
  type ProjectTimelinePageTimelineOptions,
} from "./generated/services/timeline.js";

// Everything aggregates service - generated
export {
  EverythingService,
  type EverythingFile,
  type BucketTodosGroup,
  type BucketCardsGroup,
  type EverythingMessagesEverythingOptions,
  type EverythingMessagesPageEverythingOptions,
  type EverythingCommentsEverythingOptions,
  type EverythingCommentsPageEverythingOptions,
  type EverythingCheckinsEverythingOptions,
  type EverythingCheckinsPageEverythingOptions,
  type EverythingForwardsEverythingOptions,
  type EverythingForwardsPageEverythingOptions,
  type EverythingFilesEverythingOptions,
  type EverythingFilesPageEverythingOptions,
  type EverythingOpenTodosEverythingOptions,
  type EverythingOpenTodosPageEverythingOptions,
  type EverythingCompletedTodosEverythingOptions,
  type EverythingCompletedTodosPageEverythingOptions,
  type EverythingUnassignedTodosEverythingOptions,
  type EverythingUnassignedTodosPageEverythingOptions,
  type EverythingNoDueDateTodosEverythingOptions,
  type EverythingNoDueDateTodosPageEverythingOptions,
  type EverythingOpenCardsEverythingOptions,
  type EverythingOpenCardsPageEverythingOptions,
  type EverythingCompletedCardsEverythingOptions,
  type EverythingCompletedCardsPageEverythingOptions,
  type EverythingUnassignedCardsEverythingOptions,
  type EverythingUnassignedCardsPageEverythingOptions,
  type EverythingNoDueDateCardsEverythingOptions,
  type EverythingNoDueDateCardsPageEverythingOptions,
  type EverythingNotNowCardsEverythingOptions,
  type EverythingNotNowCardsPageEverythingOptions,
} from "./generated/services/everything.js";

// Search & Reports services - generated
export {
  SearchService,
  type SearchSearchOptions,
  type SearchPageSearchOptions,
} from "./generated/services/search.js";

// ReportsService carries the merged upcoming-schedule composites (SPEC §18,
// "Merged Upcoming Schedule"); the option types stay generated.
export {
  ReportsService,
  type MergedUpcomingSchedule,
  type UpcomingMergedOptions,
  type UpcomingScheduleEntry,
  type UpcomingAssignable,
} from "./services/reports-extensions.js";
export {
  type MyUpcomingScheduleReportOptions,
  type OverdueReportOptions,
  type PersonProgressReportOptions,
  type PersonProgressPageReportOptions,
  type ProgressPageReportOptions,
  type UpcomingReportOptions,
} from "./generated/services/reports.js";

// Internal service - generated. First-party clients only (Basecamp's own apps
// and CLI); other OAuth clients are refused (404 or 401).
// Unstable: may change or disappear without a major version.
export {
  InternalService,
  type CreateDeviceInternalRequest,
  type CreateReplyInternalRequest,
  type NavigationPingsInternalOptions,
  type UpdateDeviceInternalRequest,
} from "./generated/services/internal.js";

// Recording services - generated, plus the summarize composite
// (SPEC §18, Appendix F) that the plain service name carries.
export {
  RecordingsService,
  RecordingSummaryError,
  RecordingRoutingError,
  UnresolvedRecordingError,
  CampfireDiscoveryIncompleteError,
  BucketMismatchError,
  summarizableRecordingTypes,
  summarizableEventTypes,
  CAMPFIRE_INDEX_TTL_MS,
  MAX_CAMPFIRE_CANDIDATES,
  MAX_CAMPFIRE_LISTING,
  type RecordingRef,
  type RecordingSummary,
  type RecordingSummaryErrorKind,
  type RecordingReadSources,
} from "./services/recordings-extensions.js";
export {
  FilingError,
  FilingRefusedError,
  FilingMayHaveStartedError,
  FilingFailedError,
  FilingUnsettledError,
  filingContainerFor,
  filingContainerTakesFolders,
  type Filing,
  type FilingContainer,
  type FilingErrorKind,
  type FilingWaitOptions,
} from "./services/filing-wait.js";
export {
  type Recording,
  type ListRecordingOptions,
  type ListPageRecordingOptions,
  type MoveToVaultRecordingRequest,
  type MoveRecordingRequest,
  type CopyRecordingRequest,
} from "./generated/services/recordings.js";

// Templates service - generated
export {
  TemplatesService,
  type Template,
  type ListTemplateOptions,
  type ListPageTemplateOptions,
  type CreateTemplateRequest,
  type UpdateTemplateRequest,
  type CreateProjectTemplateRequest,
  type CreateLibraryCopyTemplateRequest,
} from "./generated/services/templates.js";

// Lineup service - generated
export {
  LineupService,
  type LineupMarker,
  type CreateLineupRequest,
  type UpdateLineupRequest,
} from "./generated/services/lineup.js";

// Organization services - generated
//
// No `TodolistGroup` type: #544 consolidated it and `TodolistOrGroup` into the
// one flat `Todolist` (exported above from ./generated/services/todolists.js),
// which is what this service's `list` and `create` now carry.
export {
  TodolistGroupsService,
  type CreateTodolistGroupRequest,
  type RepositionTodolistGroupRequest,
  type UpdateTodolistGroupRequest,
  type ListPageTodolistGroupOptions,
  type UngroupTodolistGroupTodolistGroupOptions,
} from "./generated/services/todolist-groups.js";

export {
  ToolsService,
  type Tool,
} from "./generated/services/tools.js";

export {
  DoorsService,
  type Door,
  type CreateDoorRequest,
  type UpdateDoorRequest,
} from "./generated/services/doors.js";

// Boosts service - generated
export {
  BoostsService,
  type Boost,
  type ListForRecordingBoostOptions,
  type ListForRecordingPageBoostOptions,
  type CreateForRecordingBoostRequest,
  type ListForEventBoostOptions,
  type ListForEventPageBoostOptions,
  type CreateForEventBoostRequest,
  type UpdateBoostRequest,
} from "./generated/services/boosts.js";

// Subtasks service - generated. Subtask is the one entity both services return
// (a Kanban::Step on the wire); CardStep is its deprecated former name.
export {
  SubtasksService,
  type Subtask,
  type CardStep,
  type ListSubtaskOptions,
  type ListPageSubtaskOptions,
  type CreateSubtaskRequest,
  type UpdateSubtaskRequest,
  type RepositionSubtaskRequest,
} from "./generated/services/subtasks.js";

// Pings service - generated. A Ping's id is its bucket's id.
export {
  PingsService,
  type CreatePingRequest,
  type PingAutocompletable,
  type ListPingAutocompletablesPingOptions,
} from "./generated/services/pings.js";

export {
  EmbedsService,
  type CreateEmbedRequest,
  type CreateLinkPreviewEmbedRequest,
} from "./generated/services/embeds.js";

// Account service - generated
export {
  AccountService,
} from "./generated/services/account.js";

// Gauges service - generated
export {
  GaugesService,
  type ListGaugeNeedlesPageGaugeOptions,
  type ListGaugesPageGaugeOptions,
} from "./generated/services/gauges.js";

// My Assignments service - generated
export {
  MyAssignmentsService,
  type ListMyAssignmentsByProjectMyAssignmentOptions,
  type ListMyAssignmentsByProjectPageMyAssignmentOptions,
  type ListMyAssigningsByProjectMyAssignmentOptions,
  type ListMyAssigningsByProjectPageMyAssignmentOptions,
  type ListMyOverdueAssigningsMyAssignmentOptions,
  type ListMyOverdueAssigningsPageMyAssignmentOptions,
  type ListMyCompletedAssigningsMyAssignmentOptions,
  type ListMyCompletedAssigningsPageMyAssignmentOptions,
  type ListMyCompletedAssignmentsMyAssignmentOptions,
  type ListMyCompletedAssignmentsPageMyAssignmentOptions,
} from "./generated/services/my-assignments.js";

// My Notifications service - generated
export {
  MyNotificationsService,
  type Notification,
  type BubbleUpsPageMyNotificationOptions,
  type UpdateMyNotificationSettingsMyNotificationRequest,
  type SnoozeMyNotificationsMyNotificationRequest,
} from "./generated/services/my-notifications.js";

// OpenTelemetry hooks
export {
  otelHooks,
  type OtelHooksOptions,
} from "./hooks/otel.js";

// =============================================================================
// OAuth
// =============================================================================

// OAuth types
export type {
  OAuthConfig,
  OAuthToken,
  ExchangeRequest,
  RefreshRequest,
  RawTokenResponse,
  OAuthErrorResponse,
  ProtectedResourceMetadata,
  FallbackReason,
  DiscoverySelectionErrorReason,
  DiscoverFromResourceResult,
  DeviceAuthorization,
} from "./oauth/types.js";

// OAuth discovery (single-hop RFC 8414 + resource-first RFC 9728)
export {
  discover,
  discoverProtectedResource,
  discoverFromResource,
  discoverLaunchpad,
  requireOriginRoot,
  DiscoverySelectionError,
  LAUNCHPAD_BASE_URL,
  type DiscoverOptions,
  type DiscoverFromResourceOptions,
} from "./oauth/discovery.js";

// Device authorization grant (RFC 8628)
export {
  requestDeviceAuthorization,
  pollDeviceToken,
  DEVICE_CODE_GRANT_TYPE,
  type RequestDeviceAuthorizationParams,
  type PollDeviceTokenParams,
  type MonotonicClock,
} from "./oauth/device.js";
export {
  performDeviceLogin,
  type DeviceLoginOptions,
} from "./oauth/device-login.js";
export {
  DeviceFlowError,
  type DeviceFlowReason,
} from "./oauth/device-errors.js";

// Interactive login (authorization-code flow orchestrator)
export {
  performInteractiveLogin,
  type InteractiveLoginOptions,
} from "./oauth/interactive-login.js";

export {
  exchangeCode,
  refreshToken,
  isTokenExpired,
  type TokenOptions,
} from "./oauth/exchange.js";

// PKCE utilities
export {
  generatePKCE,
  generateState,
  type PKCE,
} from "./oauth/pkce.js";

// =============================================================================
// Security Utilities
// =============================================================================

export {
  redactHeaders,
  redactHeadersRecord,
} from "./security.js";

// Configuration entry checks: exactly the checks the client applies to
// `developmentHttpHosts` (SPEC.md §9) and `webOrigins` (SPEC.md §24) at
// construction, for an app that builds those lists at run time.
export { developmentHttpHostRefusal, type ConfigRefusal } from "./security.js";
export { webOriginRefusal } from "./resolve-url.js";

// Re-export generated types
export type { paths } from "./generated/schema.js";
// The operation map the raw client is typed with: `paths` with open enums as plain string (see wire-paths.ts).
export type { WirePaths, WidenOpenEnums } from "./wire-paths.js";

// Schedule entry bounds: a date for an all-day entry, an instant otherwise (SPEC.md §10).
export { parseFlexibleTime, type FlexibleTime } from "./flexible-time.js";

// Open enums (SPEC.md §10, Open Enums): each name is both a value object of the
// known values (RecordingType.KanbanCard) and a type that admits any string.
export {
  AdmissionsPolicy,
  DevicePlatform,
  EmbedStatus,
  FilingStatus,
  FirstWeekDay,
  GoogleDocumentType,
  NotificationSettingsState,
  ProjectConstructionStatus,
  ProjectPurpose,
  ProjectStatus,
  RecordingStatus,
  RecordingType,
  RecurrenceFrequency,
} from "./generated/enums.js";
