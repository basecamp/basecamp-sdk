/**
 * Basecamp TypeScript SDK Client
 *
 * Creates a type-safe client for the Basecamp API using openapi-fetch.
 * Includes middleware for authentication, retry with exponential backoff,
 * and ETag-based caching.
 */

import createClient, { type Middleware } from "openapi-fetch";
import { literalQueryMiddleware } from "./literal-query.js";
import type { paths } from "./generated/schema.js";
import type { WirePaths } from "./wire-paths.js";
import metadata from "./generated/metadata.js";
import { PATH_TO_OPERATION } from "./generated/path-mapping.js";
import type { BasecampHooks, OperationInfo, RequestResult } from "./hooks.js";
import { BasecampError, Errors, noteCacheDirective, noteIdempotencyKey, renderThrown, withIdempotencyKey } from "./errors.js";
import { assertCredentialBaseUrl, assertRequestTimeoutMs, normalizeDevelopmentHttpHosts, requireSameOrigin } from "./security.js";
import { parseNextLink, resolveURL, isSameOrigin, DEFAULT_MAX_PAGES, assertValidMaxPages } from "./pagination-utils.js";
import type { Page } from "./pagination.js";
import { type AuthStrategy, bearerAuth } from "./auth-strategy.js";
import { createDownloadURL, type DownloadResult } from "./download.js";
import { createDefaultTransport, recordCredentialHeaders, refuseUnsendableCredentials } from "./redirect.js";
import { CACHE_POLICY, noteRevalidation, observe, observePages, policyOf, untalliedSignal, type Observed, type ObservedPages } from "./cache.js";
import {
  bodyLength,
  openBody,
  reportWholeBodySent,
  mapExecutorError,
  hookError,
  markClientBase,
  markExecutorClient,
  isNotModified,
  requestBodyFor,
  retryPolicyFor,
  sendsOnce,
  stagingOf,
  walkTagOf,
  type ExecutorRequest,
  type ExecutorRequestBody,
  type RequestExecutor,
} from "./executor.js";
import {
  applyRequestOptions,
  bindOperation,
  bindRequestOptions,
  callerSetsHeader,
  ownCallerHeaderNames,
  deferUntilOptions,
  operationFor,
  refuseConfigureUnderExecutor,
  requestOptionsFor,
  snapshotRequestOptions,
  withCachePolicyValue,
  withSignal,
  withoutPageWalk,
  type RequestOptions,
} from "./request-options.js";
import { registerPageWalks, walkIn, type PageWalk, type PageWalkStaging } from "./page-walk.js";
import {
  Consistency,
  FRESHNESS_MODE,
  isInProgressRefusal,
  isNaturallyIdempotentPost,
  isUnsupportedRefusal,
  mayHaveBeenSent,
  mintIdempotencyKey,
  needsIdempotencyKey,
  requireFresh,
  type FreshAfterJar,
  type FreshTicket,
} from "./fresh-after.js";
import { registerLinkContext } from "./links.js";
import { normalizeWebOrigins, resolveUrl, type ResolvedUrl, type ResolveUrlOptions } from "./resolve-url.js";
import type { Link, LinkKind } from "./generated/links.js";
import {
  DEFAULT_RETRY_CONFIG,
  NO_RETRY_CONFIG,
  TerminalRetryError,
  WithheldRetry,
  executeWithRetry,
  type RetryConfig,
  type RetryEmit,
  type RetryGate,
} from "./retry.js";

// ============================================================================
// Services - Generated from OpenAPI spec (spec-driven, not hand-written)
// ============================================================================
import { ProjectsService } from "./generated/services/projects.js";
import { TodosService } from "./services/todos-extensions.js";
import { TodolistsService } from "./services/todolists-extensions.js";
import { TodosetsService } from "./generated/services/todosets.js";
import { HillChartsService } from "./generated/services/hill-charts.js";
import { PeopleService } from "./generated/services/people.js";
import { MessagesService } from "./generated/services/messages.js";
import { CommentsService } from "./services/comments-extensions.js";
import { CampfiresService } from "./generated/services/campfires.js";
import { CardTablesService } from "./generated/services/card-tables.js";
import { CardsService } from "./services/cards-extensions.js";
import { CardColumnsService } from "./generated/services/card-columns.js";
import { CardStepsService } from "./generated/services/card-steps.js";
import { WormholesService } from "./generated/services/wormholes.js";
import { MessageBoardsService } from "./generated/services/message-boards.js";
import { MessageTypesService } from "./generated/services/message-types.js";
import { ForwardsService } from "./generated/services/forwards.js";
import { CheckinsService } from "./generated/services/checkins.js";
import { ClientApprovalsService } from "./generated/services/client-approvals.js";
import { ClientCorrespondencesService } from "./generated/services/client-correspondences.js";
import { ClientRepliesService } from "./generated/services/client-replies.js";
import { WebhooksService } from "./generated/services/webhooks.js";
import { BookmarksService } from "./generated/services/bookmarks.js";
import { EventFeedService } from "./generated/services/event-feed.js";
import { BubbleUpsService } from "./generated/services/bubble-ups.js";
import { FoldersService } from "./generated/services/folders.js";
import { DraftsService } from "./generated/services/drafts.js";
import { InternalService } from "./generated/services/internal.js";
import { CalendarsService } from "./generated/services/calendars.js";
import { MyNotesService } from "./generated/services/my-notes.js";
import { SubscriptionsService } from "./generated/services/subscriptions.js";
import { AttachmentsService } from "./services/attachments-extensions.js";
import { VaultsService } from "./generated/services/vaults.js";
import { DocumentsService } from "./services/documents-extensions.js";
import { UploadsService } from "./services/uploads-extensions.js";
import { CloudFilesService } from "./generated/services/cloud-files.js";
import { GoogleDocumentsService } from "./generated/services/google-documents.js";
import { SchedulesService } from "./services/schedules-extensions.js";
import { EventsService } from "./generated/services/events.js";
import { RecordingsService } from "./services/recordings-extensions.js";
import { SearchService } from "./generated/services/search.js";
import { ReportsService } from "./services/reports-extensions.js";
import { TemplatesService } from "./generated/services/templates.js";
import { LineupService } from "./generated/services/lineup.js";
import { TodolistGroupsService } from "./generated/services/todolist-groups.js";
import { ToolsService } from "./generated/services/tools.js";
import { DoorsService } from "./generated/services/doors.js";
import { TimesheetsService } from "./generated/services/timesheets.js";
import { TimelineService } from "./generated/services/timeline.js";
import { EverythingService } from "./generated/services/everything.js";
import { ClientVisibilityService } from "./generated/services/client-visibility.js";
import { BoostsService } from "./generated/services/boosts.js";
import { SubtasksService } from "./generated/services/subtasks.js";
import { PingsService } from "./generated/services/pings.js";
import { EmbedsService } from "./generated/services/embeds.js";
import { AccountService } from "./generated/services/account.js";
import { GaugesService } from "./generated/services/gauges.js";
import { MyAssignmentsService } from "./generated/services/my-assignments.js";
import { MyNotificationsService } from "./generated/services/my-notifications.js";

// ============================================================================
// Services - Hand-written (not spec-driven, e.g., OAuth flows)
// ============================================================================
import { AuthorizationService } from "./services/authorization.js";

// Re-export types for consumer convenience
export type { paths };

/** The snapshot an executor gets for a call made without options. */
const EMPTY_OPTIONS: RequestOptions = snapshotRequestOptions({})!;

/**
 * The schema with its link members as plain strings. openapi-fetch maps every
 * response through its `Readable` type, which turns a branded string into an
 * object of the string's methods, so a raw read of `bookmark_url` would not
 * be a string. The raw client is typed over this view instead; the service
 * methods keep the branded models (SPEC section 24 "Link Values"). Any other
 * string, an open enum's `(string & {})` included, is left as it is rather
 * than recursed into as an object (SPEC section 10 "Open Enums").
 */
export type UnbrandedLinks<T> = T extends Link<LinkKind>
  ? string
  : T extends string
    ? T
    : T extends object
      ? { [K in keyof T]: UnbrandedLinks<T[K]> }
      : T;

/**
 * Raw client type from openapi-fetch.
 * Use this when you need direct access to GET/POST/PUT/DELETE methods. Link
 * members read as plain strings here; pass one to a `ByLink` method through
 * its kind's constructor (`bookmarkLink(url)`, ...).
 */
export type RawClient = ReturnType<typeof createClient<UnbrandedLinks<WirePaths>>>;

/**
 * Enhanced Basecamp client with hooks support and service accessors.
 * Wraps the raw openapi-fetch client with observability features.
 */
export interface BasecampClient extends RawClient {
  /** The underlying raw client (for advanced use cases) */
  readonly raw: RawClient;
  /** Hooks for observability (if configured) */
  readonly hooks?: BasecampHooks;

  /**
   * Resolves a Basecamp URL from outside the program (a deep link, a push
   * target, an `app_url`) to the modeled read it addresses, offline and
   * without guessing (SPEC section 25). Pure and synchronous; it sends nothing.
   *
   * The URL is this client's when it is on the configured `baseUrl`'s origin
   * or that origin's family (the four production Basecamp hosts are one), or
   * on one of `options.origins`; and its account segment is this client's
   * `accountId`. `baseUrl`'s path is not read.
   *
   * @returns a {@link ResolvedUrl}: `resource` (kind, operation, ids),
   *   `other_account`, `unrecognized`, `foreign` or `invalid`.
   * @throws BasecampError with code `usage` only for a malformed `options.origins` entry.
   */
  resolveUrl(url: string, options?: ResolveUrlOptions): ResolvedUrl;

  // =========================================================================
  // Service Accessors
  // =========================================================================

  /** Projects service - list, get, create, update, trash, archive, and unarchive projects */
  readonly projects: ProjectsService;
  /** Todos service - list, get, create, update, complete, and manage todos */
  readonly todos: TodosService;
  /** Todolists service - list, get, create, update, edit, and replace todo lists */
  readonly todolists: TodolistsService;
  /** Todosets service - get todo sets (container for todo lists) */
  readonly todosets: TodosetsService;
  /** Hill charts service - get and update hill chart settings */
  readonly hillCharts: HillChartsService;
  /** People service - list, get, and manage people in your account */
  readonly people: PeopleService;
  /** Authorization service - get authorization info and identity */
  readonly authorization: AuthorizationService;
  /** Messages service - list, get, create, update, pin/unpin messages */
  readonly messages: MessagesService;
  /** Comments service - list, get, create, and update comments */
  readonly comments: CommentsService;
  /** Campfires service - list, get campfires and manage lines */
  readonly campfires: CampfiresService;
  /** Card tables service - get card tables (kanban boards) */
  readonly cardTables: CardTablesService;
  /** Cards service - list, get, create, update, and move cards */
  readonly cards: CardsService;
  /** Card columns service - get, create, update, and manage columns */
  readonly cardColumns: CardColumnsService;
  /** Card steps service - create, update, complete, and manage card steps */
  readonly cardSteps: CardStepsService;
  /** Wormholes service - create, update, and delete card-table wormholes */
  readonly wormholes: WormholesService;
  /** Message boards service - get message boards */
  readonly messageBoards: MessageBoardsService;
  /** Message types service - list, get, create, update, delete message types */
  readonly messageTypes: MessageTypesService;
  /** Forwards service - manage email forwards and replies */
  readonly forwards: ForwardsService;
  /** Checkins service - manage questionnaires, questions, and answers */
  readonly checkins: CheckinsService;
  /** Client approvals service - list and get client approvals */
  readonly clientApprovals: ClientApprovalsService;
  /** Client correspondences service - list and get client correspondences */
  readonly clientCorrespondences: ClientCorrespondencesService;
  /** Client replies service - list and get client replies */
  readonly clientReplies: ClientRepliesService;
  /** Webhooks service - create, update, delete webhooks */
  readonly webhooks: WebhooksService;
  /** Bookmarks service - the current user's personal bookmarks */
  readonly bookmarks: BookmarksService;
  /** Event Feed service - the account event feed, the agent inbox, and stream tickets (SPEC §23 wire layer) */
  readonly eventFeed: EventFeedService;
  /** Bubble Ups service - bubble a recording up and back down in the current user's readings */
  readonly bubbleUps: BubbleUpsService;

  /** Folders service - the current user's home-screen folders (wire type "Stack") */
  readonly folders: FoldersService;

  /** Drafts service - the current user's unpublished drafts */
  readonly drafts: DraftsService;

  /**
   * Internal service - operations only first-party clients (Basecamp's own
   * apps and CLI) may call. Other OAuth clients are
   * refused (404), and these may change or disappear without a major version.
   */
  readonly internal: InternalService;

  /** Calendars service - per-account calendars (show + update) */
  readonly calendars: CalendarsService;

  /** MyNotes service - the current user's scratchpad note */
  readonly myNotes: MyNotesService;

  /** Subscriptions service - manage notification subscriptions */
  readonly subscriptions: SubscriptionsService;
  /** Attachments service - upload files for embedding in rich text */
  readonly attachments: AttachmentsService;
  /** Vaults service - manage folders in the Files tool */
  readonly vaults: VaultsService;
  /** Documents service - manage documents in vaults */
  readonly documents: DocumentsService;
  /** Uploads service - manage files in vaults */
  readonly uploads: UploadsService;
  /** Cloud files service - manage links to files on external services in vaults */
  readonly cloudFiles: CloudFilesService;
  /** Google documents service - manage links to Google Workspace documents in vaults */
  readonly googleDocuments: GoogleDocumentsService;
  /** Schedules service - manage schedules and calendar entries */
  readonly schedules: SchedulesService;
  /** Events service - view recording change events */
  readonly events: EventsService;
  /** Recordings service - manage recordings (base type for most content) */
  readonly recordings: RecordingsService;
  /** Search service - full-text search across all content */
  readonly search: SearchService;
  /** Reports service - timesheet and other reports */
  readonly reports: ReportsService;
  /** Templates service - manage project templates */
  readonly templates: TemplatesService;
  /** Lineup service - manage timeline markers */
  readonly lineup: LineupService;
  /** Todolist groups service - manage groups within todolists */
  readonly todolistGroups: TodolistGroupsService;
  /** Tools service - manage project dock tools */
  readonly tools: ToolsService;
  /** Doors service - manage a project's external links (dock doors) */
  readonly doors: DoorsService;
  /** Timesheets service - get timesheet data */
  readonly timesheets: TimesheetsService;
  /** Timeline service - get project timeline */
  readonly timeline: TimelineService;
  /** Everything service - account-wide aggregate listings */
  readonly everything: EverythingService;
  /** Client visibility service - manage client visibility */
  readonly clientVisibility: ClientVisibilityService;
  /** Boosts service - manage recording boosts */
  readonly boosts: BoostsService;
  /** Subtasks service - checklist items under to-dos and cards */
  readonly subtasks: SubtasksService;
  /** Pings service - private conversations, each with their own Campfire */
  readonly pings: PingsService;
  readonly embeds: EmbedsService;
  /** Account service - get and update account settings */
  readonly account: AccountService;
  /** Gauges service - manage project progress gauges */
  readonly gauges: GaugesService;
  /** My assignments service - get current user's assignments */
  readonly myAssignments: MyAssignmentsService;
  /** My notifications service - get and manage notifications */
  readonly myNotifications: MyNotificationsService;
  /**
   * Download file content from any API-routable download URL. The request
   * options reach hop 1 (the API request) only; hop 2 is the bare signed URL.
   */
  downloadURL(rawURL: string, requestOptions?: RequestOptions): Promise<DownloadResult>;
  /**
   * Cached-then-fresh over any read (SPEC "Reactive reads"): pass a closure
   * that hands the options it is given to every call it makes.
   *
   * On a client built with an app executor, or with the SDK's ETag cache on
   * (`enableCache`), the first pass is one read with the cache-only policy
   * (`CACHE_POLICY`, and `Cache-Control: only-if-cached`): its success is
   * emitted with `source: "cache"`, and any error (a `cache_miss`, say)
   * emits nothing, except a cancellation of the caller's signal, which ends
   * the stream. The network pass always runs after it, with the network-only
   * policy (`Cache-Control: no-cache`: revalidate with the origin); its error
   * ends the stream after any cache emission. With neither there is nothing
   * local to ask, so the stream is the network emission alone.
   *
   * Leaving a `for await` loop early (or calling the iterator's `return()`)
   * aborts the request in flight; to cancel an iterator that is merely
   * dropped, pass a `signal` in the options.
   *
   * @example
   * ```ts
   * for await (const { value, source } of client.observe((o) => client.projects.get(id, o))) {
   *   render(value, source);
   * }
   * ```
   */
  observe<T>(read: (options: RequestOptions) => Promise<T>, options?: RequestOptions): AsyncIterable<Observed<T>>;
  /**
   * Cached-then-fresh over a whole paginated list, one page at a time (SPEC
   * "Reactive reads", observePages). Pass a page sibling as a closure over the
   * continuation and the options it is given.
   *
   * With a cache to ask (an app executor, or `enableCache`), the first
   * emission is the cached list: page 1 read with the cache-only policy and,
   * when its stored walk tag names a page walk's first page, each next page
   * the same walk stored, up to the first that misses or another read stored
   * (SPEC "Page walks"); `complete` when the last of them has no `next`. The
   * network emission always follows: every page, walked with the
   * network-only policy as one page walk (`PAGE_WALK`), its `notModified`
   * true when every page's request was a revalidation, as `observe`'s is,
   * and the cache emission held as many pages. An error ends the stream after any
   * cache emission; leaving a `for await` early aborts the read in flight.
   *
   * @example
   * ```ts
   * for await (const { pages, source, complete } of client.observePages((continuation, o) =>
   *   client.projects.listPage({ continuation }, o))) {
   *   render(pages.flatMap((p) => p.items), source, complete);
   * }
   * ```
   */
  observePages<T>(
    readPage: (continuation: string | undefined, options: RequestOptions) => Promise<Page<T>>,
    options?: RequestOptions,
  ): AsyncIterable<ObservedPages<T>>;

  /**
   * The client's read-your-writes tokens (SPEC §13 "Read-Your-Writes
   * Tokens"): `tokens()` lists the live ones, oldest first; `absorb(token)`
   * adds one received outside the SDK; `clear()` drops them all. The SDK
   * captures and sends tokens itself; this is for traffic it does not send.
   */
  readonly freshAfter: FreshAfterJar;

  /**
   * Whether a RequestBody's `onProgress` fires on this client: true on the
   * SDK's own stack, and under an executor what it declares
   * (`supportsUploadProgress`, false when absent). Show an indeterminate
   * state when false.
   */
  readonly supportsUploadProgress: boolean;
}

/**
 * Token provider - either a static token string or an async function that returns a token.
 * Use an async function for token refresh scenarios.
 */
export type TokenProvider = string | (() => Promise<string>);

/**
 * Configuration options for creating a Basecamp client.
 */
export interface BasecampClientOptions {
  /** Basecamp account ID (found in your Basecamp URL) */
  accountId: string;
  /** OAuth access token or async function that returns one */
  accessToken?: TokenProvider;
  /** Authentication strategy (alternative to accessToken for custom auth schemes) */
  auth?: AuthStrategy;
  /** Base URL override (defaults to https://3.basecampapi.com/{accountId}) */
  baseUrl?: string;
  /** User-Agent header (defaults to basecamp-sdk-ts/VERSION (api:API_VERSION)) */
  userAgent?: string;
  /** Enable ETag-based caching (defaults to false) */
  enableCache?: boolean;
  /** Enable automatic retry on 429/503 (defaults to true) */
  enableRetry?: boolean;
  /** Request timeout in milliseconds (defaults to 30000) */
  requestTimeoutMs?: number;
  /** Hooks for observability (logging, metrics, tracing) */
  hooks?: BasecampHooks;
  /** Maximum pages to follow during auto-pagination (defaults to 10,000) */
  maxPages?: number;
  /**
   * Hosts that may use plain `http://` as localhost may, so an app on a
   * physical device can reach a local Basecamp over a LAN name (for example
   * `["3.basecamp.10.0.1.1.nip.io"]` for a `baseUrl` of
   * `http://3.basecamp.10.0.1.1.nip.io:3001/12345`). Set it only in debug
   * builds; it is read from code alone, never from the environment.
   *
   * Each entry is a bare host, matched exactly and case-insensitively, on any
   * port: no scheme, port, path or wildcard, and a listed host does not admit
   * its subdomains. A malformed entry is refused with `usage` at construction.
   * It exempts these hosts from HTTPS only, never from the same-origin rule:
   * a pagination Link, absolute URL or redirect to another host, listed or
   * not, is refused as before, and an https base still never follows a
   * redirect down to http. Like Apple's ATS `NSExceptionDomains` or Android's
   * `network_security_config` `cleartextTrafficPermitted`. Defaults to none.
   */
  developmentHttpHosts?: readonly string[];
  /**
   * Web origins that are this client's Basecamp beyond the ones its base URL
   * already implies: a staging, beta or local Basecamp's web app, e.g.
   * `["https://app.staging.example.com"]`. Production needs none.
   *
   * Basecamp writes some links (a message's `bookmark_url`) on its web origin,
   * so the `...ByLink` methods refuse such a link until its origin is listed,
   * and `resolveUrl` reports it foreign. Listing an origin never sends it
   * anything: a link's path goes to the base URL's origin, credential and all,
   * whatever origin it came on. The list is there to catch a mistake, a link
   * from another environment or another site, which would otherwise act on
   * whatever has the same path here.
   *
   * Each entry is a scheme and an authority with no path, matched exactly,
   * port included: no wildcard, and no subdomain of a listed host. It is
   * https, unless its host is localhost or in `developmentHttpHosts`. Any
   * other is refused with `usage` at construction. Read from code alone,
   * never from the environment. Defaults to none.
   */
  webOrigins?: readonly string[];
  /**
   * The transport every service-method request to the API origin is handed
   * to: each attempt of each call, each page a walk follows, and multipart
   * uploads. Receives a fully built `Request` (auth, User-Agent, caller
   * headers and `configure` already applied); read the call's per-call
   * options with `requestOptionsFor(request)`. Defaults to
   * `globalThis.fetch`, resolved per request. `downloadURL` sends its first
   * hop (the authenticated API GET) through it too, with `redirect: "manual"`,
   * but never its second (the signed storage URL; see `signedDownloadFetch`).
   * Not used by the standalone `fetchAllPages`/`paginateAll` helpers, or
   * the Launchpad and OAuth calls, which go to other origins.
   */
  fetch?: (request: Request) => Promise<Response>;
  /**
   * The transport for a download's second hop: the GET of the signed storage
   * URL the API redirects to (SPEC §14 "Hop Transports"). It receives only
   * that bare request — no `Authorization`, none of the call's headers or
   * `configure`, `redirect: "manual"`, and a signal bounded by
   * `requestTimeoutMs` and the call's own `signal` — and never anything else.
   * The `fetch` option and an `executor` never see this hop, since either
   * may add a credential the storage host must not get. Use it to give hop 2
   * a proxy or an undici dispatcher. Applies with or without an executor.
   * Defaults to `globalThis.fetch`, resolved per request.
   */
  signedDownloadFetch?: (request: Request) => Promise<Response>;
  /**
   * An app executor (SPEC §13 "Request Executor"): every API request — each
   * call, each page a walk follows, each multipart upload, a download's first
   * hop — is handed to it as an {@link ExecutorRequest}, exactly once, and the
   * SDK's own policy steps aside: no auth (no token is needed), no retry, no
   * ETag cache, no redirect policy, no `requestTimeoutMs` (the executor owns
   * timeouts; a download's second hop, which never goes through it, is still
   * bounded by `requestTimeoutMs` — see `signedDownloadFetch`). Responses are still mapped, decoded and paginated as always,
   * and request hooks fire once per execute with attempt 1.
   *
   * A call whose options set `configure` is refused with `usage` before
   * execute. Refused with `usage` at construction together with `fetch` or
   * `enableCache`. `accessToken`/`auth`, when given, are used only by the
   * `authorization` service, which calls Launchpad rather than the API.
   */
  executor?: RequestExecutor;
}

export const VERSION = "0.61.0";
export const API_VERSION = "2026-11-29";
const DEFAULT_USER_AGENT = `basecamp-sdk-ts/${VERSION} (api:${API_VERSION})`;

/**
 * Creates a type-safe Basecamp API client with built-in middleware for:
 * - Authentication (Bearer token)
 * - Retry with exponential backoff (respects Retry-After header)
 * - ETag-based HTTP caching, opt-in via `enableCache` (defaults to false)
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
 * const { data, error } = await client.GET("/projects.json");
 * ```
 */
export function createBasecampClient(options: BasecampClientOptions): BasecampClient {
  const {
    accountId,
    accessToken,
    auth,
    baseUrl = `https://3.basecampapi.com/${accountId}`,
    userAgent = DEFAULT_USER_AGENT,
    enableCache = false,
    enableRetry = true,
    requestTimeoutMs = 30000,
    hooks,
    maxPages,
    fetch: customFetch,
    signedDownloadFetch,
    executor,
    developmentHttpHosts,
    webOrigins: webOriginsOption,
  } = options;

  if (signedDownloadFetch !== undefined && typeof signedDownloadFetch !== "function") {
    throw new BasecampError("usage", "'signedDownloadFetch' must be a function taking a Request");
  }

  // An app executor replaces the SDK's own stack, so the options that belong
  // to that stack are refused rather than silently ignored.
  if (executor !== undefined) {
    if (typeof executor !== "function") {
      throw new BasecampError("usage", "'executor' must be a function taking an ExecutorRequest");
    }
    if (customFetch !== undefined) {
      throw new BasecampError("usage", "Provide either 'executor' or 'fetch', not both", {
        hint: "The transport belongs to the default executor; wrap defaultExecutor({ fetch }) instead.",
      });
    }
    if (enableCache) {
      throw new BasecampError("usage", "'enableCache' cannot be combined with 'executor'", {
        hint: "An app executor owns caching.",
      });
    }
  }

  // Validate auth options: exactly one of auth or accessToken must be provided
  // (an app executor authenticates, so it needs neither)
  if (auth && accessToken) {
    throw new BasecampError("usage", "Provide either 'auth' or 'accessToken', not both");
  }
  if (!auth && !accessToken && executor === undefined) {
    throw new BasecampError("usage", "Either 'auth' or 'accessToken' is required");
  }

  // A timeout AbortSignal.timeout cannot carry fails here, not per request.
  assertRequestTimeoutMs(requestTimeoutMs);

  // The cap the standalone helpers validate is the same cap the config carries,
  // and this is the wider door: `maxPages` here is handed to every service and
  // reached only later, inside `BaseService`'s `page < this.maxPages` loops, far
  // from the call that misconfigured it. Same predicate, same error, checked
  // once at construction — see assertValidMaxPages for what each rejected value
  // does to the bound. Only when the caller supplied one: an absent cap must
  // keep falling through to DEFAULT_MAX_PAGES.
  //
  // `!= null`, matching BaseService's guard exactly. This value is not consumed
  // here — it is handed straight to every service below, where `maxPages ??
  // DEFAULT_MAX_PAGES` treats an explicit `null` as absent. A `!== undefined`
  // test here made the two doors disagree on that single value: the factory
  // threw where the equivalent direct service construction defaulted. Whichever
  // way "not supplied" is defined, both guards have to define it the same way,
  // because the same `??` is downstream of both.
  if (maxPages != null) {
    assertValidMaxPages(maxPages);
  }

  // Every header the strategy sets is recorded, so the default transport can
  // strip each one from a redirect that leaves the API origin (SPEC §13).
  const credentialHeaders = new Set<string>();
  // A header value the strategy sets that the transport cannot send is
  // refused without the value, on every path that authenticates.
  const authStrategy: AuthStrategy = recordCredentialHeaders(
    refuseUnsendableCredentials(auth ?? (accessToken ? bearerAuth(accessToken) : missingAuth)),
    credentialHeaders,
  );

  // The transport. globalThis.fetch is resolved per request rather than
  // captured here, so test interceptors that patch it (MSW) are honored.
  // The default transport follows redirects itself, under the SDK's origin
  // policy (SPEC §13 "Never across an origin"); an injected one keeps its own.
  const transport: (request: Request) => Promise<Response> =
    customFetch ?? createDefaultTransport(undefined, undefined, credentialHeaders);

  // Validate configuration (skip HTTPS check for localhost and listed
  // development hosts in dev/test)
  // A malformed development host is refused here, never ignored.
  const developmentHosts = normalizeDevelopmentHttpHosts(developmentHttpHosts);
  const webOrigins = normalizeWebOrigins(webOriginsOption, developmentHosts);
  if (baseUrl) assertCredentialBaseUrl(baseUrl, developmentHosts);

  // One lifecycle, shared between the retrying fetch and the lifecycle
  // middleware: the fetch owns every attempt's start and each abandoned
  // attempt's end; the middleware finalizes the terminal outcome.
  const lifecycle = new RequestLifecycle(hooks);
  const etagStore = enableCache ? createETagStore(credentialHeaders) : undefined;
  // The client's read-your-writes tokens and its API origin's key support
  // (SPEC §13), shared by every send path.
  const consistency = new Consistency(baseUrl);
  // The probe a keyed create sends after an ambiguous failure, installed
  // below once the services it calls exist.
  const prober: Prober = {};

  // The retry loop lives BENEATH the middleware chain, as the client's custom
  // fetch: openapi-fetch calls it exactly once per logical request, after every
  // onRequest middleware and before every onError/onResponse. Installed
  // unconditionally — with retry disabled it degenerates to a single attempt —
  // so hook emission is single-sourced regardless of config.
  const client = createClient<WirePaths>({
    baseUrl,
    fetch: executor
      ? (request: Request) => executeOnce(executor, request, lifecycle, "begin", enableRetry, consistency)
      : createRetryingFetch(lifecycle, authStrategy, enableRetry, transport, consistency, prober, etagStore),
  });
  if (executor) markExecutorClient(client);
  markClientBase(client, baseUrl);
  // Page walks (SPEC §13 "Page walks"): a client with a store or an app
  // executor walks; the SDK store stages, and an executor that implements
  // both staging calls does.
  const walkStaging = executor ? stagingOf(executor) : etagStore?.staging;
  if (executor || etagStore) registerPageWalks(client, walkStaging ? { staging: walkStaging } : {});

  // Apply middleware in order: auth, lifecycle, cache.
  // onRequest runs in this order; onResponse and onError run in reverse, so the
  // lifecycle middleware finalizes the terminal attempt only after the cache
  // middleware has had its chance to transform the response.
  // Under an app executor the first is the descriptive half alone: no
  // Authorization, no timeout.
  // Ahead of them all, one query: a path key that carries a literal query
  // (UngroupTodolistGroup's `?ungroup=true`) gets openapi-fetch's serialized
  // parameters after a second `?`, which would fold them into the literal's
  // value. Registered first, so every later middleware, hook and the wire see
  // the joined URL, for the services and the raw client alike.
  // The require freshness mode (SPEC §13 "Freshness mode") judges the answer
  // the caller gets. Registered first, so its onResponse runs last: after the
  // store resolved a 304 into the stored 200, and after the lifecycle
  // finalized the attempt, which a throw here would otherwise skip.
  client.use(createFreshnessMiddleware(baseUrl));
  client.use(literalQueryMiddleware);
  client.use(executor
    ? createDescribeMiddleware(userAgent, baseUrl)
    : createAuthMiddleware(authStrategy, userAgent, requestTimeoutMs, baseUrl));

  // Registered even when no hooks are configured. It emits nothing in that case
  // (every call is optional-chained), but registering it unconditionally keeps
  // the finalize path identical whether or not anyone is listening.
  client.use(createLifecycleMiddleware(lifecycle));

  if (etagStore) {
    client.use(etagStore.middleware);
  }

  // Link siblings (SPEC section 24) validate a link against this origin and
  // account before sending it; every service shares this raw client.
  if (baseUrl) {
    registerLinkContext(client, { baseUrl, accountId: String(accountId), webOrigins });
  }

  // Create enhanced client with additional properties
  const enhancedClient = client as BasecampClient;
  Object.defineProperty(enhancedClient, "raw", {
    value: client,
    writable: false,
    enumerable: false,
  });
  Object.defineProperty(enhancedClient, "hooks", {
    value: hooks,
    writable: false,
    enumerable: false,
  });
  // URL resolution (SPEC section 25) reads the same configuration the link
  // context does: baseUrl as given or defaulted (its origin alone) and the
  // accountId option, plus the development hosts its `origins` may use.
  const resolverContext = Object.freeze({
    baseUrl,
    accountId: String(accountId),
    developmentHosts,
    webOrigins,
  });
  Object.defineProperty(enhancedClient, "resolveUrl", {
    value: (url: string, resolveOptions?: ResolveUrlOptions) => resolveUrl(resolverContext, url, resolveOptions),
    writable: false,
    enumerable: false,
  });

  // Create fetchPage closure for pagination — uses same auth & User-Agent as main client
  const fetchPage = async (url: string, requestOptions?: RequestOptions, operation?: OperationInfo): Promise<Response> => {
    requireSameOrigin(url, baseUrl);
    const headers = new Headers({
      "User-Agent": userAgent,
      Accept: "application/json",
    });
    if (executor) {
      // One execute per page, with its own request hooks (attempt 1): the
      // default stack's follow-up pages fire none, but SPEC §13 has every
      // execute observed.
      const request = new Request(url, { headers, signal: requestOptions?.signal });
      if (requestOptions) bindRequestOptions(request, requestOptions);
      if (operation) bindOperation(request, operation);
      const response = await executeOnce(executor, request, lifecycle, "both", enableRetry, consistency);
      // Every page of a walk under require must be fresh: the first that is
      // not ends it (SPEC §13 "Freshness mode").
      requireFresh("GET", requestOptions, response, baseUrl);
      return response;
    }
    await authStrategy.authenticate(headers);
    const send = async (built: Request) => {
      // Tokens go on before the caller's headers, and the answer is read
      // here, beneath the store, once per send.
      const ticket = consistency.begin(built.headers, "GET", requestOptions, built.url);
      const request = applyRequestOptions(built, requestOptions);
      const response = noteCacheDirective(request.headers, await transport(request));
      consistency.end(ticket, response, request.url);
      return response;
    };
    const request = new Request(url, { headers, signal: requestOptions?.signal });
    // With the ETag store on, a walk's follow-up pages go through it too.
    const response = etagStore ? await etagStore.page(request, requestOptions, send) : await send(request);
    requireFresh("GET", requestOptions, response, baseUrl);
    return response;
  };

  // Authenticated fetch for multipart uploads — adds auth + User-Agent, caller controls body/method
  const authenticatedFetch = async (
    url: string,
    init: RequestInit,
    requestOptions?: RequestOptions,
    operation?: OperationInfo,
  ): Promise<Response> => {
    requireSameOrigin(url, baseUrl);
    const headers = new Headers(init.headers);
    headers.set("User-Agent", userAgent);
    if (executor) {
      // The multipart loop fires this upload's request hooks itself, and runs
      // a single attempt under an executor.
      const request = new Request(url, { ...init, headers, signal: requestOptions?.signal });
      if (requestOptions) bindRequestOptions(request, requestOptions);
      if (operation) bindOperation(request, operation);
      return executeOnce(executor, request, lifecycle, "none", enableRetry, consistency);
    }
    await authStrategy.authenticate(headers);
    const controller = new AbortController();
    const timeoutId = setTimeout(() => controller.abort(), requestTimeoutMs);
    const signal = requestOptions?.signal
      ? AbortSignal.any([requestOptions.signal, controller.signal])
      : controller.signal;
    try {
      // The multipart uploads are PUTs: no token goes out, and the answer's
      // token is captured.
      const ticket = consistency.begin(headers, init.method ?? "GET", requestOptions, url);
      const request = applyRequestOptions(new Request(url, { ...init, headers, signal }), requestOptions);
      const response = noteCacheDirective(request.headers, await transport(request));
      consistency.end(ticket, response, request.url);
      return response;
    } finally {
      clearTimeout(timeoutId);
    }
  };

  // Add lazy-initialized service accessors
  // Services are created on first access and cached
  // Uses nullish coalescing assignment for atomic check-and-set in single-threaded JS
  const serviceCache: Record<string, unknown> = {};

  const defineService = <T>(name: string, factory: () => T) => {
    Object.defineProperty(enhancedClient, name, {
      get() {
        // Nullish coalescing assignment is atomic in single-threaded JS.
        // This prevents duplicate service creation during async interleaving.
        return (serviceCache[name] ??= factory()) as T;
      },
      enumerable: true,
      configurable: false,
    });
  };

  // Wire downloadURL — raw fetch, not openapi-fetch (like fetchPage).
  // Defined before service factories so UploadsService can inject it.
  const downloadURLFn = createDownloadURL({
    authStrategy, userAgent, baseUrl, hooks, requestTimeoutMs, enableRetry,
    ...(customFetch ? { fetch: customFetch } : {}),
    ...(signedDownloadFetch ? { signedDownloadFetch } : {}),
    ...(executor ? { execute: (request: Request) => executeOnce(executor, request, lifecycle, "none", enableRetry, consistency) } : {}),
    consistency,
  });
  Object.defineProperty(enhancedClient, "freshAfter", {
    value: Object.freeze({
      tokens: () => consistency.jar.tokens(),
      absorb: (token: string) => consistency.jar.absorb(token),
      clear: () => consistency.jar.clear(),
    }) satisfies FreshAfterJar,
    writable: false,
    enumerable: false,
  });
  Object.defineProperty(enhancedClient, "supportsUploadProgress", {
    value: executor ? executor.supportsUploadProgress === true : true,
    writable: false,
    enumerable: false,
  });
  Object.defineProperty(enhancedClient, "observe", {
    value: <T>(read: (options: RequestOptions) => Promise<T>, observeOptions?: RequestOptions) =>
      observe(read, observeOptions, executor !== undefined || enableCache),
    writable: false,
    enumerable: false,
  });
  Object.defineProperty(enhancedClient, "observePages", {
    value: <T>(
      readPage: (continuation: string | undefined, options: RequestOptions) => Promise<Page<T>>,
      observeOptions?: RequestOptions,
    ) => observePages(readPage, observeOptions, executor !== undefined || enableCache, maxPages ?? DEFAULT_MAX_PAGES, walkStaging),
    writable: false,
    enumerable: false,
  });
  Object.defineProperty(enhancedClient, "downloadURL", {
    value: downloadURLFn,
    writable: false,
    enumerable: false,
  });

  // Every service below except authorization (which has no page reads)
  // receives baseUrl: page reads (SPEC section 8) check a caller-held
  // continuation against the configured origin before sending it.
  defineService("projects", () => new ProjectsService(client, hooks, fetchPage, maxPages, authenticatedFetch, baseUrl, enableRetry));
  defineService("todos", () => new TodosService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("todolists", () => new TodolistsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("todosets", () => new TodosetsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("hillCharts", () => new HillChartsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("people", () => new PeopleService(client, hooks, fetchPage, maxPages, authenticatedFetch, baseUrl, enableRetry));
  defineService("authorization", () => new AuthorizationService(client, hooks, authStrategy, userAgent));
  defineService("messages", () => new MessagesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  // The mention composites resolve person ids through the client's own people
  // read; positional args mirror BaseService, with the source appended last.
  defineService("comments", () =>
    new CommentsService(client, hooks, fetchPage, maxPages, undefined, baseUrl, () => enhancedClient),
  );
  defineService("campfires", () => new CampfiresService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("cardTables", () => new CardTablesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("cards", () => new CardsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("cardColumns", () => new CardColumnsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("cardSteps", () => new CardStepsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("wormholes", () => new WormholesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("messageBoards", () => new MessageBoardsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("messageTypes", () => new MessageTypesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("forwards", () => new ForwardsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("checkins", () => new CheckinsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("clientApprovals", () => new ClientApprovalsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("clientCorrespondences", () => new ClientCorrespondencesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("clientReplies", () => new ClientRepliesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("webhooks", () => new WebhooksService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("bookmarks", () => new BookmarksService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("eventFeed", () => new EventFeedService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("bubbleUps", () => new BubbleUpsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("folders", () => new FoldersService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("drafts", () => new DraftsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("internal", () => new InternalService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("calendars", () => new CalendarsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("myNotes", () => new MyNotesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("subscriptions", () => new SubscriptionsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("attachments", () => new AttachmentsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("vaults", () => new VaultsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("documents", () => new DocumentsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("cloudFiles", () => new CloudFilesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService(
    "googleDocuments",
    () => new GoogleDocumentsService(client, hooks, fetchPage, maxPages, undefined, baseUrl),
  );
  defineService("uploads", () =>
    // Positional args mirror BaseService (the authenticatedFetch slot the factory
    // leaves unset, then baseUrl), with downloadURLFn appended at the end.
    new UploadsService(client, hooks, fetchPage, maxPages, undefined, baseUrl, downloadURLFn),
  );
  defineService("schedules", () => new SchedulesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("events", () => new EventsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  // summarize() composes the other services' generated reads; the thunk is lazy
  // so the accessors it reaches are the ones this client defines.
  defineService("recordings", () =>
    new RecordingsService(client, hooks, fetchPage, maxPages, undefined, baseUrl, () => enhancedClient),
  );
  defineService("search", () => new SearchService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("reports", () => new ReportsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("templates", () => new TemplatesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("lineup", () => new LineupService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("todolistGroups", () => new TodolistGroupsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("tools", () => new ToolsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("doors", () => new DoorsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("timesheets", () => new TimesheetsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("timeline", () => new TimelineService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("everything", () => new EverythingService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("clientVisibility", () => new ClientVisibilityService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("boosts", () => new BoostsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("subtasks", () => new SubtasksService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("pings", () => new PingsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("embeds", () => new EmbedsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("account", () => new AccountService(client, hooks, fetchPage, maxPages, authenticatedFetch, baseUrl, enableRetry));
  defineService("gauges", () => new GaugesService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("myAssignments", () => new MyAssignmentsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));
  defineService("myNotifications", () => new MyNotificationsService(client, hooks, fetchPage, maxPages, undefined, baseUrl));

  // The probe (SPEC §13 "Probe on ambiguity"): one GetMyProfile on this
  // client's account, through the generated method and the client's own
  // stack, with none of the create's headers or key and no Fresh-After, sent
  // once. Only what its answer says about key support counts, which the
  // stack reads beneath the store; its body, status and any failure are
  // discarded. Never under an app executor, whose retries are its own.
  if (!executor) {
    prober.send = async (signal) => {
      try {
        await enhancedClient.people.me({
          values: { [FRESHNESS_MODE]: "omit", [PROBE]: true },
          ...(signal ? { signal } : {}),
        });
      } catch {
        // Its failure is discarded: the create's own surfaces.
      }
    };
  }

  return enhancedClient;
}

// =============================================================================
// The app executor's send path
// =============================================================================

/** Stands in for an absent token on an executor client; only the Launchpad calls reach it. */
const missingAuth: AuthStrategy = {
  async authenticate(): Promise<void> {
    throw new BasecampError(
      "usage",
      "This call needs 'accessToken' or 'auth': the client's executor authenticates API requests only",
    );
  },
};

/** The descriptive half of the auth middleware, for an executor client. */
function createDescribeMiddleware(userAgent: string, baseUrl: string): Middleware {
  return {
    async onRequest({ request }) {
      requireSameOrigin(request.url, baseUrl);
      request.headers.set("User-Agent", userAgent);
      if (request.body !== null && !request.headers.has("Content-Type")) {
        request.headers.set("Content-Type", "application/json");
      }
      request.headers.set("Accept", "application/json");
      return undefined;
    },
  };
}

const NATURALLY_IDEMPOTENT = new Set(["GET", "HEAD", "OPTIONS", "PUT", "DELETE"]);

/**
 * SPEC §7 Gate 2: the method set, a POST the operation declares naturally
 * idempotent, or a keyed create while the client's API origin honours keys,
 * read when the request is built.
 */
function isIdempotent(method: string, operation: string, consistency: Consistency): boolean {
  if (NATURALLY_IDEMPOTENT.has(method)) return true;
  if (method !== "POST") return false;
  return isNaturallyIdempotentPost(operation) || (needsIdempotencyKey(method, operation) && consistency.honoured);
}

/**
 * Mints an Idempotency-Key onto a POST of a generated operation that is not
 * idempotent, once per call and outside any retry loop, unless the caller set
 * its own (sent as given). Before the caller's headers, which may carry it.
 * Returns the key it minted, if it minted one.
 */
function mintKeyFor(headers: Headers, method: string, operation: string | undefined, options: RequestOptions | undefined): string | undefined {
  if (!needsIdempotencyKey(method, operation)) return undefined;
  if (callerSetsHeader(options, "Idempotency-Key") || headers.has("Idempotency-Key")) return undefined;
  const key = mintIdempotencyKey();
  headers.set("Idempotency-Key", key);
  return key;
}

/**
 * The require freshness mode, judged on the answer the caller gets (after the
 * store resolved a 304). A store's own cache-only answer skips every
 * onResponse; the per-call binder judges that one.
 */
function createFreshnessMiddleware(baseUrl: string): Middleware {
  return {
    onResponse({ request, response }) {
      requireFresh(request.method, requestOptionsFor(request), response, baseUrl);
      return response;
    },
  };
}

/**
 * The operationId a URL's method and path name. An operation told from another
 * on its path only by the query its URI fixes (`completed.json?page=1`) is
 * keyed with that query, so the whole query is tried first.
 */
function operationIdFor(method: string, url: string): string | undefined {
  const key = `${method}:${normalizeUrlPath(url)}`;
  return PATH_TO_OPERATION[key + new URL(url).search] ?? PATH_TO_OPERATION[key];
}

/** The operation a request no service bound (a raw `client.GET`), from its path. */
function operationFromUrl(method: string, url: string): OperationInfo {
  const name = operationIdFor(method, url) ?? "";
  return { service: "", operation: name, resourceType: "", isMutation: !(method === "GET" || method === "HEAD") };
}

/** The body as an executor receives it: a caller's RequestBody as given, else bytes. */
async function executorBody(request: Request, headers: Headers): Promise<ExecutorRequestBody | null> {
  const contentType = headers.get("Content-Type") ?? "application/octet-stream";
  const given = requestBodyFor(request);
  if (given) {
    const length = bodyLength(given);
    return { ...given, contentType, ...(length !== undefined ? { length } : {}) };
  }
  if (request.body === null) return null;
  const bytes = new Uint8Array(await request.arrayBuffer());
  return { source: bytes, length: bytes.byteLength, contentType };
}

/**
 * Hands one SDK-built request to the app executor, exactly once (SPEC §13):
 * refuses `configure` as usage before execute, applies the caller's headers
 * (and the cache policy's Cache-Control), fires the request hooks with attempt
 * 1, maps a throw (SPEC §13 table), and marks an only-if-cached 504.
 *
 * `hooks`: "begin" when the lifecycle middleware finalizes (generated
 * calls), "both" for a walk's follow-up page, "none" where the caller fires
 * its own (multipart uploads, a download's hop 1).
 */
async function executeOnce(
  executor: RequestExecutor,
  request: Request,
  lifecycle: RequestLifecycle,
  hooks: "begin" | "both" | "none",
  enableRetry: boolean,
  consistency: Consistency,
): Promise<Response> {
  const options = requestOptionsFor(request);
  refuseConfigureUnderExecutor(options);
  const bound = operationFor(request) ?? operationFromUrl(request.method.toUpperCase(), request.url);
  // Read-your-writes tokens and a minted Idempotency-Key go on before the
  // caller's headers, so a caller's own wins (SPEC §13).
  const ticket = consistency.begin(request.headers, request.method, options, request.url);
  const keyed = needsIdempotencyKey(request.method, bound.operation);
  const mintedKey = keyed ? mintKeyFor(request.headers, request.method, bound.operation, options) : undefined;
  const prepared = applyRequestOptions(request, options);
  const method = prepared.method.toUpperCase();
  const url = prepared.url;
  const headers = new Headers(prepared.headers);
  headers.delete("Authorization");
  const operation = bound;
  // The key the request sends as a keyed create: the caller's or the minted one.
  const sentKey = keyed ? headers.get("Idempotency-Key") : null;
  // Gate 2 as the request is built: a keyed create is idempotent while the
  // origin honours keys (SPEC §13 "Retry"); an executor that resends it
  // resends this key.
  const idempotent = isIdempotent(method, operation.operation, consistency);
  const policy = retryPolicyFor(operation.operation, idempotent);
  // Inside an observe network pass the executor gets a signal of its own, so
  // a client it calls with these options is not counted toward the pass.
  const signal = untalliedSignal(options?.signal);
  const policied = method !== "GET" && options?.values !== undefined && CACHE_POLICY in options.values
    && options.values[CACHE_POLICY] !== "default"
    ? withCachePolicyValue(options, CACHE_POLICY, "default")
    : options ?? EMPTY_OPTIONS;
  // A page walk rides a walk's networked GETs alone (SPEC §13 "Page walks").
  const callOptions = method !== "GET" || policyOf(options) === "cache-only" ? withoutPageWalk(policied)! : policied;
  const body = await executorBody(prepared, headers);
  const executorRequest: ExecutorRequest = {
    operation,
    method,
    url,
    headers,
    body,
    idempotent,
    // The policy the default stack would run under this client's settings:
    // with retry disabled, a single attempt, as for a body whose stream opens
    // once (SPEC §18).
    retryPolicy: enableRetry && !sendsOnce(body) ? policy : { ...policy, maxAttempts: 1 },
    // The cache policy applies to GETs only: a mutation is always sent.
    // An unrecognised value under the key is normalized too.
    // The call's frozen snapshot, never the caller's object (SPEC §13).
    requestOptions: signal && signal !== options?.signal ? withSignal(callOptions, signal) : callOptions,
    signal,
  };

  if (hooks !== "none") lifecycle.begin(request, method, url, 1);
  let response = await sendToExecutor(executor, executorRequest, request, lifecycle, hooks, options, consistency, ticket, sentKey);
  if (mintedKey !== undefined && sentKey === mintedKey && !sendsOnce(body) && (await isUnsupportedRefusal(response))) {
    // The operation takes no key, and the server ran nothing: the executor
    // gets the same request once more without it (SPEC §13 "Refusals"). A
    // new request, not idempotent and not to be retried.
    void response.body?.cancel().catch(() => {});
    if (hooks !== "none") lifecycle.finalize(request, method, url, { statusCode: response.status });
    const keylessHeaders = new Headers(headers);
    keylessHeaders.delete("Idempotency-Key");
    const keyless: ExecutorRequest = {
      ...executorRequest,
      headers: keylessHeaders,
      idempotent: false,
      retryPolicy: { ...retryPolicyFor(operation.operation, false), maxAttempts: 1 },
    };
    if (hooks !== "none") lifecycle.begin(request, method, url, 2);
    response = await sendToExecutor(executor, keyless, request, lifecycle, hooks, options, consistency, ticket, null);
  }
  // The executor's notModified (SPEC §13 "Revalidated responses"), read on a
  // GET answered 2xx only: observe's tally counts every GET execute, and the
  // hooks report a revalidation as fromCache.
  const revalidated = method === "GET" && response.ok && isNotModified(response);
  // And a cache-only answer's walk tag, read on a GET answered 2xx only.
  if (method === "GET") noteRevalidation(options, revalidated, response.ok ? walkTagOf(response) : undefined);
  if (revalidated && hooks === "begin") lifecycle.noteFromCache(request);
  if (hooks === "both") lifecycle.finalize(request, method, url, { statusCode: response.status, fromCache: revalidated });
  return response;
}

/**
 * One execute of `executorRequest`: checks what the executor resolved to,
 * maps a throw (SPEC §13 table), gives a hand-built Response its URL, marks
 * an only-if-cached 504, reads the answer before anything decodes it (its
 * token and key support, against `ticket`), and records the key a keyed
 * create sent, which its error then carries.
 */
async function sendToExecutor(
  executor: RequestExecutor,
  executorRequest: ExecutorRequest,
  request: Request,
  lifecycle: RequestLifecycle,
  hooks: "begin" | "both" | "none",
  options: RequestOptions | undefined,
  consistency: Consistency,
  ticket: FreshTicket | undefined,
  sentKey: string | null,
): Promise<Response> {
  const { method, url, headers } = executorRequest;
  let response: unknown;
  // The SDK's own refusal of what the executor resolved to, told apart from
  // the app's own errors below.
  let refusal: BasecampError | undefined;
  try {
    response = await executor(executorRequest);
    if (!(response instanceof Response)) {
      // The SDK's own refusal, not the executor's throw: the network error it
      // always was, so it is not passed through as the app's error below.
      const defect = new TypeError("the request executor resolved to something other than a Response");
      throw (refusal = Errors.network(`The request executor failed to send the request: ${defect.message}`, defect));
    }
    // A final status only (SPEC §13): a 1xx is an interim response the
    // executor's HTTP stack should have consumed, and anything outside 100 to
    // 599 is no HTTP status. Either is a defect in the executor, refused
    // before §6 maps anything.
    const status = response.status;
    if (!Number.isInteger(status) || status < 200 || status > 599) {
      throw new BasecampError(
        "usage",
        `The request executor returned status ${status}; an executor returns a final status, an integer from 200 to 599`,
        { hint: "Return the final response: a 1xx is interim, and a number outside 100 to 599 is no HTTP status." },
      );
    }
  } catch (error) {
    // SPEC §13: the defined outcomes are translated; any other error the
    // executor threw reaches the caller, and onRequestEnd, as the same
    // instance. A thrown non-Error value reaches the caller as it is; the
    // hook's `error` is an Error, so it gets one carrying the value as cause.
    // A keyed create's error, when it is the SDK's, carries the key it sent.
    // The SDK's own network error on one (a timeout it mapped, its refusal of
    // a non-Response) is its lost response: not retryable, as on the default
    // stack, since a blind resend duplicates on an origin that does not
    // honour keys. The app's own errors pass as they are.
    const translated = mapExecutorError(error, options?.signal);
    const mapped = sentKey && (translated !== error || translated === refusal)
      && translated instanceof BasecampError && translated.code === "network"
      ? lostCreate(translated, sentKey)
      : withIdempotencyKey(translated, sentKey);
    if (method === "GET") noteRevalidation(options, false);
    if (hooks === "both") {
      lifecycle.finalize(request, method, url, { statusCode: 0, error: hookError(mapped) });
    }
    throw mapped;
  }
  // A Response built by hand has no url; it came from where it was sent.
  if (!response.url) Object.defineProperty(response, "url", { value: url });
  noteCacheDirective(headers, response);
  // Every execute's answer, the refused key's 400 too (SPEC §13 "Capture").
  // A GET's 2xx the executor marked revalidated replays a stored response's
  // headers: it withdraws no key support.
  consistency.end(ticket, response, url, method === "GET" && response.ok && isNotModified(response));
  return noteIdempotencyKey(response, sentKey);
}

/**
 * A keyed create's network error from the SDK itself, as its lost response:
 * not retryable, carrying the key it sent (SPEC §13 "The key on an ambiguous
 * failure"), its message and cause kept.
 */
function lostCreate(error: BasecampError, key: string): BasecampError {
  return new BasecampError("network", error.message, {
    retryable: false,
    hint: "The create may or may not have happened: check, or resend it under the same Idempotency-Key",
    ...(error.cause instanceof Error ? { cause: error.cause } : {}),
    idempotencyKey: key,
  });
}

// =============================================================================
// Auth Middleware
// =============================================================================

function createAuthMiddleware(authStrategy: AuthStrategy, userAgent: string, requestTimeoutMs: number, baseUrl: string): Middleware {
  return {
    async onRequest({ request }) {
      // Backstop: never attach credentials to a foreign origin.
      requireSameOrigin(request.url, baseUrl);
      await authStrategy.authenticate(request.headers);
      request.headers.set("User-Agent", userAgent);
      // Content-Type describes a request body, so set the JSON default only when a
      // body is present and not already typed (preserves binary uploads, etc.).
      // bc3 silently discards query params on GET requests that carry a Content-Type.
      if (request.body !== null && !request.headers.has("Content-Type")) {
        request.headers.set("Content-Type", "application/json");
      }
      request.headers.set("Accept", "application/json");

      // Apply request timeout, preserving any caller-supplied signal.
      // AbortSignal.timeout's timer is unref'd, so unlike a bare setTimeout it
      // never holds the event loop open after the request settles.
      const timeoutSignal = AbortSignal.timeout(requestTimeoutMs);
      const signal = request.signal
        ? AbortSignal.any([request.signal, timeoutSignal])
        : timeoutSignal;

      // Built from the request itself, not around its body's stream: a body
      // whose length the platform knows (bytes, a Blob) keeps it, so Node
      // frames an upload with its Content-Length, which bc3's docs require.
      // A non-empty init resets the referrer and its policy (Fetch), so they
      // are carried over.
      return new Request(request, { signal, referrer: request.referrer, referrerPolicy: request.referrerPolicy });
    },
  };
}

// =============================================================================
// Request Lifecycle
// =============================================================================

/**
 * Per-attempt observability state for one logical request.
 *
 * `attempt` is the 1-based attempt currently in flight. `finalized` makes
 * onRequestEnd idempotent per attempt: two terminal paths can reach the same
 * attempt, and only the first may emit an end.
 *
 * Each attempt gets fresh state — begin() replaces this record — so the flag
 * guards one attempt against a double end, not the request. The retrying fetch
 * ends every attempt it abandons before it backs off; the lifecycle middleware
 * ends the terminal attempt. The fetch deliberately does not finalize the
 * response it returns, so that onResponse is free to record the outcome the
 * cache middleware has since transformed.
 */
interface AttemptState {
  startTime: number;
  attempt: number;
  finalized: boolean;
  /** An app executor said this attempt's response was revalidated (SPEC §13). */
  fromCache?: boolean;
}

/**
 * Owns the onRequestStart / onRequestEnd / onRetry lifecycle for every attempt
 * of every in-flight request, keyed by the final Request object openapi-fetch
 * hands to its custom fetch.
 *
 * openapi-fetch passes that same object to onResponse and onError, so identity
 * holds from the retrying fetch (which begins every attempt) through to the
 * lifecycle middleware (which finalizes the terminal one). Nothing ever goes on
 * the wire — this keying replaced the old `X-SDK-Request-Id` and `X-Request-Id`
 * correlation headers. (`X-Request-Id` in particular is a spec-reserved BC3
 * *response* header; sending an SDK-internal value under that name was a
 * collision.)
 *
 * A WeakMap makes the release bookkeeping structural: once a request settles
 * and its Request is unreachable, the state is collectable — there is no
 * release() to forget.
 */
class RequestLifecycle {
  private readonly states = new WeakMap<Request, AttemptState>();

  constructor(private readonly hooks: BasecampHooks | undefined) {}

  /** Begin an attempt and fire onRequestStart for it. */
  begin(request: Request, method: string, url: string, attempt: number): void {
    this.states.set(request, { startTime: performance.now(), attempt, finalized: false });
    this.emit(() => this.hooks?.onRequestStart?.({ method, url, attempt }));
  }

  /**
   * Records that an app executor marked the in-flight attempt's response as
   * revalidated, for the lifecycle middleware's finalize to report as fromCache.
   */
  noteFromCache(request: Request): void {
    const state = this.states.get(request);
    if (state) state.fromCache = true;
  }

  /**
   * Fire onRequestEnd for the in-flight attempt, exactly once.
   *
   * A network failure or timeout carries statusCode 0 and the originating error,
   * matching the multipart transport in services/base.ts and SPEC section 7.
   */
  finalize(
    request: Request,
    method: string,
    url: string,
    outcome: { statusCode: number; fromCache?: boolean; error?: Error },
  ): void {
    const state = this.states.get(request);
    if (!state || state.finalized) return;
    state.finalized = true;

    const durationMs = Math.round(performance.now() - state.startTime);
    const result: RequestResult = {
      statusCode: outcome.statusCode,
      durationMs,
      fromCache: (outcome.fromCache ?? false) || state.fromCache === true,
      ...(outcome.error ? { error: outcome.error } : {}),
    };
    this.emit(() =>
      this.hooks?.onRequestEnd?.({ method, url, attempt: state.attempt }, result),
    );
  }

  /**
   * Fire onRetry between two attempts.
   *
   * SPEC section 7 splits the two numbers: RequestInfo.attempt is the attempt that
   * just FAILED, while the standalone argument is the UPCOMING attempt. Go,
   * Python, Ruby and Kotlin all pass (failed, failed + 1).
   */
  retrying(
    method: string,
    url: string,
    failedAttempt: number,
    error: Error,
    delayMs: number,
  ): void {
    this.emit(() =>
      this.hooks?.onRetry?.(
        { method, url, attempt: failedAttempt },
        failedAttempt + 1,
        error,
        delayMs,
      ),
    );
  }

  private emit(fn: () => void): void {
    try {
      fn();
    } catch {
      // Hooks must never interrupt the request.
    }
  }
}

function createLifecycleMiddleware(lifecycle: RequestLifecycle): Middleware {
  return {
    async onResponse({ request, response }) {
      // The authoritative end for the terminal attempt: the retrying fetch
      // begins every attempt but deliberately does not finalize the response it
      // returns, so that this pass can record the outcome the cache middleware
      // has since transformed (a 304 rewritten into a cached 200). finalize
      // stays idempotent as a backstop.
      //
      // fromCache means "served out of the ETag cache", and only the header the
      // cache middleware sets proves that. A bare 304 does NOT: it reaches here
      // when the cache is disabled, or is enabled but holds no entry for this key,
      // and in both cases the caller's own conditional request went to the server.
      const fromCache = response.headers.get("X-From-Cache") === "1";

      lifecycle.finalize(request, request.method, request.url, {
        statusCode: response.status,
        fromCache,
      });

      return response;
    },

    async onError({ request, error }) {
      // A terminal throw from the retrying fetch — a network error, a timeout,
      // or a retry's auth refresh — skips onResponse entirely, so this is the
      // only place it can be observed.
      lifecycle.finalize(request, request.method, request.url, { statusCode: 0, error: hookError(error) });

      // Returning nothing preserves the original error's identity and rethrows it.
      return undefined;
    },
  };
}

// =============================================================================
// Cache Middleware (ETag-based)
// =============================================================================

/**
 * One cached response: its ETag, its body, and the page headers a 304 need
 * not repeat (Link, X-Total-Count), stored and read as one value so a reader
 * never pairs one response's body with another's continuation.
 */
interface CacheEntry {
  etag: string;
  body: string;
  /** The page's Link and X-Total-Count, so a walk over stored pages still walks. */
  link: string | null;
  totalCount: string | null;
  /** The response's final URL, which a walk resolves the page's relative links against. */
  url: string;
  /**
   * The tag of the page walk whose request stored or last refreshed it (SPEC
   * §13 "Page walks"); undefined when that request carried none.
   */
  walkTag?: string;
  /** The begin-order stamp of the staged walk that wrote it, if one did. */
  walkStamp?: number;
}

/** How many walks the store holds at once; beginning one more forgets the oldest. */
const MAX_HELD_WALKS = 16;
/** How many finished or forgotten walk ids the store remembers, so a late answer under one is dropped. */
const MAX_CLOSED_WALKS = 256;

const MAX_CACHE_ENTRIES = 1000;

/** Statuses that say a stored entry is no longer the caller's to read (SPEC §13 "Stale on error"). */
const EVICTING_STATUSES = new Set([401, 403, 404, 410]);

/** The SDK's ETag store, shared by the cache middleware and a walk's follow-up pages. */
interface ETagStore {
  middleware: Middleware;
  /**
   * Sends one GET of a walk (a follow-up page) through the store: answers a
   * cache-only read from it (or as a miss), else revalidates and records.
   * `request` carries the SDK's headers, auth included; `send` applies the
   * call's options and sends it.
   */
  page(request: Request, options: RequestOptions | undefined, send: (request: Request) => Promise<Response>): Promise<Response>;
  /**
   * Re-keys a request after a retry re-authenticated it: recomputes the key
   * from `attempt`'s credentials and sets (or withdraws) its validator to
   * match. `original` is the Request the middleware saw.
   */
  rekey(original: Request, attempt: Request): Promise<void>;
  /** The store's page-walk staging (SPEC §13 "Page walks"): it always stages. */
  staging: PageWalkStaging;
}

/**
 * The ETag store. Entries are keyed by URL plus a hash of every credential
 * the auth strategy set on the request (`Authorization`, `Cookie`, and any
 * other header it was recorded setting), so two identities never read each
 * other's entries, whatever the strategy authenticates with.
 */
function createETagStore(credentialHeaders: ReadonlySet<string>): ETagStore {
  // Use Map for insertion-order iteration (approximates LRU)
  const cache = new Map<string, CacheEntry>();

  // Per request: its key and the entry it was revalidated against. Not on the wire.
  const pending = new WeakMap<Request, { key: string; entry: CacheEntry | undefined }>();

  // Requests the cache steps aside for: no lookup, no store (see onRequest).
  const aside = new WeakSet<Request>();

  // Responses the store itself gave to a cache-only read: not settled again.
  const answered = new WeakSet<Response>();

  // Page walks (SPEC §13 "Page walks"). Walks begun here and not yet
  // finished, in begin order, each holding the entries its requests stored,
  // unseen by any read until it commits.
  const held = new Map<string, { stamp: number; writes: Map<string, CacheEntry> }>();
  // Walk ids finished, abandoned or forgotten here: a write that lands under
  // one afterwards (an answer after return()) is dropped, never written through.
  const closed = new Set<string>();
  let stamps = 0;
  const close = (id: string): void => {
    held.delete(id);
    closed.add(id);
    if (closed.size > MAX_CLOSED_WALKS) closed.delete(closed.values().next().value!);
  };

  /** Stores `entry` live, as the newest, evicting the oldest when full. */
  const put = (key: string, entry: CacheEntry): void => {
    cache.delete(key);
    if (cache.size >= MAX_CACHE_ENTRIES) {
      const oldest = cache.keys().next().value;
      if (oldest !== undefined) cache.delete(oldest);
    }
    cache.set(key, entry);
  };

  /**
   * Stores what a request stored or refreshed: tagged with its walk, and held
   * when that walk was begun here; untagged when it carried none.
   */
  const write = (key: string, entry: CacheEntry, walk: PageWalk | undefined): void => {
    if (!walk) return put(key, { ...entry, walkTag: undefined, walkStamp: undefined });
    const holding = held.get(walk.id);
    if (holding) {
      holding.writes.set(key, { ...entry, walkTag: walk.tag, walkStamp: holding.stamp });
      // Bounded: a walk that outgrows the store is forgotten, and its commit writes nothing.
      if (holding.writes.size > MAX_CACHE_ENTRIES) close(walk.id);
      return;
    }
    if (closed.has(walk.id)) return;
    // A walk never begun here (an executor wrapped by one that does not
    // forward the calls): stored at once, tagged.
    put(key, { ...entry, walkTag: walk.tag, walkStamp: undefined });
  };

  /** A removal is never held: it applies now, and no held walk can bring the entry back. */
  const remove = (key: string): void => {
    cache.delete(key);
    for (const holding of held.values()) holding.writes.delete(key);
  };

  const staging: PageWalkStaging = {
    beginWalk(id) {
      if (held.has(id) || closed.has(id)) return;
      held.set(id, { stamp: ++stamps, writes: new Map() });
      if (held.size > MAX_HELD_WALKS) close(held.keys().next().value!);
    },
    finishWalk(id, commit) {
      const holding = held.get(id);
      close(id);
      if (!holding || !commit) return;
      for (const [key, entry] of holding.writes) {
        // Begin order, not finish order: an entry a later-begun walk wrote stands.
        const live = cache.get(key);
        if (live?.walkStamp !== undefined && live.walkStamp > holding.stamp) continue;
        put(key, entry);
      }
    },
  };

  // Identity hashes, bounded: LRU-like eviction removes the oldest when full.
  const MAX_IDENTITY_HASH_ENTRIES = 100;
  const identityHashes = new Map<string, string>();
  // Coalesces concurrent hashes of one identity.
  const pendingHashes = new Map<string, Promise<string>>();

  /** Every credential the request carries, name and value, in a fixed order. */
  const identityOf = (headers: Headers): string => {
    const names = new Set(["authorization", "cookie", ...credentialHeaders]);
    return [...names]
      .sort()
      .filter((name) => headers.has(name))
      .map((name) => `${name}:${headers.get(name)}`)
      .join("\n");
  };

  const hashOf = async (identity: string): Promise<string> => {
    if (!identity) return "";
    const known = identityHashes.get(identity);
    if (known) return known;
    const inFlight = pendingHashes.get(identity);
    if (inFlight) return inFlight;
    const promise = (async () => {
      const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(identity));
      const hash = Array.from(new Uint8Array(digest).slice(0, 8))
        .map((b) => b.toString(16).padStart(2, "0"))
        .join("");
      if (identityHashes.size >= MAX_IDENTITY_HASH_ENTRIES) {
        const oldest = identityHashes.keys().next().value;
        if (oldest !== undefined) identityHashes.delete(oldest);
      }
      identityHashes.set(identity, hash);
      return hash;
    })();
    pendingHashes.set(identity, promise);
    promise.finally(() => pendingHashes.delete(identity));
    return promise;
  };

  const keyFor = async (request: Request): Promise<string> =>
    getCacheKey(request.url, await hashOf(identityOf(request.headers)));

  /**
   * A stored page as a 200, with the headers a walk reads. `answered` is the
   * 304 it answers, if any: its own Link and X-Total-Count win over the stored
   * ones, and its URL (the one that answered) over the stored final URL.
   */
  const stored = (entry: CacheEntry, answered?: Response): Response => {
    const headers = new Headers(answered?.headers);
    headers.set("X-From-Cache", "1");
    // A 304's Content-Length (often 0) describes no body; openapi-fetch reads
    // a "0" as no data, which would turn the stored page empty.
    headers.delete("Content-Length");
    if (!headers.has("Content-Type")) headers.set("Content-Type", "application/json");
    if (entry.link !== null && !headers.has("Link")) headers.set("Link", entry.link);
    if (entry.totalCount !== null && !headers.has("X-Total-Count")) headers.set("X-Total-Count", entry.totalCount);
    const response = new Response(entry.body, { status: 200, headers });
    Object.defineProperty(response, "url", { value: answered?.url || entry.url });
    return response;
  };

  /** A cache-only read the store cannot answer: a 504, as only-if-cached gets. */
  const miss = (): Response =>
    noteCacheDirective(new Headers({ "Cache-Control": "only-if-cached" }), new Response(null, { status: 504 }));

  /** Settles a revalidated GET's answer against the store. */
  // `entry` is the one whose validator the request carried, or undefined when
  // it carried none: a 304 to a request sent without the store's validator is
  // not the store's to answer, even if an entry was stored meanwhile.
  const settle = async (
    key: string,
    entry: CacheEntry | undefined,
    response: Response,
    url: string,
    options: RequestOptions | undefined,
  ): Promise<Response> => {
    const walk = walkIn(options?.values);
    // A server that says its answer predates a write this client made
    // (`Freshness: stale`, SPEC §13 "Read-Your-Writes Tokens") is never
    // stored: a stale 304 answers from the entry and writes nothing back, and
    // a stale 2xx stays out of the store.
    const stale = response.headers.get("Freshness") === "stale";
    if (response.status === 304 && entry) {
      if (stale) return stored(entry, response);
      // A 304 that changed the ETag, Link, X-Total-Count or final URL is stored back, so
      // a later 304 restores the latest continuation, not the first 200's;
      // only over the entry revalidated, by identity (every store is a new
      // object), so a 200 or 304 stored since keeps its place.
      const etag = response.headers.get("ETag") || entry.etag;
      const link = response.headers.get("Link") ?? entry.link;
      const totalCount = response.headers.get("X-Total-Count") ?? entry.totalCount;
      // Its final URL goes with its Link: a stored relative Link resolves
      // against the URL that answered with it.
      const finalUrl = response.url || entry.url;
      // A 304 under a walk retags the entry, even when nothing else changed;
      // one outside a walk that changed what the entry answers with stores it
      // back untagged (SPEC §13 "Page walks").
      const changed = etag !== entry.etag || link !== entry.link || totalCount !== entry.totalCount || finalUrl !== entry.url;
      // A 304 refreshes only the entry its request validated. A removal
      // since stands (that is what the server refused), and so does an entry
      // stored since under another ETag (a 200 newer than this 304's body),
      // even after a removal. Under the same ETag the body is the same, so a
      // held walk keeps its page (its commit settles which stands); any other
      // 304 is stored only over the very entry it revalidated.
      const live = cache.get(key);
      if (live?.etag === entry.etag && ((walk && held.has(walk.id)) || (live === entry && (changed || walk)))) {
        write(key, { ...entry, etag, link, totalCount, url: finalUrl }, walk);
      }
      return stored(entry, response);
    }
    if (EVICTING_STATUSES.has(response.status)) {
      remove(key);
      return response;
    }
    const etag = response.ok && !stale ? response.headers.get("ETag") : null;
    if (etag) {
      const body = await response.clone().text();
      write(key, {
        etag,
        body,
        link: response.headers.get("Link"),
        totalCount: response.headers.get("X-Total-Count"),
        url: response.url || url,
      }, walk);
    }
    return response;
  };

  /**
   * Whether the store steps aside for a call (no lookup, no validator, no
   * store): it set configure, which can rewrite what the key names, or any
   * caller header, which can change the answer (its own conditional GET
   * included). Nothing local answers such a call, so cache-only is a miss.
   */
  const stepsAside = (options: RequestOptions | undefined): boolean =>
    options?.configure !== undefined || ownCallerHeaderNames(options).length > 0;

  const middleware: Middleware = {
    async onRequest({ request }) {
      if (request.method !== "GET") return request;

      const key = await keyFor(request);
      const entry = cache.get(key);
      if (entry) request.headers.set("If-None-Match", entry.etag);
      pending.set(request, { key, entry });

      // The rest turns on the call's options, bound only after this middleware
      // runs; the per-call binder runs it then (SPEC §13).
      deferUntilOptions(request, (options) => {
        // The store steps aside: it adds no validator and stores nothing, and
        // a cache-only call is a miss, unsent.
        if (stepsAside(options)) {
          if (entry) request.headers.delete("If-None-Match");
          aside.add(request);
          pending.delete(request);
          if (policyOf(options) !== "cache-only") return undefined;
          options?.signal?.throwIfAborted();
          const response = miss();
          answered.add(response);
          noteRevalidation(options, false);
          return response;
        }
        // cache-only is answered from the store or is a miss, with no send.
        if (policyOf(options) === "cache-only") {
          // Answered locally, so nothing else notices a cancellation the caller already made.
          options?.signal?.throwIfAborted();
          const response = entry ? stored(entry) : miss();
          answered.add(response);
          // Its walk tag, for observePages' cache pass.
          noteRevalidation(options, false, entry?.walkTag);
          return response;
        }
        return undefined;
      });

      return request;
    },

    async onResponse({ request, response }) {
      if (request.method !== "GET") return response;
      // An answer the store itself gave (cache-only) is not settled again.
      if (answered.has(response)) return response;

      // A caller that sent its own If-None-Match or If-Modified-Since (SPEC
      // §13) is doing its own conditional GET, and a call that set configure
      // may have rewritten the URL the key names: the cache neither answers
      // the 304 from the store nor records the response (and onRequest's
      // deferred decision withdrew its own validator).
      const options = requestOptionsFor(request);
      if (aside.has(request) || stepsAside(options)) {
        noteRevalidation(options, false);
        return response;
      }

      // Prefer the key and entry chosen before the send (re-chosen by a retry
      // that re-authenticated). When a middleware cloned the Request and broke
      // WeakMap identity, recompute the key, and take the entry only if the
      // request carried its validator.
      let chosen = pending.get(request);
      if (!chosen) {
        const key = await keyFor(request);
        const candidate = cache.get(key);
        const sentValidator = request.headers.get("If-None-Match");
        chosen = { key, entry: candidate && sentValidator === candidate.etag ? candidate : undefined };
      }
      noteRevalidation(options, response.status === 304 && chosen.entry !== undefined);
      return settle(chosen.key, chosen.entry, response, request.url, options);
    },
  };

  return {
    middleware,
    async page(request, options, send) {
      if (request.method !== "GET") return send(request);
      if (stepsAside(options)) {
        if (policyOf(options) === "cache-only") {
          options?.signal?.throwIfAborted();
          noteRevalidation(options, false);
          return miss();
        }
        const response = await send(request);
        noteRevalidation(options, false);
        return response;
      }
      const key = await keyFor(request);
      const entry = cache.get(key);
      if (policyOf(options) === "cache-only") {
        options?.signal?.throwIfAborted();
        noteRevalidation(options, false, entry?.walkTag);
        return entry ? stored(entry) : miss();
      }
      if (entry) request.headers.set("If-None-Match", entry.etag);
      const response = await send(request);
      noteRevalidation(options, response.status === 304 && entry !== undefined);
      return settle(key, entry, response, request.url, options);
    },
    async rekey(original, attempt) {
      if (original.method !== "GET" || aside.has(original) || !pending.has(original)) return;
      const key = await keyFor(attempt);
      const entry = cache.get(key);
      if (entry) attempt.headers.set("If-None-Match", entry.etag);
      else attempt.headers.delete("If-None-Match");
      pending.set(original, { key, entry });
    },
    staging,
  };
}

function getCacheKey(url: string, tokenHash: string): string {
  return `${tokenHash}:${url}`;
}

// =============================================================================
// Retrying Fetch (the retry loop, beneath the middleware chain)
// =============================================================================

// The retry loop itself lives in retry.ts (executeWithRetry) so the raw-fetch
// download hop 1 shares it; this section owns what is client-specific — the
// operation-metadata config resolution and the openapi-fetch integration.

// PATH_TO_OPERATION is imported from generated/path-mapping.js

/**
 * Normalizes a URL path by replacing numeric IDs with placeholder tokens.
 * For example: /12345/todos/456 → /{accountId}/todos/{todoId}
 */
export function normalizeUrlPath(url: string): string {
  // Parse the URL and extract the pathname
  const urlObj = new URL(url);
  let path = urlObj.pathname;

  // Remove .json suffix if present (we'll add it back for matching)
  const hasJsonSuffix = path.endsWith(".json");
  if (hasJsonSuffix) {
    path = path.slice(0, -5);
  }

  // Split path into segments
  const segments = path.split("/").filter(Boolean);

  // Map of resource names to their ID placeholder tokens
  // Note: Some paths have context-dependent placeholders, but we use consistent
  // placeholders that match our PATH_TO_OPERATION entries
  const idMapping: Record<string, string> = {
    buckets: "{bucketId}",  // every bucket-scoped route but admissions (below) names it {bucketId}
    projects: "{projectId}",
    templates: "{templateId}",
    card_tables: "{cardTableId}",
    cards: "{cardId}",
    columns: "{columnId}",
    lists: "{columnId}",
    steps: "{stepId}",
    subtasks: "{subtaskId}",
    circles: "{pingId}",
    categories: "{typeId}",
    chats: "{campfireId}",
    integrations: "{chatbotId}",
    lines: "{lineId}",
    approvals: "{approvalId}",
    correspondences: "{correspondenceId}",
    replies: "{replyId}",
    recordings: "{recordingId}",
    comments: "{commentId}",
    tools: "{toolId}",  // dock/tools/{toolId}
    doors: "{doorId}",  // dock/doors/{doorId}
    devices: "{deviceId}",  // internal/devices/{deviceId}
    documents: "{documentId}",
    cloud_files: "{cloudFileId}",
    google_documents: "{googleDocumentId}",
    inbox_forwards: "{forwardId}",
    inboxes: "{inboxId}",
    message_boards: "{boardId}",
    messages: "{messageId}",
    question_answers: "{answerId}",
    questionnaires: "{questionnaireId}",
    questions: "{questionId}",
    by: "{personId}",  // questions/{questionId}/answers/by/{personId}
    schedule_entries: "{entryId}",
    occurrences: "{date}",  // schedule_entries/{entryId}/occurrences/{date}
    schedules: "{scheduleId}",
    todolists: "{todolistId}",  // Also handles {id} and {groupId} via context
    groups: "{groupId}",  // todolists/{todolistId}/groups
    todos: "{todoId}",
    todosets: "{todosetId}",
    uploads: "{uploadId}",
    vaults: "{vaultId}",
    webhooks: "{webhookId}",
    gauge_needles: "{needleId}",
    timesheet_entries: "{entryId}",
    people: "{personId}",
    markers: "{markerId}",  // lineup/markers/{markerId}
    project_constructions: "{constructionId}",
    assigned: "{personId}",  // reports/todos/assigned/{personId}
    progress: "{personId}",  // reports/users/progress/{personId}
    users: "{personId}",  // Alternative for users/progress
  };

  // Non-numeric ids: a signed global id (sgid) is an opaque string segment,
  // named by the segment before it. Only these collections take one.
  const sgidMapping: Record<string, string> = {
    bookmarks: "{readableSgid}",  // my/bookmarks/{readableSgid}
    unreads: "{readableSgid}",  // my/unreads/{readableSgid}
    embeds: "{sgid}",  // embeds/{sgid}
  };

  // Build normalized path by replacing IDs and dates based on context
  const normalized: string[] = [];
  let prevSegment: string | null = null;
  let isFirstSegment = true;

  // Pattern for ISO-8601 date (YYYY-MM-DD)
  const datePattern = /^\d{4}-\d{2}-\d{2}$/;

  for (let i = 0; i < segments.length; i++) {
    const segment = segments[i]!;
    // Check if this segment is a numeric ID
    if (prevSegment === "direct_uploads" && i === segments.length - 1) {
      // A direct upload is addressed by its sgid, which is not numeric.
      normalized.push("{attachableSgid}");
    } else if (/^\d+$/.test(segment)) {
      // First numeric segment is always the accountId
      if (isFirstSegment) {
        normalized.push("{accountId}");
      } else if (prevSegment === "buckets" && segments[i + 1] === "admissions") {
        // Only a project has admissions, so JoinProject names its bucket {projectId}.
        normalized.push("{projectId}");
      } else {
        const placeholder = prevSegment ? idMapping[prevSegment] : undefined;
        normalized.push(placeholder ?? "{id}");
      }
    } else if (datePattern.test(segment)) {
      // ISO-8601 date - map based on preceding segment (e.g., occurrences → {date})
      const placeholder = prevSegment ? idMapping[prevSegment] : undefined;
      normalized.push(placeholder ?? "{date}");
    } else if (prevSegment && sgidMapping[prevSegment]) {
      normalized.push(sgidMapping[prevSegment]!);
    } else {
      normalized.push(segment);
    }
    prevSegment = segment;
    isFirstSegment = false;
  }

  // Reconstruct path
  let normalizedPath = "/" + normalized.join("/");
  if (hasJsonSuffix) {
    normalizedPath += ".json";
  }

  return normalizedPath;
}

/**
 * Gets the retry config for a specific request based on operation metadata.
 *
 * POST operations are NOT retried unless explicitly marked idempotent in
 * metadata (idempotent.natural === true). This prevents duplicate resource
 * creation on transient failures. GET, PUT, DELETE are naturally idempotent
 * and use the operation's retry config or the default.
 */
function getRetryConfigForRequest(method: string, url: string, operationId?: string, keyed = false): RetryConfig {
  const upperMethod = method.toUpperCase();
  // A link request (SPEC section 24) names its operation: its path is the
  // server's route, which the path lookup below cannot be relied on to map.
  const operationName = operationId ?? operationIdFor(upperMethod, url);

  const opMeta = operationName
    ? metadata.operations[operationName as keyof typeof metadata.operations]
    : undefined;

  // POST operations must not be retried unless explicitly marked idempotent.
  // A keyed create (SPEC §7 Gate 2, §13 "Idempotency Keys") runs under its
  // declared block too, but each of its retries is gated on the origin
  // honouring keys, read at that decision (the RetryGate).
  if (upperMethod === "POST") {
    if (opMeta?.idempotent?.natural || keyed) {
      return (opMeta?.retry as RetryConfig) ?? DEFAULT_RETRY_CONFIG;
    }
    return NO_RETRY_CONFIG;
  }

  if (opMeta?.retry) {
    return opMeta.retry as RetryConfig;
  }

  return DEFAULT_RETRY_CONFIG;
}

/**
 * The retry loop, installed beneath the middleware chain as the client's custom
 * fetch (createClient's `fetch` option). openapi-fetch calls it exactly once
 * per logical request, after every onRequest middleware and before every
 * onError/onResponse — so the loop runs to the operation's full declared
 * maxAttempts, and no attempt ever leaves the chain, because the chain sits
 * above the loop.
 *
 * Division of labor with the lifecycle middleware: the loop begins EVERY
 * attempt and finalizes the attempts it abandons (before the backoff sleep);
 * the terminal outcome — the response it returns, or the error it throws — is
 * deliberately NOT finalized here. It flows up through the cache middleware,
 * which may rewrite a 304 into a cached 200 + X-From-Cache, to the lifecycle
 * middleware, which records the post-transform result. Finalizing in the loop
 * would freeze the pre-transformation status, and the idempotent finalize
 * would keep the hooks pass from correcting it.
 *
 * With retry disabled the loop degenerates to a single attempt but still owns
 * hook emission, so start/end events are single-sourced regardless of config.
 */
function createRetryingFetch(
  lifecycle: RequestLifecycle,
  authStrategy: AuthStrategy,
  enableRetry: boolean,
  transport: (request: Request) => Promise<Response>,
  consistency: Consistency,
  prober: Prober,
  etagStore?: ETagStore,
): (input: Request) => Promise<Response> {
  return async (request) => {
    const { method, url } = request;

    // The call's per-call options (SPEC §13), bound to this Request by the
    // per-request middleware the base service passed, which runs after auth,
    // User-Agent and the cache. Undefined for a call made without options, and
    // then every attempt below is exactly what it was before options existed.
    const requestOptions = requestOptionsFor(request);
    // A link request names its operation; any other is found by its path.
    const operationName = operationFor(request)?.operation || operationIdFor(method.toUpperCase(), url);
    // The probe's own call: one attempt, whatever its operation declares, and
    // its answer read for key support alone.
    const isProbe = requestOptions?.values?.[PROBE] === true;
    // Read-your-writes tokens (on a read) and a minted Idempotency-Key (on a
    // create), once per call and before the snapshot every retry rebuilds
    // from, so all attempts carry the same ones (SPEC §13).
    const ticket = consistency.begin(request.headers, method, requestOptions, url, isProbe);
    // A keyed create: a POST of a generated operation that is not idempotent
    // (SPEC §13 "Which requests carry a key"). Its key is the caller's, or
    // the one minted here, immediately before the first attempt.
    const keyed = needsIdempotencyKey(method, operationName);
    const mintedKey = keyed ? mintKeyFor(request.headers, method, operationName, requestOptions) : undefined;
    // The key the SDK sends it under: the minted one, or the caller's own
    // header, which replaces it. Only an attempt sent under it can be resent:
    // a configure that removed or changed the key sent none the SDK can
    // stand behind (SPEC §13 "Retry").
    const sdkKey = keyed ? keyUnderCallerHeaders(request.headers, requestOptions) : null;
    // The SDK-built headers, snapshotted before attempt 1 applies the caller's
    // headers and configure, so a retry rebuilds from the SDK's request and
    // configure never sees its own previous attempt's edits.
    const sdkHeaders = requestOptions ? new Headers(request.headers) : request.headers;
    // A link request (SPEC section 24) is bound to its operation by the link
    // sibling: its path is the server's route, which the path lookup cannot be
    // relied on to map. Any other request on this stack binds none.
    const retryConfig = getRetryConfigForRequest(method, url, operationFor(request)?.operation, keyed);
    // A caller-built RequestBody (the octet-stream uploads) is bound to the
    // request; a body over a stream that opens once is sent once (SPEC §18),
    // so the answer to that one send reaches the caller as §6 maps it.
    const given = requestBodyFor(request);
    const effectiveConfig: RetryConfig = {
      ...retryConfig,
      maxAttempts: enableRetry && !sendsOnce(given) && !isProbe ? retryConfig.maxAttempts : 1,
    };
    // A refused minted key is resent once without it (SPEC §13 "Refusals"),
    // retry or no retry, unless the body can be sent only once.
    const mayResendKeyless = mintedKey !== undefined && !sendsOnce(given);

    // Serialize the body once, before the first send, because Request.body is
    // a stream that can only be consumed once and a retry needs to replay it.
    // clone() tees the stream, so attempt 1 sends the original untouched and
    // replays read from this buffer. Requests that can never be resent —
    // including every POST that is neither idempotent nor keyed, via
    // NO_RETRY_CONFIG — skip the buffering.
    const upperMethod = method.toUpperCase();
    // A caller-built RequestBody is never buffered: a stream source is opened
    // again for each attempt instead.
    let bodyBuffer: ArrayBuffer | null = null;
    if (
      !given &&
      (effectiveConfig.maxAttempts > 1 || mayResendKeyless) &&
      (upperMethod === "POST" || upperMethod === "PUT" || upperMethod === "PATCH") &&
      request.body
    ) {
      bodyBuffer = await request.clone().arrayBuffer();
    }

    let attemptRequest = request;
    let sentKey: string | null = null;
    let lastAttempt = 1;
    // Set for the one keyless resend: its attempt drops the minted key.
    let keyless = false;
    const makeAttempt = async (attempt: number): Promise<Response> => {
      lastAttempt = attempt;
      if (attempt > 1) {
        // Rebuild from the original request: the headers carry everything the
        // onRequest middleware attached (auth, User-Agent, If-None-Match), and
        // the signal keeps the caller's cancellation and the per-request
        // timeout — one budget shared by all attempts and backoffs.
        const reopened = given ? openBody(given) : undefined;
        const headers = new Headers(sdkHeaders);
        if (keyless) headers.delete("Idempotency-Key");
        attemptRequest = new Request(url, {
          method,
          headers,
          body: reopened ? reopened.init : bodyBuffer,
          signal: request.signal,
          ...(reopened?.stream ? { duplex: "half" } : {}),
        } as RequestInit);

        // Refresh auth (the token may have rotated since the last attempt).
        // The attempt is already begun, so a throwing refresh lands on a live
        // attempt; the terminal marker carries it raw past the loop's retry
        // classification to the lifecycle middleware's onError.
        try {
          await authStrategy.authenticate(attemptRequest.headers);
        } catch (error) {
          throw new TerminalRetryError(error);
        }
        // A new credential is a new identity: the store's key and validator
        // follow it.
        await etagStore?.rekey(request, attemptRequest);
      }

      // Caller headers, then configure, after the SDK's last word on this
      // attempt (including the refreshed Authorization above); then the
      // transport, with the attempt bound to the call's options. A throw from
      // the caller's configure is attempt preparation, like the auth refresh:
      // terminal, never classified as a transport failure and retried.
      let prepared: Request;
      try {
        prepared = applyRequestOptions(attemptRequest, requestOptions);
      } catch (error) {
        throw new TerminalRetryError(error);
      }
      // The key this attempt carries as prepared. A resend under a key other
      // than the one the attempt before it sent (configure changed or removed
      // it) is withheld before the transport: the call ends with that
      // attempt's outcome, its key kept (SPEC §13 "Idempotency Keys"). The
      // keyless resend drops the key on purpose and is not a retry.
      const key = keyed && !keyless ? prepared.headers.get("Idempotency-Key") : null;
      if (attempt > 1 && keyed && !keyless && key !== sentKey) {
        void prepared.body?.cancel().catch(() => {});
        throw new WithheldRetry();
      }
      sentKey = key;
      const response = noteCacheDirective(prepared.headers, await transport(prepared));
      reportWholeBodySent(given);
      // Every answer from the wire, beneath the store and before anything
      // decodes it, a retried one too: its token is captured, and it says
      // what the origin does with keys (SPEC §13 "Capture", "Support, per
      // origin").
      consistency.end(ticket, response, prepared.url);
      return noteIdempotencyKey(response, sentKey);
    };

    // A keyed create retries only while its origin honours keys, read at each
    // decision; a 409 idempotency_in_progress joins its retryOn; and one whose
    // response is lost while support is unknown sends the call's one probe
    // (SPEC §13 "Retry", "Probe on ambiguity"). The probe's own call never
    // probes.
    // `probed` states SPEC §13's "at most once per call" rather than enforcing
    // it: support never returns to unknown, and a probe that leaves it unknown
    // ends the call (the gate stays shut), so nothing reaches a second one.
    let probed = false;
    // Whether the attempt just sent carried the SDK's key, as sent.
    const keySent = () => sdkKey !== null && sentKey === sdkKey;
    const gate: RetryGate | undefined = keyed && !isProbe
      ? {
          eligible: () => consistency.honoured && keySent(),
          retryAlso: (response) => isInProgressRefusal(response),
          probe: async (response, error) => {
            if (probed || consistency.support !== "unknown" || !keySent()) return;
            // Only a lost response: a status, 5xx included, is an answer,
            // and an honoured origin resends only what retryOn names.
            if (response || !mayHaveBeenSent(error)) return;
            probed = true;
            await prober.send?.(requestOptions?.signal);
          },
        }
      : undefined;

    const emit: RetryEmit = {
      begin: (attempt) => lifecycle.begin(request, method, url, attempt),
      finalize: (outcome) => lifecycle.finalize(request, method, url, outcome),
      retrying: (failedAttempt, error, delayMs) =>
        lifecycle.retrying(method, url, failedAttempt, error, delayMs),
    };

    try {
      let response = await executeWithRetry(makeAttempt, effectiveConfig, emit, request.signal, gate);
      if (mayResendKeyless && sentKey === mintedKey && (await isUnsupportedRefusal(response))) {
        // The operation takes no key, and the server ran nothing: the same
        // request once more without it. A new request, never retried.
        emit.finalize({ statusCode: response.status });
        void response.body?.cancel().catch(() => {});
        keyless = true;
        emit.begin(lastAttempt + 1);
        response = await makeAttempt(lastAttempt + 1);
      }
      return response;
    } catch (error) {
      // Unwrap the terminal marker so the original error's identity survives
      // to the lifecycle middleware's onError (and to the caller).
      if (error instanceof TerminalRetryError) throw error.reason;
      throw keyedTransportError(error, sentKey, requestOptions?.signal);
    }
  };
}

/**
 * The `Idempotency-Key` a request carries once the call's own headers are
 * set (they replace the SDK's), before `configure` runs.
 */
function keyUnderCallerHeaders(headers: Headers, options: RequestOptions | undefined): string | null {
  const final = new Headers(headers);
  try {
    for (const [name, value] of Object.entries(options?.headers ?? {})) {
      if (name.toLowerCase() === "idempotency-key") final.set(name, value);
    }
  } catch {
    return null; // a value no request can carry: applying the call's headers refuses it before any send
  }
  return final.get("Idempotency-Key");
}

/** The call's probe (SPEC §13 "Probe on ambiguity"), installed once the client's services exist. */
interface Prober {
  send?: (signal: AbortSignal | undefined) => Promise<void>;
}

/** Marks the probe's own call in its request options: one attempt, and no probe of its own. */
const PROBE: unique symbol = Symbol("@37signals/basecamp.idempotencyProbe");

/**
 * A keyed create's transport failure, as the network error carrying the key
 * it sent (SPEC §13 "The key on an ambiguous failure"), its cause kept. Not
 * retryable: a blind resend duplicates on a server that does not honour keys,
 * so only a resend under this key, to one that does, is safe. The caller's
 * own cancellation passes through as it is; the client's request timeout is
 * a lost answer like any other. The SDK's own error gains the key.
 */
function keyedTransportError(error: unknown, key: string | null, callerSignal: AbortSignal | undefined): unknown {
  if (!key || callerSignal?.aborted) return error;
  if (error instanceof BasecampError) return withIdempotencyKey(error, key);
  const cause = error instanceof Error ? error : new Error(renderThrown(error), { cause: error });
  const timedOut = error instanceof DOMException && (error.name === "TimeoutError" || error.name === "AbortError");
  return new BasecampError("network", timedOut ? "The request timed out" : `Network error: ${cause.message}`, {
    cause,
    retryable: false,
    idempotencyKey: key,
    hint: "The create may or may not have happened: check, or resend it under the same Idempotency-Key",
  });
}

// =============================================================================
// Pagination Helper
// =============================================================================


/**
 * Fetches all pages of a paginated resource using Link header pagination.
 * Automatically follows rel="next" links until no more pages exist, or until
 * `maxPages` pages have been consumed.
 *
 * The cap is not optional in spirit: a Link header naming the page it was
 * served from makes "until no more pages exist" never true, and the header is
 * attacker-influenced (that is why `isSameOrigin` is checked below). Every
 * other pagination loop in this SDK, and in the other five, is bounded the
 * same way. Reaching the cap stops quietly — there is no meta channel on a
 * bare `T[]` to report it, and throwing would break callers who legitimately
 * have that many pages.
 *
 * @param maxPages - Safety cap on pages CONSUMED. Must be a positive integer;
 *   `0`, negatives, `NaN`, `Infinity` and non-integers all throw
 *   `BasecampError("usage")` before any request is made. Defaults to
 *   `DEFAULT_MAX_PAGES`.
 * @throws {BasecampError} with `code: "usage"` if `maxPages` is not a positive
 *   integer.
 *
 * @example
 * ```ts
 * const response = await client.GET("/projects.json");
 *
 * const allProjects = await fetchAllPages(
 *   response.response,
 *   (r) => r.json() as Promise<any[]>
 * );
 * ```
 */
export async function fetchAllPages<T>(
  initialResponse: Response,
  parse: (response: Response) => Promise<T[]>,
  authHeader?: string,
  maxPages: number = DEFAULT_MAX_PAGES
): Promise<T[]> {
  assertValidMaxPages(maxPages);

  const results: T[] = [];
  let response = initialResponse;

  for (let page = 1; page <= maxPages; page++) {
    const items = await parse(response.clone());
    results.push(...items);

    // Before reading the Link header, not after fetching it. The loop consumes
    // the current page at the head of the iteration and fetches the next at the
    // tail, so testing the cap only in the `for` condition would let the final
    // allowed iteration issue a request whose response is never parsed and
    // never returned — and that request goes to a URL taken from an
    // attacker-influenceable header. `maxPages` counts pages CONSUMED, matching
    // BaseService.followPagination.
    if (page === maxPages) break;

    const rawNextUrl = parseNextLink(response.headers.get("Link"));
    if (!rawNextUrl) break;

    // Resolve relative URLs against the current page URL (handles path-relative links)
    const nextUrl = resolveURL(response.url, rawNextUrl);

    // Validate same-origin to prevent SSRF / token leakage via poisoned Link headers
    if (!isSameOrigin(nextUrl, initialResponse.url)) {
      throw new Error(`Pagination Link header points to different origin: ${nextUrl}`);
    }

    const headers: Record<string, string> = { Accept: "application/json" };
    if (authHeader) {
      headers["Authorization"] = authHeader;
    }

    response = await fetch(nextUrl, { headers });
  }

  return results;
}

/**
 * Async generator that yields pages of results one at a time.
 * Useful for processing large datasets without loading everything into memory.
 *
 * Bounded by `maxPages` for the same reason as {@link fetchAllPages}: a Link
 * header that points at its own page would otherwise yield forever.
 *
 * Validation is EAGER, which is why this is a plain function returning a
 * generator rather than an `async function*`. The body of an `async function*`
 * does not run until something iterates it, so a check written inside one would
 * surface a bad `maxPages` at some later `for await` — possibly in a different
 * function, on a generator that was passed along. A usage error is a programmer
 * error and belongs at the call site that made it.
 *
 * @param maxPages - Safety cap on pages CONSUMED. Must be a positive integer;
 *   `0`, negatives, `NaN`, `Infinity` and non-integers all throw
 *   `BasecampError("usage")` from this call, before the generator is created
 *   and before any request is made. Defaults to `DEFAULT_MAX_PAGES`.
 * @throws {BasecampError} with `code: "usage"` if `maxPages` is not a positive
 *   integer.
 *
 * @example
 * ```ts
 * for await (const page of paginateAll(response.response, (r) => r.json() as Promise<any[]>)) {
 *   console.log(`Processing ${page.length} items`);
 * }
 * ```
 */
export function paginateAll<T>(
  initialResponse: Response,
  parse: (response: Response) => Promise<T[]>,
  authHeader?: string,
  maxPages: number = DEFAULT_MAX_PAGES
): AsyncGenerator<T[], void, unknown> {
  assertValidMaxPages(maxPages);

  return paginatePages(initialResponse, parse, authHeader, maxPages);
}

/**
 * The generator body behind {@link paginateAll}. Split out only so the cap can
 * be validated before the generator object exists; `maxPages` is already known
 * good here.
 */
async function* paginatePages<T>(
  initialResponse: Response,
  parse: (response: Response) => Promise<T[]>,
  authHeader: string | undefined,
  maxPages: number
): AsyncGenerator<T[], void, unknown> {
  let response = initialResponse;

  for (let page = 1; page <= maxPages; page++) {
    const items = await parse(response.clone());
    yield items;

    // See {@link fetchAllPages}: breaking here rather than relying on the loop
    // condition is what keeps the last allowed iteration from issuing a fetch
    // whose response is never yielded.
    if (page === maxPages) break;

    const rawNextUrl = parseNextLink(response.headers.get("Link"));
    if (!rawNextUrl) break;

    // Resolve relative URLs against the current page URL (handles path-relative links)
    const nextUrl = resolveURL(response.url, rawNextUrl);

    // Validate same-origin to prevent SSRF / token leakage via poisoned Link headers
    if (!isSameOrigin(nextUrl, initialResponse.url)) {
      throw new Error(`Pagination Link header points to different origin: ${nextUrl}`);
    }

    const headers: Record<string, string> = { Accept: "application/json" };
    if (authHeader) {
      headers["Authorization"] = authHeader;
    }

    response = await fetch(nextUrl, { headers });
  }
}

// Re-export pagination utilities (defined in pagination-utils.ts to avoid circular deps)
export { parseNextLink, resolveURL, isSameOrigin };
