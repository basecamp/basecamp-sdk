/**
 * Conformance test runner for the TypeScript Basecamp SDK.
 *
 * Reads JSON test definitions from conformance/tests/ and executes them
 * against the SDK using MSW (Mock Service Worker) for HTTP mocking.
 *
 * Mirrors the Go reference runner at conformance/runner/go/main.go.
 */

import { describe, it, expect, afterEach, afterAll, beforeAll } from "vitest";
import { http, HttpResponse } from "msw";
import { setupServer } from "msw/node";
import {
  createBasecampClient,
  requestOptionsFor,
  BasecampError,
  FRESHNESS_MODE,
  NotConfirmedError,
  OutcomeUnknownError,
  PeopleConfirmationRequiredError,
  ContentVersionConflictError,
  RecordingSummaryError,
  bookmarkLink,
  bubbleUpLink,
  subscriptionLink,
  todoCompletionLink,
  unreadLink,
  parseFlexibleTime,
  FilingError,
} from "@37signals/basecamp";
import type {
  BasecampClient,
  RequestOptions,
  CreateDirectUploadAttachmentRequest,
  CreateEntryScheduleRequest,
  Page,
  RecordingRef,
  UpdateScheduleEntryRequest,
} from "@37signals/basecamp";
import * as fs from "node:fs";
import * as path from "node:path";
import { fileURLToPath } from "node:url";
import {
  caseCountFailure,
  countNonLiveCases,
  isMockMode,
  writeExecutionManifest,
} from "./case-census.js";
import { checkDelayGaps } from "./delay-gaps.js";
import { resolveHeaderValue } from "./header-tokens.js";
import { errorRaisedFailure } from "./error-raised.js";
import { checkRequestCount, checkUrlOrigin, requestCountApplies } from "./request-count.js";
import { checkForeignRequestCount, checkRequestQueryAbsent } from "./request-query.js";
import { checkQueryParam } from "./query-param.js";
import { RequestOptionsForwarding } from "./request-options-forwarding.js";
import { requestBodyRawFailure, requestHeaderSameFailure, requestHeaderValueFailure } from "./request-wire.js";

// =============================================================================
// Types mirroring conformance/schema.json
// =============================================================================

interface MockResponse {
  status?: number;
  networkError?: boolean;
  headers?: Record<string, string>;
  body?: unknown;
  delay?: number;
}

interface Assertion {
  type: string;
  expected?: unknown;
  min?: number;
  max?: number;
  path?: string;
  index?: number;
  /** requestHeaderSame: the second request compared with the one at `index`. */
  otherIndex?: number;
  /** requestBodyRaw: how `expected` spells the bytes (utf8 by default, or base64). */
  encoding?: string;
}

interface CaseRequestOptions {
  headers?: Record<string, string>;
  probe?: string;
  /** The freshness mode (SPEC §13), under `FRESHNESS_MODE`. */
  freshness?: string;
}

interface PriorCall {
  operation: string;
  method?: string;
  path?: string;
  pathParams?: Record<string, number | string>;
  queryParams?: Record<string, unknown>;
  requestBody?: Record<string, unknown>;
  requestOptions?: CaseRequestOptions;
}

interface TestCase {
  name: string;
  description?: string;
  operation: string;
  method?: string;
  path?: string;
  pathParams?: Record<string, number | string>;
  queryParams?: Record<string, unknown>;
  requestBody?: Record<string, unknown>;
  /**
   * Link siblings only (SPEC section 24): the link passed to the sibling, every
   * `{origin}` replaced with the mock server's origin.
   */
  link?: string;
  mockResponses: MockResponse[];
  assertions: Assertion[];
  tags?: string[];
  /** Page reads: a literal continuation for the first call (SPEC section 8). */
  continuation?: string;
  /**
   * Page reads: how many more times to call after the first, each with the
   * previous page's `next` passed through its string form. Stops early when a
   * page has no next. Assertions read the last page.
   */
  followNext?: number;
  configOverrides?: {
    baseUrl?: string;
    maxPages?: number;
    maxItems?: number;
    page?: number;
    maxRetries?: number;
    developmentHttpHosts?: string[];
    webOrigins?: string[];
    /** The SDK's own response store: `enableCache` here. */
    cacheEnabled?: boolean;
  };
  /** SPEC §13 per-call request options the runner attaches to the case's call. */
  requestOptions?: CaseRequestOptions;
  /**
   * Calls made first, in order, on the same client, each answered from the
   * front of mockResponses (SPEC §19). Not asserted; one that fails fails the
   * case as a fixture error.
   */
  priorCalls?: PriorCall[];
  /**
   * Live tests are loaded by live-runner.test.ts; this runner ignores them.
   * Defaults to "mock" when omitted.
   */
  mode?: "mock" | "live";
}

// =============================================================================
// Constants
// =============================================================================

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const TESTS_DIR = path.resolve(__dirname, "../../tests");

/**
 * Allowance for Node timers firing early. libuv rounds a timer's deadline down
 * internally, so `setTimeout(2000)` can elapse in ~1999.9ms of wall clock.
 * Small enough that no real backoff regression fits inside it.
 */
const TIMER_SLACK_MS = 2;
const TEST_ACCOUNT_ID = "999";

/**
 * The runner's own request-options value key (SPEC §13). The fixture's
 * `requestOptions.probe` travels under it, opaque to the SDK; the probe
 * transport below — standing in for an app's `fetch` — reads it back with
 * `requestOptionsFor` and reflects it into X-Conformance-Probe, which is the
 * only way the value can reach the wire.
 */
const PROBE = Symbol("conformance-probe");

/** Which cases' arms forwarded their request options (request-options-forwarding.ts). */
const requestOptionsForwarding = new RequestOptionsForwarding<TestCase>();

function requestOptionsOf(tc: TestCase): RequestOptions | undefined {
  const ro = tc.requestOptions;
  if (!ro) return undefined;
  requestOptionsForwarding.mark(tc);
  const values = {
    ...(ro.probe !== undefined ? { [PROBE]: ro.probe } : {}),
    ...(ro.freshness !== undefined ? { [FRESHNESS_MODE]: ro.freshness } : {}),
  };
  return {
    ...(ro.headers ? { headers: ro.headers } : {}),
    ...(Object.getOwnPropertySymbols(values).length > 0 ? { values } : {}),
  };
}

/**
 * A prior call as a case of its own, so it dispatches through the same arms
 * and its request options are held to the same forwarding check. It keeps the
 * case's client configuration, and nothing it carries is asserted.
 */
function priorCase(tc: TestCase, prior: PriorCall, position: number): TestCase {
  // Every field the prior call carries, as given (the schema's set is the
  // case's own operation fields), so none can be dropped on the way.
  return {
    ...prior,
    name: `${tc.name} (prior call ${position + 1}, ${prior.operation})`,
    ...(tc.configOverrides !== undefined ? { configOverrides: tc.configOverrides } : {}),
    mockResponses: [],
    assertions: [],
  };
}

/** The longest a case's mocks keep the SDK waiting, for its test timeout. */
function caseTimeoutMs(tc: TestCase): number {
  const delays = tc.mockResponses.reduce((total, mock) => total + (mock.delay ?? 0), 0);
  return 15_000 + delays;
}

async function probeTransport(request: Request): Promise<Response> {
  const probe = requestOptionsFor(request)?.values?.[PROBE];
  if (typeof probe === "string") request.headers.set("X-Conformance-Probe", probe);
  // Resolved per request so MSW's interception of globalThis.fetch applies.
  return globalThis.fetch(request);
}

/**
 * The runner's second mock origin, which `{{foreignOrigin}}` resolves to. An
 * http localhost origin, so the SDK's HTTPS rule never refuses it before the
 * origin check under test does; the second candidate covers a case whose
 * baseUrl happens to be the first.
 */
const FOREIGN_ORIGIN_CANDIDATES = ["http://127.0.0.1:9877", "http://127.0.0.1:9878"];

function foreignOriginFor(origin: string): string {
  return FOREIGN_ORIGIN_CANDIDATES.find((candidate) => candidate !== origin)!;
}

/**
 * Tests the TS SDK cannot pass, each with its reason. Kept per-line in sync
 * with SPEC §19's zero-skip roster.
 */
// A Map, not an object literal: the key is a fixture case name, and
// `{}["constructor"]` is a hit — a case named that would be silently skipped and
// reported as waived with a function body as its reason.
const TS_SDK_SKIPS = new Map<string, string>([
  [
    "Large integer IDs preserved without precision loss",
    "JavaScript loses precision on integers > Number.MAX_SAFE_INTEGER (2^53)",
  ],
]);

/**
 * Operations whose fixture `path` names a hop other than request 0, so the
 * generic first-request path invariant does not apply: the multi-hop download
 * flows (the path is the raw download URL), and the mention composite, whose
 * path is the comment write that follows the people read. DownloadURL keeps
 * its own stricter hop-1 invariant below, and the mention composite pins both
 * of its hops with explicit requestPath assertions.
 */
const MULTI_HOP_OPERATIONS = new Set([
  "DownloadURL",
  "UploadsDownload",
  "CommentsCreateWithMentions",
]);

/**
 * Recognize a genuine transport-level failure (fetch rejection). The TS SDK
 * does not wrap these into a BasecampError, so the raw error surfaces: MSW's
 * HttpResponse.error() rejects with a TypeError ("Failed to fetch"); undici
 * variants say "fetch failed". Match on the message only — an arbitrary
 * TypeError from an unrelated runner/SDK bug must NOT be misclassified as a
 * transport failure (that would let an `errorType: "network"` assertion pass
 * while hiding a real regression).
 */
function isNetworkRejection(err: unknown): boolean {
  if (!(err instanceof Error)) return false;
  return /failed to fetch|fetch failed|network(?: request)? failed|socket|econn/i.test(
    err.message,
  );
}

/**
 * Names a composite's own error identity for the `errorType` assertion, so a
 * fixture can pin that "unresolved" is neither an API read failure nor
 * incomplete discovery — an identity the message text cannot carry.
 *
 * The names are the fixture's vocabulary, shared with the Go runner's
 * `semanticErrorType`; each port maps its own error kinds onto them. Here the
 * mapping is the `kind` a `RecordingSummaryError` carries, which is exactly
 * what a consumer matches on: nothing is parsed out of a message, and the
 * error's `code` is still what the taxonomy says (`usage`, `not_found`,
 * `api_error`) for every caller that only knows about that.
 */
function semanticErrorType(err: unknown): string | undefined {
  if (err instanceof RecordingSummaryError || err instanceof FilingError) return err.kind;
  return undefined;
}

/**
 * Resolves a dotted `responseBody` / `requestBody` path — `bucket.id`,
 * `assignees.0.id` — the way the Go runner's `digPath` does: object keys and
 * array indices, no wildcards. A path with no dot resolves as the plain
 * top-level key it always did.
 */
function digPath(root: unknown, dotted: string): { value: unknown; present: boolean } {
  let current: unknown = root;
  for (const key of dotted.split(".")) {
    if (Array.isArray(current)) {
      // Digits only, as Go's strconv.Atoi reads them: `Number("")` is 0 and
      // `Number(" 1")` is 1, so a typo'd path would silently resolve to an
      // element instead of reporting the field absent.
      // Leading zeros are allowed, because Atoi accepts them.
      if (!/^[0-9]+$/.test(key)) return { value: undefined, present: false };
      const index = Number(key);
      if (index >= current.length) {
        return { value: undefined, present: false };
      }
      current = current[index];
      continue;
    }
    if (typeof current !== "object" || current === null) return { value: undefined, present: false };
    const record = current as Record<string, unknown>;
    // hasOwnProperty, not `in`: the result is a live SDK object rather than
    // re-decoded JSON, so `in` reaches Object.prototype and reports
    // "constructor" or "toString" as present. Go digs a map, which has no
    // prototype to reach.
    if (!Object.prototype.hasOwnProperty.call(record, key)) {
      return { value: undefined, present: false };
    }
    current = record[key];
  }
  return { value: current, present: true };
}

/**
 * The sub-millisecond part of an RFC 3339 timestamp, as nanoseconds-worth of
 * digits. `Date.parse` resolves only to the millisecond and truncates the rest,
 * so ".0001Z" and ".0009Z" — different instants — parse to the same number;
 * Go compares at nanosecond precision (`time.RFC3339Nano`) and must not be the
 * stricter of the two runners. The offset shifts whole seconds only, so the
 * fraction is comparable as written.
 */
function fractionalDigits(timestamp: string): string {
  const fraction = /\.(\d+)/.exec(timestamp);
  return (fraction?.[1] ?? "").padEnd(9, "0").slice(0, 9);
}

/**
 * Whether two values agree once RFC 3339 timestamps are compared as instants,
 * so a fixture can pin a time without making any one language's rendering the
 * contract: "2024-01-20T15:30:00.000-06:00" and "2024-01-20T21:30:00Z" agree.
 * Mirrors the Go runner's `compareValues`.
 */
function isRealTimestamp(timestamp: string): boolean {
  // Date.parse rolls out-of-range fields over instead of refusing them, so
  // "2024-02-30T00:00:00Z" and "2024-03-01T00:00:00Z" parse to one instant, as
  // do "2024-01-20T24:00:00Z" and "2024-01-21T00:00:00Z". Go's time.Parse
  // rejects both outright ("day out of range", "hour out of range"), and an
  // invalid timestamp must not be accepted here as equal to a valid one.
  const parts = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})/.exec(timestamp);
  if (parts === null) return false;
  const [year, month, day, hour, minute, second] = parts.slice(1).map(Number) as [
    number,
    number,
    number,
    number,
    number,
    number,
  ];
  if (hour > 23 || minute > 59 || second > 59) return false;

  const at = new Date(Date.UTC(year, month - 1, day));
  // Date.UTC maps years 0-99 into 1900-1999, so a four-digit year below 0100
  // would never compare equal to itself without this.
  if (year < 100) at.setUTCFullYear(year);
  return at.getUTCFullYear() === year && at.getUTCMonth() === month - 1 && at.getUTCDate() === day;
}

function sameInstant(expected: unknown, actual: unknown): boolean {
  if (typeof expected !== "string" || typeof actual !== "string") return false;
  // Anchored so a bare number or a prose string can never be read as a date.
  // Uppercase T and Z only: Go matches time.RFC3339Nano literally and refuses
  // the lowercase spellings RFC 3339 permits, falling back to exact string
  // comparison. Accepting them here would make this assertion looser than the
  // one it mirrors.
  const rfc3339 = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$/;
  if (!rfc3339.test(expected) || !rfc3339.test(actual)) return false;
  if (!isRealTimestamp(expected) || !isRealTimestamp(actual)) return false;
  const expectedAt = Date.parse(expected);
  if (!Number.isFinite(expectedAt) || expectedAt !== Date.parse(actual)) return false;
  return fractionalDigits(expected) === fractionalDigits(actual);
}

// =============================================================================
// Test infrastructure
// =============================================================================

const server = setupServer();
beforeAll(() => server.listen({ onUnhandledRequest: "error" }));
afterEach(() => server.resetHandlers());
afterAll(() => server.close());

// =============================================================================
// Operation dispatcher
// =============================================================================

/** Fixture wire keys (snake_case) → SDK todo write params (camelCase). */
const TODO_WIRE_TO_SDK: Record<string, string> = {
  content: "content",
  description: "description",
  assignee_ids: "assigneeIds",
  completion_subscriber_ids: "completionSubscriberIds",
  due_on: "dueOn",
  starts_on: "startsOn",
  notify: "notify",
  repetition_schedule_attributes: "repetitionScheduleAttributes",
};

/** Map only the keys present in the fixture requestBody onto SDK param names. */
function mapTodoWireFields(body: Record<string, unknown>): Record<string, unknown> {
  const mapped: Record<string, unknown> = {};
  for (const [wire, sdk] of Object.entries(TODO_WIRE_TO_SDK)) {
    if (wire in body) mapped[sdk] = body[wire];
  }
  return mapped;
}

/**
 * Fixture wire keys → SDK todolist write params. The writable set on
 * `PUT /{accountId}/todolists/{id}.json` is {name, description} plus the
 * track_todolist directive; CreateTodolist takes those and visible_to_clients.
 */
const TODOLIST_WIRE_TO_SDK: Record<string, string> = {
  name: "name",
  description: "description",
  track_todolist: "trackTodolist",
  visible_to_clients: "visibleToClients",
};

/** Map only the keys present in the fixture requestBody onto SDK param names. */
function mapTodolistWireFields(body: Record<string, unknown>): Record<string, unknown> {
  const mapped: Record<string, unknown> = {};
  for (const [wire, sdk] of Object.entries(TODOLIST_WIRE_TO_SDK)) {
    if (wire in body) mapped[sdk] = body[wire];
  }
  return mapped;
}

/**
 * Fixture wire keys → SDK schedule-entry write params. The writable set on
 * `PUT /{accountId}/schedule_entries/{entryId}.json` is the five full-state fields
 * (summary, starts_at, ends_at, description, all_day) plus the four
 * addressed-only ones (participant_ids, notify, url, highlighted).
 */
const SCHEDULE_ENTRY_WIRE_TO_SDK = {
  summary: "summary",
  starts_at: "startsAt",
  ends_at: "endsAt",
  description: "description",
  all_day: "allDay",
  participant_ids: "participantIds",
  notify: "notify",
  url: "url",
  highlighted: "highlighted",
} as const satisfies Record<string, keyof UpdateScheduleEntryRequest>;

/**
 * Map only the keys present in the fixture requestBody onto SDK param names.
 *
 * Presence-bearing on purpose, and `in` rather than a value test: `url: ""`,
 * `highlighted: false` and `participant_ids: []` are addresses that must reach
 * the wire, while a key the fixture omits must never appear in the body at all
 * — BC3 preserves those three on omission, so a spurious key would clear what
 * the server is holding.
 */
// Create takes `status` too — a Recording column BC3 reads outside the
// schedule_entry envelope, so it is not a ReplaceScheduleEntry member and does
// not belong in the shared map above.
function mapScheduleEntryCreateFields(body: Record<string, unknown>): CreateEntryScheduleRequest {
  const mapped = mapScheduleEntryWireFields(body) as Record<string, unknown>;
  if ("status" in body) mapped.status = body.status;
  return mapped as unknown as CreateEntryScheduleRequest;
}

function mapScheduleEntryWireFields(body: Record<string, unknown>): UpdateScheduleEntryRequest {
  const mapped: Record<string, unknown> = {};
  for (const [wire, sdk] of Object.entries(SCHEDULE_ENTRY_WIRE_TO_SDK)) {
    if (wire in body) mapped[sdk] = body[wire];
  }
  return mapped as UpdateScheduleEntryRequest;
}

// The date window every GetUpcomingSchedule case is dispatched with. Fixed in
// the runner rather than read from the case: the cases predate the
// requestQueryParam assertion, which could now pin it.
const UPCOMING_WINDOW_START = "2026-06-01";
const UPCOMING_WINDOW_END = "2026-06-30";

// The query every Search case is dispatched with, fixed for the same reason. It
// is required, and the mock returns its queued body regardless of what is asked
// for.
const SEARCH_QUERY = "Leto";

/**
 * Flattens the upcoming-schedule envelope into top-level scalars.
 *
 * TypeScript, like Go, resolves a responseBody path as a top-level key only, so
 * the assertions read scalars rather than walk into the arrays. TypeScript has
 * no runtime decoder, so this reads the parsed body through the generated types
 * — the compile-time half of the contract; the strict tiers (Swift, Kotlin)
 * build the same summary out of decoded models.
 */
function summarizeUpcoming(
  envelope: Awaited<ReturnType<BasecampClient["reports"]["upcoming"]>>,
): Record<string, unknown> {
  const entries = envelope.schedule_entries;
  const occurrences = envelope.recurring_schedule_entry_occurrences;
  const assignables = envelope.assignables;

  const summary: Record<string, unknown> = {
    schedule_entries_count: entries.length,
    recurring_occurrences_count: occurrences.length,
    assignables_count: assignables.length,
  };
  if (entries.length > 0) {
    summary.entry_summary = entries[0].summary;
    summary.entry_recurring = entries[0].recurring;
    summary.entry_bucket_name = entries[0].bucket.name;
    summary.entry_starts_at_form = parseFlexibleTime(entries[0].starts_at).kind === "date" ? "date" : "date-time";
  }
  if (occurrences.length > 0) {
    summary.occurrence_recurring = occurrences[0].recurring;
    summary.occurrence_all_day = occurrences[0].all_day;
    summary.occurrence_starts_at = occurrences[0].starts_at;
    summary.occurrence_starts_at_form = parseFlexibleTime(occurrences[0].starts_at).kind === "date" ? "date" : "date-time";
  }
  if (assignables.length > 0) {
    summary.assignable_content = assignables[0].content;
    summary.assignable_type = assignables[0].type;
    summary.assignable_parent_title = assignables[0].parent.title;
    summary.assignable_completion_url = assignables[0].completion_url;
  }
  return summary;
}

/**
 * The merged composites' options: a case's queryParams.time_zone is the zone
 * argument (SPEC §18 "Merged Upcoming Schedule"), handed to the method, which
 * sends it on its read. Absent, the composite keys dates in UTC and sends none.
 */
function mergedUpcomingOptions(tc: TestCase): { timeZone: string } | undefined {
  const timeZone = tc.queryParams?.time_zone;
  return timeZone === undefined ? undefined : { timeZone: String(timeZone) };
}

/**
 * Flattens a merged upcoming schedule: counts, and each merged entry as
 * `<id>/<comments_count>` in order (comments_count tells apart two occurrences
 * that share an id), read back through the SDK's own result type.
 */
function summarizeMergedUpcoming(
  merged: Awaited<ReturnType<BasecampClient["reports"]["upcomingMerged"]>>,
): Record<string, unknown> {
  return {
    schedule_entries_count: merged.schedule_entries.length,
    order: merged.schedule_entries.map((e) => `${e.id}/${e.comments_count}`).join(","),
    assignables_count: merged.assignables.length,
    assignable_ids: merged.assignables.map((a) => String(a.id)).join(","),
  };
}

type FeedEventRow = {
  id: number;
  event_type: string;
  recording_id: number;
  performed_by_id?: number | null;
  details?: {
    boost_id?: number | null;
    boosted_event_id?: number | null;
    boosted_event_type?: string | null;
    column_id?: number | null;
    previous_column_id?: number | null;
  };
};

// Flattens a poll page into top-level scalars; null and absence become boolean
// predicates because a responseBody path is a top-level key only.
function summarizeEventFeedPage(page: {
  events: Array<Omit<FeedEventRow, "details"> & { details?: unknown }>;
  position: string;
  next?: string;
}): Record<string, unknown> {
  const result: Record<string, unknown> = {
    event_count: page.events.length,
    position: page.position,
    has_next: typeof page.next === "string" && page.next.length > 0,
  };
  const first = page.events[0];
  if (!first) return result;
  result.first_event_id = first.id;
  result.first_event_type = first.event_type;
  result.first_recording_id = first.recording_id;
  result.first_performed_by_null = first.performed_by_id == null;
  result.first_has_details = first.details != null;
  for (const event of page.events) {
    // `details` is a verbatim document (`unknown` in the generated type).
    const details = event.details as FeedEventRow["details"];
    if (!details) continue;
    if (details.boost_id != null) {
      if (details.boosted_event_id === null && details.boosted_event_type === null) {
        // A boost on the recording itself: both boosted_* members are explicit nulls.
        result.recording_boost_id = details.boost_id;
        result.recording_boost_nulls = true;
      } else {
        result.boost_id = details.boost_id;
        if (event.performed_by_id != null) result.boost_performed_by_id = event.performed_by_id;
        if (details.boosted_event_id != null) result.boosted_event_id = details.boosted_event_id;
        if (details.boosted_event_type != null) result.boosted_event_type = details.boosted_event_type;
      }
    }
    if (details.column_id != null) result.moved_column_id = details.column_id;
    if (details.previous_column_id != null) result.moved_previous_column_id = details.previous_column_id;
  }
  return result;
}

function summarizeInboxPage(page: {
  items: Array<{ addressing_id: number; reason: string; event: FeedEventRow }>;
  position: string;
  next?: string;
}): Record<string, unknown> {
  const result: Record<string, unknown> = {
    item_count: page.items.length,
    position: page.position,
    has_next: typeof page.next === "string" && page.next.length > 0,
  };
  const first = page.items[0];
  const last = page.items[page.items.length - 1];
  if (!first || !last) return result;
  result.first_addressing_id = first.addressing_id;
  result.first_reason = first.reason;
  result.first_event_id = first.event.id;
  result.first_event_type = first.event.event_type;
  result.last_addressing_id = last.addressing_id;
  result.last_reason = last.reason;
  return result;
}

/** Exposes representative decoded template-library fields as portable scalars. */
function summarizeTemplateLibraryTodolists(library: {
  bucket: { id: number };
  todoset: { id: number };
  todolists: Array<{ id: number }>;
}): Record<string, unknown> {
  return {
    bucket_id: library.bucket.id,
    todoset_id: library.todoset.id,
    first_todolist_id: library.todolists[0]?.id,
  };
}

function summarizeTemplateLibraryCardTables(library: {
  bucket: { id: number };
  kanban_boardset: { id: number } | null;
  card_tables: Array<{ id: number }>;
}): Record<string, unknown> {
  return {
    bucket_id: library.bucket.id,
    has_kanban_boardset: library.kanban_boardset != null,
    ...(library.kanban_boardset
      ? { kanban_boardset_id: library.kanban_boardset.id }
      : {}),
    card_tables_count: library.card_tables.length,
    first_card_table_id: library.card_tables[0]?.id,
  };
}

function summarizeCardTable(cardTable: {
  id: number;
  title: string;
  parent?: { id: number } | null;
  position?: number | null;
  lists?: Array<unknown> | null;
}): Record<string, unknown> {
  return {
    id: cardTable.id,
    title: cardTable.title,
    lists_count: cardTable.lists?.length ?? 0,
    ...(cardTable.parent ? { parent_id: cardTable.parent.id } : {}),
    ...(cardTable.position != null ? { position: cardTable.position } : {}),
  };
}

function summarizeTemplateLibraryCopy(copy: {
  id: number;
  status: string;
  destination_todolist?: { id: number };
  destination_card_table?: { id: number };
}): Record<string, unknown> {
  return {
    id: copy.id,
    status: copy.status,
    ...(copy.destination_todolist
      ? { destination_todolist_id: copy.destination_todolist.id }
      : {}),
    ...(copy.destination_card_table
      ? { destination_card_table_id: copy.destination_card_table.id }
      : {}),
  };
}

function summarizeTemplatification(templatification: {
  id: number;
  status: string;
  destination_todolist?: { id: number };
  destination_card_table?: { id: number };
}): Record<string, unknown> {
  return {
    id: templatification.id,
    status: templatification.status,
    ...(templatification.destination_todolist
      ? { destination_todolist_id: templatification.destination_todolist.id }
      : {}),
    ...(templatification.destination_card_table
      ? {
          destination_card_table_id:
            templatification.destination_card_table.id,
        }
      : {}),
  };
}

function summarizeTodolist(todolist: {
  id: number;
  title: string;
}): Record<string, unknown> {
  return { id: todolist.id, title: todolist.title };
}

/**
 * Flattens an accumulated project list into top-level scalars.
 *
 * Flat and scalar because that is the only path form every runner can resolve:
 * TypeScript and Go read a responseBody path as a top-level key with no dot
 * splitting, and the Swift and Kotlin navigators descend through objects only,
 * so neither a dotted path nor an array index is portable.
 *
 * It exists so a fixture can prove the items of a followed page were
 * ACCUMULATED, not merely fetched. requestCount only sees that the second
 * request happened, and meta.totalCount is the X-Total-Count header rather than
 * the item count, so an SDK that fetched page 2 and discarded its body
 * satisfies both.
 */
function summarizeProjects(
  projects: Awaited<ReturnType<BasecampClient["projects"]["list"]>>,
): Record<string, unknown> {
  return {
    project_count: projects.length,
    first_project_id: projects.length > 0 ? projects[0]!.id : 0,
    last_project_id: projects.length > 0 ? projects[projects.length - 1]!.id : 0,
  };
}
/**
 * GET /circles.json returns an ARRAY, which a responseBody path cannot index.
 * Flatten it to scalars the way summarizeProjects does; the ids and the first
 * room_url show the array was decoded in the order served.
 */
function summarizePings(
  pings: Awaited<ReturnType<BasecampClient["pings"]["list"]>>,
): Record<string, unknown> {
  return {
    ping_count: pings.length,
    first_ping_id: pings.length > 0 ? pings[0]!.id : 0,
    last_ping_id: pings.length > 0 ? pings[pings.length - 1]!.id : 0,
    first_ping_room_url: pings.length > 0 ? pings[0]!.room_url : "",
  };
}
/**
 * GET /uploads/{id}/versions.json returns an ARRAY, and a responseBody path
 * resolves as a top-level key only. Flatten to the same shape summarizeUpcoming
 * uses so the fixture's assertions stay portable across all six runners.
 */
function summarizeUploadVersions(
  versions: Awaited<ReturnType<BasecampClient["uploads"]["listVersions"]>>,
): Record<string, unknown> {
  const summary: Record<string, unknown> = {
    versions_count: versions.length,
    current_count: versions.filter((v) => v.upload?.current).length,
  };
  if (versions.length > 0) {
    const first = versions[0];
    summary.first_action = first.action;
    summary.first_filename = first.upload?.filename;
    summary.first_content_type = first.upload?.content_type;
    summary.first_byte_size = first.upload?.byte_size;
    summary.first_current = first.upload?.current;

    const last = versions[versions.length - 1];
    summary.last_action = last.action;
    // A version whose recordable no longer resolves omits the upload object
    // entirely — the optionality UploadVersion.upload declares.
    summary.last_has_upload = last.upload !== undefined && last.upload !== null;
  }
  return summary;
}

/**
 * Flattens a search result list into top-level scalars, one group per branch of
 * BC3's polymorphic search projection.
 *
 * Flat and scalar for the reason summarizeProjects gives. Boolean for a second
 * reason: the response is an ARRAY and no assertion type expresses absence
 * inside one — there is headerAbsent and requestBodyAbsent, but no
 * responseBodyAbsent — and the file-attachment branch is recognized precisely
 * BY the absence of the five envelope keys. Encoding that as a boolean is the
 * established idiom (last_has_upload).
 *
 * Each hit is selected by predicate rather than by index, so a fixture can
 * present one branch alone and still assert the others report honestly.
 */
function summarizeSearch(
  results: Awaited<ReturnType<BasecampClient["search"]["search"]>>,
): Record<string, unknown> {
  const nonNull = (v: unknown): boolean => v !== undefined && v !== null;
  const generic = results.find((r) => nonNull(r.type));
  const attachment = results.find((r) => !nonNull(r.type));
  const uploadLine = results.find((r) => r.type === "Chat::Lines::Upload");
  const needle = results.find((r) => r.type === "Gauge::Needle");
  const kanban = results.find((r) => r.type === "Kanban::Column");

  const uploadAttachment = uploadLine?.attachments?.[0];
  const needleAttachment = needle?.attachments?.[0];

  return {
    result_count: results.length,
    bubble_up_url_count: results.filter((r) => nonNull(r.bubble_up_url)).length,

    // The generic recording envelope — the control group.
    generic_type: generic?.type ?? "",
    generic_has_id: nonNull(generic?.id),
    generic_has_title: nonNull(generic?.title),
    generic_has_type: nonNull(generic?.type),
    generic_has_url: nonNull(generic?.url),
    generic_has_app_url: nonNull(generic?.app_url),

    // The file-attachment branch: searches/_attachment.json.jbuilder writes its
    // own projection, so the absence of a type IS the discriminator.
    attachment_has_id: nonNull(attachment?.id),
    attachment_has_title: nonNull(attachment?.title),
    attachment_has_type: nonNull(attachment?.type),
    attachment_has_url: nonNull(attachment?.url),
    attachment_has_app_url: nonNull(attachment?.app_url),
    attachment_has_content: nonNull(attachment?.content),
    attachment_has_description: nonNull(attachment?.description),
    attachment_filename: attachment?.filename ?? "",
    attachment_content_type: attachment?.content_type ?? "",
    attachment_byte_size: attachment?.byte_size ?? 0,
    attachment_previewable: attachment?.previewable ?? false,
    attachment_width: attachment?.width ?? 0,
    attachment_height: attachment?.height ?? 0,

    // The chat upload line: a bespoke six-key attachments aggregate carrying
    // title/url and NONE of the rich-text id/sgid/preview keys.
    upload_line_type: uploadLine?.type ?? "",
    upload_boosts_count: uploadLine?.boosts_count ?? 0,
    upload_attachment_filename: uploadAttachment?.filename ?? "",
    upload_attachment_has_title: nonNull(uploadAttachment?.title),
    upload_attachment_has_id: nonNull(uploadAttachment?.id),
    upload_attachment_has_sgid: nonNull(uploadAttachment?.sgid),

    // The gauge needle: the same attachments key carrying the OTHER variant —
    // the rich-text one, with id and sgid populated.
    needle_type: needle?.type ?? "",
    needle_color: needle?.color ?? "",
    needle_position: needle?.position ?? 0,
    needle_comments_count: needle?.comments_count ?? 0,
    needle_comment_count: needle?.comment_count ?? 0,
    needle_boosts_count: needle?.boosts_count ?? 0,
    needle_attachment_has_id: nonNull(needleAttachment?.id),
    needle_attachment_has_sgid: nonNull(needleAttachment?.sgid),
    needle_attachment_width: needleAttachment?.width ?? 0,

    // The kanban list: list-partial keys over the envelope, on_hold nested, and
    // a color emitted unconditionally with a null value.
    kanban_type: kanban?.type ?? "",
    kanban_position: kanban?.position ?? 0,
    kanban_cards_count: kanban?.cards_count ?? 0,
    kanban_comment_count: kanban?.comment_count ?? 0,
    kanban_subscriber_count: kanban?.subscribers?.length ?? 0,
    kanban_has_color: nonNull(kanban?.color),
    kanban_has_on_hold: nonNull(kanban?.on_hold),
    kanban_on_hold_cards_count: kanban?.on_hold?.cards_count ?? 0,
  };
}

/**
 * Drives a page-read case: the first call takes the case's literal
 * `continuation` (if any), then `followNext` more calls each take the previous
 * page's `next`, through its string form — a JSON round trip, as a caller
 * persisting it would. Stops early on a page with no next. Returns the last.
 */
async function readPageChain<R>(
  tc: TestCase,
  read: (continuation: string | undefined, first: boolean) => Promise<R>,
  pageOf: (result: R) => Page<unknown> = (result) => result as unknown as Page<unknown>,
): Promise<R> {
  const origin = new URL(tc.configOverrides?.baseUrl ?? `http://localhost:9876/${TEST_ACCOUNT_ID}`).origin;
  // A case's literal continuation names the mock server as {origin}.
  const first = tc.continuation?.startsWith("{origin}")
    ? origin + tc.continuation.slice("{origin}".length)
    : tc.continuation;
  let result = await read(first, true);
  for (let i = 0; i < (tc.followNext ?? 0); i++) {
    const next = pageOf(result).next;
    if (next === null) break;
    const stored = JSON.parse(JSON.stringify(next)) as string;
    result = await read(stored, false);
  }
  return result;
}

/**
 * A page-read case's `configOverrides.page`, when positive: it pins the FIRST
 * call only (later calls follow `next`, whose own query carries the page).
 */
function positivePage(tc: TestCase): number | undefined {
  const page = tc.configOverrides?.page;
  return typeof page === "number" && page > 0 ? page : undefined;
}

/**
 * The responseMeta keys a page-read case asserts. `next` has the mock
 * server's origin written as `{origin}`, so fixtures need not know the port.
 */
function pageReadMeta(tc: TestCase, page: Page<unknown>): Record<string, unknown> {
  const origin = new URL(tc.configOverrides?.baseUrl ?? `http://localhost:9876/${TEST_ACCOUNT_ID}`).origin;
  const next = page.next !== null && page.next.startsWith(origin)
    ? `{origin}${page.next.slice(origin.length)}`
    : page.next;
  return {
    itemCount: page.items.length,
    hasNext: page.hasNext,
    next,
    totalCount: page.totalCount,
  };
}

/**
 * Executes the appropriate SDK method for the given operation name.
 * Returns { error?, httpStatus? } so assertions can inspect outcomes.
 *
 * For request body fields: always provides non-empty values to bypass
 * client-side validation (e.g., name="", content=""). The mock server
 * returns whatever status code the test specifies regardless.
 */
async function executeOperation(
  client: BasecampClient,
  tc: TestCase,
): Promise<{ error?: BasecampError | Error; httpStatus?: number; meta?: Record<string, unknown>; result?: unknown }> {
  const params = tc.pathParams ?? {};
  const body = tc.requestBody ?? {};
  // A link sibling's link, every {origin} replaced by the active API origin
  // (the same origin installMockHandlers serves) wherever it sits: a case that
  // puts whitespace before it must still test the whitespace, not a link left
  // holding the placeholder. Resolved only when a case carries one:
  // schema.json requires it on, and only on, a ByLink operation.
  const link = (): string => {
    if (tc.link === undefined) {
      throw new Error(`[${tc.name}] ${tc.operation} needs a link`);
    }
    const baseUrl = tc.configOverrides?.baseUrl ?? `http://localhost:9876/${TEST_ACCOUNT_ID}`;
    const origin = new URL(baseUrl).origin;
    return tc.link
      .replaceAll("{origin}", () => origin)
      .replaceAll("{{foreignOrigin}}", () => foreignOriginFor(origin));
  };

  try {
    switch (tc.operation) {
      case "ListProjects": {
        const maxItems = tc.configOverrides?.maxItems;
        // Every page the fixture names is forwarded, 0 and negatives too: the
        // SDK, not the runner, must leave a non-positive page off the walk's
        // first request (SPEC §8).
        const page = tc.configOverrides?.page;
        const projects = await client.projects.list(
          maxItems || page !== undefined
            ? { ...(maxItems ? { maxItems } : {}), ...(page !== undefined ? { page } : {}) }
            : undefined,
          requestOptionsOf(tc),
        );
        return {
          meta: {
            totalCount: projects.meta?.totalCount ?? 0,
            truncated: projects.meta?.truncated ?? false,
          },
          result: summarizeProjects(projects),
        };
      }

      case "ListProjectsPage": {
        const firstPage = positivePage(tc);
        const page = await readPageChain(tc, (continuation, first) =>
          client.projects.listPage({
            ...(continuation === undefined ? {} : { continuation }),
            ...(first && firstPage !== undefined ? { page: firstPage } : {}),
          }),
        );
        return { meta: pageReadMeta(tc, page) };
      }

      // q comes from the case's queryParams when it names one, else absent:
      // given a continuation, a page read needs no q (the continuation carries
      // it); with neither, the SDK raises a usage error before any request.
      case "SearchPage": {
        const q = tc.queryParams?.q;
        const firstPage = positivePage(tc);
        const page = await readPageChain(tc, (continuation, first) =>
          client.search.searchPage({
            // Only the first call takes q: a followed continuation carries it.
            ...(first && q !== undefined ? { q: String(q) } : {}),
            ...(continuation === undefined ? {} : { continuation }),
            ...(first && firstPage !== undefined ? { page: firstPage } : {}),
          }),
        );
        return { meta: pageReadMeta(tc, page) };
      }

      case "GetPersonProgressPage": {
        const personId = Number(params.personId);
        const firstPage = positivePage(tc);
        const result = await readPageChain(
          tc,
          (continuation, first) =>
            client.reports.personProgressPage(personId, {
              ...(continuation === undefined ? {} : { continuation }),
              ...(first && firstPage !== undefined ? { page: firstPage } : {}),
            }),
          (r) => r.events,
        );
        return { meta: { ...pageReadMeta(tc, result.events), personId: result.person.id } };
      }

      case "Search": {
        const results = await client.search.search(SEARCH_QUERY);
        return { result: summarizeSearch(results) };
      }

      case "GetProject": {
        const project = await client.projects.get(Number(params.projectId), requestOptionsOf(tc));
        return { result: project };
      }

      case "ListRecentProjects": {
        const recentProjects = await client.projects.listRecentProjects();
        return { result: summarizeProjects(recentProjects) };
      }

      case "JoinProject":
        await client.projects.joinProject(Number(params.projectId));
        break;

      case "RecordProjectVisit":
        await client.projects.recordProjectVisit(Number(params.projectId));
        break;

      case "ListPings": {
        const pings = await client.pings.list();
        return { result: summarizePings(pings) };
      }

      case "CreatePing": {
        const ping = await client.pings.create({
          userIds: body.user_ids as number[],
          ...(body.new_group !== undefined
            ? { newGroup: body.new_group as boolean }
            : {}),
        });
        return { result: ping };
      }

      case "CreateEmbed": {
        const embed = await client.embeds.create({ url: body.url as string });
        return { result: embed };
      }

      case "ListHillChartVersions":
        await client.hillCharts.listVersions(Number(params.todosetId));
        break;

      case "CreateHillChartVersion": {
        const version = await client.hillCharts.createVersion(Number(params.todosetId), {
          ...(body.description !== undefined ? { description: String(body.description) } : {}),
          ...(body.dots !== undefined
            ? { dots: body.dots as { id: number; position: number }[] }
            : {}),
          ...(body.subscriptions !== undefined
            ? { subscriptions: body.subscriptions as number[] }
            : {}),
        });
        return { result: version };
      }

      case "GetHillChartVersion": {
        const version = await client.hillCharts.getVersion(Number(params.todosetId), Number(params.versionId));
        return { result: version };
      }

      case "ListDoors": {
        const doors = await client.doors.list(Number(params.bucketId));
        return { result: doors };
      }

      case "GetDoor": {
        const door = await client.doors.get(Number(params.doorId));
        return { result: door };
      }

      case "CreateDoor": {
        const door = await client.doors.create(Number(params.bucketId), {
          door: body.door as { service: string; url: string; title?: string; description?: string },
          ...(body.visible_to_clients !== undefined
            ? { visibleToClients: body.visible_to_clients as boolean }
            : {}),
        });
        return { result: door };
      }

      case "UpdateDoor": {
        const door = await client.doors.update(Number(params.doorId), {
          ...(body.door !== undefined
            ? { door: body.door as { service?: string; url?: string; title?: string; description?: string } }
            : {}),
          ...(body.visible_to_clients !== undefined
            ? { visibleToClients: body.visible_to_clients as boolean }
            : {}),
        });
        return { result: door };
      }

      case "DeleteDoor":
        await client.doors.delete(Number(params.doorId));
        break;

      case "GetRecording": {
        const recording = await client.recordings.get(Number(params.recordingId));
        return { result: recording };
      }

      case "GetEmbed": {
        const embed = await client.embeds.get(String(params.sgid));
        return { result: embed };
      }

      case "GetTemplateLibraryTodolists": {
        const library = await client.templates.getLibraryTodolists();
        return { result: summarizeTemplateLibraryTodolists(library) };
      }

      case "GetTemplateLibraryCardTables": {
        const library = await client.templates.getLibraryCardTables();
        return { result: summarizeTemplateLibraryCardTables(library) };
      }

      case "CreateTemplateLibraryCardTable": {
        const cardTable = await client.templates.createLibraryCardTable({
          name: String(body.name),
        });
        return { result: summarizeCardTable(cardTable) };
      }

      case "CreateTemplateLibraryTodolist": {
        const todolist = await client.templates.createLibraryTodolist({
          name: String(body.name),
          description:
            typeof body.description === "string" ? body.description : undefined,
        });
        return { result: summarizeTodolist(todolist) };
      }

      case "CreateTemplatification": {
        const templatification = await client.templates.createTemplatification(
          Number(params.bucketId),
          Number(params.recordingId),
          {
            templateName:
              typeof body.template_name === "string"
                ? body.template_name
                : undefined,
            copyComments:
              typeof body.copy_comments === "boolean"
                ? body.copy_comments
                : undefined,
            copyAssignments:
              typeof body.copy_assignments === "boolean"
                ? body.copy_assignments
                : undefined,
            moveCardsToTriage:
              typeof body.move_cards_to_triage === "boolean"
                ? body.move_cards_to_triage
                : undefined,
          },
        );
        return { result: summarizeTemplatification(templatification) };
      }

      case "GetTemplatification": {
        const templatification = await client.templates.getTemplatification(
          Number(params.bucketId),
          Number(params.recordingId),
          Number(params.templatificationId),
        );
        return { result: summarizeTemplatification(templatification) };
      }

      case "CreateTemplateLibraryCopy": {
        const libraryCopy = await client.templates.createLibraryCopy({
          templateRecordingId: Number(body.template_recording_id),
          destinationParentId:
            body.destination_parent_id === undefined
              ? undefined
              : Number(body.destination_parent_id),
          destinationProjectId:
            body.destination_project_id === undefined
              ? undefined
              : Number(body.destination_project_id),
          addingPeopleConfirmed:
            typeof body.adding_people_confirmed === "boolean"
              ? body.adding_people_confirmed
              : undefined,
        });
        return { result: summarizeTemplateLibraryCopy(libraryCopy) };
      }

      case "CreateProjectFromTemplate": {
        const construction = await client.templates.createProject(Number(params.templateId), {
          project: {
            name: String(body.name),
            description: typeof body.description === "string" ? body.description : undefined,
            start_date: typeof body.start_date === "string" ? body.start_date : undefined,
          },
        });
        return { result: { id: construction.id, status: construction.status } };
      }

      case "GetTemplateLibraryCopy": {
        const libraryCopy = await client.templates.getLibraryCopy(Number(params.copyId));
        return { result: summarizeTemplateLibraryCopy(libraryCopy) };
      }

      case "PollEvents": {
        const page = await client.eventFeed.pollEvents({ since: "now" });
        return { result: summarizeEventFeedPage(page) };
      }

      case "PollInbox": {
        const page = await client.eventFeed.pollInbox({ since: "now" });
        return { result: summarizeInboxPage(page) };
      }

      case "CreateStreamTicket": {
        const ticket = await client.eventFeed.createStreamTicket();
        return { result: { ticket: ticket.ticket, expires_in: ticket.expires_in, url: ticket.url } };
      }

      case "CreateProject":
        // Always send a non-empty name to bypass client-side validation.
        // The mock server controls what status/body is returned.
        await client.projects.create({
          name: String(body.name || "Conformance Test"),
        }, requestOptionsOf(tc));
        break;

      case "UpdateProject":
        await client.projects.update(Number(params.projectId), {
          name: String(body.name || "Conformance Test"),
        }, requestOptionsOf(tc));
        break;

      case "TrashProject":
        await client.projects.trash(Number(params.projectId), requestOptionsOf(tc));
        break;

      case "ListTodos": {
        const todos = await client.todos.list(Number(params.todolistId));
        return {
          meta: {
            totalCount: todos.meta?.totalCount ?? 0,
            truncated: todos.meta?.truncated ?? false,
          },
        };
      }

      case "GetTodo":
        await client.todos.get(Number(params.todoId));
        break;

      case "CreateTodo":
        // Always send non-empty content to bypass client-side validation.
        await client.todos.create(Number(params.todolistId), {
          content: String(body.content || "Conformance Test"),
          dueOn: body.due_on ? String(body.due_on) : undefined,
        }, requestOptionsOf(tc));
        break;

      case "ListTodosetTodos":
        await client.todos.listTodosetTodos(Number(params.bucketId), Number(params.todosetId));
        break;

      case "CreateTodosetTodo":
        await client.todos.createTodosetTodo(Number(params.bucketId), Number(params.todosetId), {
          content: String(body.content || "Conformance Test"),
        });
        break;

      case "CompleteTodo":
        await client.todos.complete(Number(params.todoId), requestOptionsOf(tc));
        break;

      case "Subscribe":
        await client.subscriptions.subscribe(Number(params.recordingId));
        break;

      case "ListMyBookmarks":
        await client.bookmarks.listMyBookmarks();
        break;

      case "ListMyAssignmentsByProject":
        await client.myAssignments.listMyAssignmentsByProject();
        break;

      case "ListMyAssigningsByProject":
        await client.myAssignments.listMyAssigningsByProject();
        break;

      case "ListMyOverdueAssignings":
        await client.myAssignments.listMyOverdueAssignings();
        break;

      case "ListMyCompletedAssignings":
        await client.myAssignments.listMyCompletedAssignings();
        break;

      case "ListMyCompletedAssignments":
        await client.myAssignments.listMyCompletedAssignments();
        break;

      // By-project lists page by an opaque cursor, so there is no first page to pin.
      case "ListMyAssignmentsByProjectPage": {
        const page = await readPageChain(tc, (continuation) =>
          client.myAssignments.listMyAssignmentsByProjectPage(continuation === undefined ? {} : { continuation }),
        );
        return { meta: pageReadMeta(tc, page) };
      }

      case "ListMyDrafts":
        await client.drafts.listMyDrafts();
        break;

      case "GetMyNote":
        await client.myNotes.getMyNote();
        break;

      case "PrioritizeAssignment":
        await client.myAssignments.prioritizeAssignment({ id: Number(body.id) });
        break;

      case "DeprioritizeAssignment":
        await client.myAssignments.deprioritizeAssignment(Number(params.recordingId));
        break;

      case "ReorderUpNext":
        await client.myAssignments.reorderUpNext({
          sourceId: Number(body.source_id),
          position: Number(body.position),
        });
        break;

      case "GetCalendar":
        await client.calendars.getCalendar(Number(params.calendarId));
        break;

      case "UpdateBoost":
        await client.boosts.update(Number(params.boostId), { content: body.content as string });
        break;

      case "UpdateCalendar":
        await client.calendars.updateCalendar(Number(params.calendarId), {
          calendar: body.calendar as { color: string },
        });
        break;

      case "UpdateMyNote":
        await client.myNotes.updateMyNote({ note: body.note as { content: string } });
        break;

      case "UpdateProjectClientAccess": {
        const result = await client.people.updateProjectClientAccess(Number(params.projectId), {
          grant: body.grant as number[] | undefined,
          revoke: body.revoke as number[] | undefined,
          create: body.create as { email_address: string; name?: string; title?: string; company_name?: string }[] | undefined,
        });
        return { result };
      }

      case "EnableProjectClients": {
        const result = await client.people.enableProjectClients(Number(params.projectId));
        return { result };
      }

      case "DisableProjectClients": {
        const result = await client.people.disableProjectClients(Number(params.projectId));
        return { result };
      }

      case "GetBookmark":
        await client.bookmarks.getBookmark(Number(params.recordingId));
        break;

      case "CreateBookmark":
        await client.bookmarks.createBookmark(Number(params.recordingId));
        break;

      case "DeleteBookmark":
        await client.bookmarks.deleteBookmark(Number(params.recordingId));
        break;

      case "GetBubbleUp":
        await client.bubbleUps.getBubbleUp(Number(params.recordingId));
        break;

      case "CreateBubbleUp":
        await client.bubbleUps.createBubbleUp(Number(params.recordingId), {
          at: body.at as string | undefined,
        });
        break;

      case "DeleteBubbleUp":
        await client.bubbleUps.deleteBubbleUp(Number(params.recordingId));
        break;

      case "SpotlightRecording":
        await client.recordings.spotlight(Number(params.recordingId));
        break;

      case "UnspotlightRecording":
        await client.recordings.unspotlight(Number(params.recordingId));
        break;

      case "ListFolders":
        await client.folders.listFolders();
        break;

      case "GetFolder":
        await client.folders.getFolder(Number(params.folderId));
        break;

      case "CreateFolder":
        await client.folders.createFolder({
          name: body.name as string | undefined,
          projectIds: body.project_ids as number[] | undefined,
        });
        break;

      case "UpdateFolder":
        await client.folders.updateFolder(Number(params.folderId), { name: body.name as string });
        break;

      case "DeleteFolder":
        await client.folders.deleteFolder(Number(params.folderId));
        break;

      case "UpdateTodo":
        // Synthetic scenario key: the update composite, one PUT of the
        // fixture-present keys.
        return { result: await client.todos.update(Number(params.todoId), mapTodoWireFields(body), requestOptionsOf(tc)) };

      case "UpdateTodolist":
        // Synthetic scenario key: the update composite, one PUT of the
        // fixture-present keys. Variant-agnostic — the same call covers a list
        // and a group.
        return { result: await client.todolists.update(Number(params.id), mapTodolistWireFields(body), requestOptionsOf(tc)) };

      // `url`, `highlighted` and `status` are the three #641 members. The write
      // spelling is `url`; `join_url` is read-only and BC3 drops it from a
      // write body without complaining.
      case "CreateScheduleEntry":
        await client.schedules.createEntry(
          Number(params.scheduleId),
          mapScheduleEntryCreateFields(body),
        );
        break;

      case "ReplaceScheduleEntry":
        // Verbatim sparse PUT — no GET. Presence-bearing: only the keys the
        // fixture carries reach the wire, so an unaddressed `url` stays absent
        // (BC3 preserves it) while an explicit `""` is sent (BC3 clears it).
        // starts_at/ends_at are required, so fixtures always carry them.
        await client.schedules.replaceEntry(
          Number(params.entryId),
          mapScheduleEntryWireFields(body) as { startsAt: string; endsAt: string },
        );
        break;

      case "UpdateScheduleEntry":
        // Synthetic scenario key: the update composite, one PUT of the
        // fixture-present keys.
        return {
          result: await client.schedules.updateEntry(
            Number(params.entryId),
            mapScheduleEntryWireFields(body),
            requestOptionsOf(tc),
          ),
        };

      case "EditScheduleEntry":
        // Synthetic scenario key: the edit composite, assigning each
        // fixture-present key onto the mapped ScheduleEntryFields member.
        // Assignment is what sends a field, so a key the fixture omits never
        // reaches the wire, and a key it carries is sent even when the
        // assigned value equals what the GET returned.
        return {
          result: await client.schedules.editEntry(Number(params.entryId), (e) => {
            const mapped = mapScheduleEntryWireFields(body);
            for (const [key, value] of Object.entries(mapped)) {
              (e as unknown as Record<string, unknown>)[key] = value;
            }
          }, requestOptionsOf(tc)),
        };

      case "UpdateCard":
        // The cards update composite: one PUT of the fixture-present keys.
        await client.cards.update(Number(params.cardId), {
          ...(body.title !== undefined ? { title: String(body.title) } : {}),
          ...(body.content !== undefined ? { content: String(body.content) } : {}),
          ...(body.due_on !== undefined
            ? { dueOn: body.due_on === "" ? null : String(body.due_on) }
            : {}),
          ...(body.assignee_ids !== undefined
            ? { assigneeIds: body.assignee_ids as number[] }
            : {}),
          ...(body.notify !== undefined ? { notify: Boolean(body.notify) } : {}),
        });
        break;

      case "UpdateCardVerbatim":
        // Raw single PUT, no read-before-write.
        await client.cards.updateVerbatim(Number(params.cardId), {
          ...(body.title !== undefined ? { title: String(body.title) } : {}),
          ...(body.content !== undefined ? { content: String(body.content) } : {}),
          ...(body.due_on !== undefined ? { dueOn: String(body.due_on) } : {}),
          ...(body.assignee_ids !== undefined
            ? { assigneeIds: body.assignee_ids as number[] }
            : {}),
          ...(body.notify !== undefined ? { notify: Boolean(body.notify) } : {}),
        });
        break;

      case "CreateCard":
        await client.cards.create(Number(params.columnId), {
          title: String(body.title),
          ...(body.content !== undefined ? { content: String(body.content) } : {}),
          ...(body.due_on !== undefined ? { dueOn: String(body.due_on) } : {}),
          ...(body.assignee_ids !== undefined
            ? { assigneeIds: body.assignee_ids as number[] }
            : {}),
          ...(body.notify !== undefined ? { notify: Boolean(body.notify) } : {}),
        });
        break;

      case "EditTodo":
        // Synthetic scenario key: the edit composite, assigning each
        // fixture-present key onto the mapped TodoFields member. A `{}`
        // requestBody assigns nothing, so no PUT goes out.
        return {
          result: await client.todos.edit(Number(params.todoId), (t) => {
            const mapped = mapTodoWireFields(body);
            for (const [key, value] of Object.entries(mapped)) {
              (t as unknown as Record<string, unknown>)[key] = value;
            }
          }, requestOptionsOf(tc)),
        };

      case "EditTodoInPlace":
        // Synthetic scenario key: the edit composite, appending each
        // fixture id to the seeded assignee list in place, never assigning it.
        return {
          result: await client.todos.edit(Number(params.todoId), (t) => {
            t.assigneeIds.push(...((body.assignee_ids as number[] | undefined) ?? []));
          }, requestOptionsOf(tc)),
        };

      case "EditTodolist":
        // Synthetic scenario key: the edit composite, assigning each
        // fixture-present key onto the mapped TodolistFields member.
        return {
          result: await client.todolists.edit(Number(params.id), (t) => {
            const mapped = mapTodolistWireFields(body);
            for (const [key, value] of Object.entries(mapped)) {
              (t as unknown as Record<string, unknown>)[key] = value;
            }
          }, requestOptionsOf(tc)),
        };

      case "ReplaceTodo":
        // Verbatim sparse PUT — no GET. Fixtures always include content.
        await client.todos.replace(
          Number(params.todoId),
          mapTodoWireFields(body) as { content: string },
        );
        break;

      case "ReplaceTodolist":
        // Verbatim sparse PUT — no GET. name is required server-side, so
        // fixtures always include it.
        await client.todolists.replace(
          Number(params.id),
          mapTodolistWireFields(body) as { name: string },
        );
        break;

      case "GetTodolistOrGroup": {
        // Read-only, so mapTodolistWireFields (a requestBody mapper) does not
        // apply. One flat Todolist for a to-do list and a group alike since
        // #544; the decoded value is the case result so the responseBody
        // assertions read it rather than the raw wire body.
        const todolist = await client.todolists.get(Number(params.id));
        return { result: todolist };
      }

      case "UpdateDocument":
        // Synthetic scenario key: the update composite, one PUT of the
        // fixture-present keys.
        return {
          result: await client.documents.update(Number(params.documentId), {
            ...(body.title !== undefined ? { title: String(body.title) } : {}),
            ...(body.content !== undefined ? { content: String(body.content) } : {}),
            ...(body.content_version !== undefined ? { contentVersion: String(body.content_version) } : {}),
          }, requestOptionsOf(tc)),
        };

      case "UpdateMessage":
        return {
          result: await client.messages.update(Number(params.messageId), {
            ...(body.subject !== undefined ? { subject: String(body.subject) } : {}),
            ...(body.content !== undefined ? { content: String(body.content) } : {}),
            ...(body.category_id !== undefined
              ? { categoryId: body.category_id === "" ? "" as const : Number(body.category_id) }
              : {}),
            ...(body.content_version !== undefined ? { contentVersion: String(body.content_version) } : {}),
          }),
        };

      case "EditDocument":
        // Synthetic scenario key: the edit composite, assigning each
        // fixture-present key onto the DocumentFields member.
        return {
          result: await client.documents.edit(Number(params.documentId), (d) => {
            if (body.title !== undefined) d.title = String(body.title);
            if (body.content !== undefined) d.content = String(body.content);
          }, requestOptionsOf(tc)),
        };

      case "UpdateCloudFile":
        // Only the fixture's keys are passed, and the generated update sends
        // only what is set.
        await client.cloudFiles.updateCloudFile(Number(params.cloudFileId), {
          url: String(body.url),
          service: String(body.service),
          ...(body.title !== undefined ? { title: String(body.title) } : {}),
          ...(body.description !== undefined ? { description: String(body.description) } : {}),
        });
        break;

      case "UpdateGoogleDocument":
        await client.googleDocuments.updateGoogleDocument(Number(params.googleDocumentId), {
          url: String(body.url),
          documentType: String(body.document_type),
          ...(body.title !== undefined ? { title: String(body.title) } : {}),
          ...(body.description !== undefined ? { description: String(body.description) } : {}),
        });
        break;

      case "ReplaceDocument":
        // Verbatim sparse PUT — no GET. Neither field is required server-side,
        // so an omitted one stays omitted and the server clears it.
        await client.documents.replace(Number(params.documentId), {
          ...(body.title !== undefined ? { title: String(body.title) } : {}),
          ...(body.content !== undefined ? { content: String(body.content) } : {}),
          ...(body.content_version !== undefined ? { contentVersion: String(body.content_version) } : {}),
        });
        break;

      case "GetTimesheetEntry":
        await client.timesheets.get(Number(params.entryId));
        break;

      case "DestroyTimesheetEntry":
        await client.timesheets.destroy(Number(params.entryId));
        break;

      case "UpdateTimesheetEntry":
        await client.timesheets.update(Number(params.entryId), {
          hours: body.hours ? String(body.hours) : undefined,
        });
        break;

      case "GetProjectTimesheet":
        await client.timesheets.forProject(Number(params.projectId));
        break;

      case "ListWebhooks":
        await client.webhooks.list(Number(params.bucketId));
        break;

      case "CreateWebhook":
        await client.webhooks.create(Number(params.bucketId), {
          payloadUrl: String(body.payload_url || "https://example.com/hook"),
          types: Array.isArray(body.types) ? body.types.map(String) : [],
        });
        break;

      case "GetProjectTimeline":
        await client.timeline.projectTimeline(Number(params.projectId));
        break;

      case "GetProgressReport":
        await client.reports.progress(tc.queryParams as { date?: string; since?: string; until?: string } | undefined);
        break;

      case "GetPersonProgress":
        await client.reports.personProgress(Number(params.personId));
        break;

      // The window is fixed here rather than read from the case, which predates
      // the requestQueryParam assertion. Both bounds are required, so the call
      // cannot be made without them. The flat
      // summary keeps the responseBody assertions portable — TypeScript, like
      // Go, resolves a responseBody path as a top-level key only.
      case "GetUpcomingSchedule": {
        const envelope = await client.reports.upcoming(UPCOMING_WINDOW_START, UPCOMING_WINDOW_END);
        return { result: summarizeUpcoming(envelope) };
      }

      case "GetEverythingMessages":
        await client.everything.everythingMessages();
        break;

      case "GetEverythingComments":
        await client.everything.everythingComments();
        break;

      case "GetEverythingCheckins":
        await client.everything.everythingCheckins();
        break;

      case "GetEverythingForwards":
        await client.everything.everythingForwards();
        break;

      case "GetEverythingFiles":
        await client.everything.everythingFiles();
        break;

      case "GetEverythingOverdueTodos":
        await client.everything.everythingOverdueTodos();
        break;

      case "GetEverythingOverdueCards":
        await client.everything.everythingOverdueCards();
        break;

      case "GetEverythingOpenTodos":
        await client.everything.everythingOpenTodos();
        break;

      case "GetEverythingCompletedTodos":
        await client.everything.everythingCompletedTodos();
        break;

      case "GetEverythingUnassignedTodos":
        await client.everything.everythingUnassignedTodos();
        break;

      case "GetEverythingNoDueDateTodos":
        await client.everything.everythingNoDueDateTodos();
        break;

      case "GetEverythingOpenCards":
        await client.everything.everythingOpenCards();
        break;

      case "GetEverythingCompletedCards":
        await client.everything.everythingCompletedCards();
        break;

      case "GetEverythingUnassignedCards":
        await client.everything.everythingUnassignedCards();
        break;

      case "GetEverythingNoDueDateCards":
        await client.everything.everythingNoDueDateCards();
        break;

      case "GetEverythingNotNowCards":
        await client.everything.everythingNotNowCards();
        break;

      case "GetTool":
        await client.tools.get(Number(params.toolId));
        break;

      case "CreateTool":
        await client.tools.create(Number(params.bucketId), {
          toolType: String(body.tool_type),
          title: body.title === undefined ? undefined : String(body.title),
        });
        break;

      case "EnableTool":
        await client.tools.enable(Number(params.toolId));
        break;

      case "CreateUpload": {
        const upload = await client.uploads.create(Number(params.vaultId), {
          attachableSgid: String(body.attachable_sgid),
          ...(body.base_name !== undefined ? { baseName: String(body.base_name) } : {}),
          ...(body.description !== undefined ? { description: String(body.description) } : {}),
          ...(body.subscriptions !== undefined
            ? { subscriptions: body.subscriptions as number[] }
            : {}),
          ...(body.visible_to_clients !== undefined
            ? { visibleToClients: Boolean(body.visible_to_clients) }
            : {}),
        });
        return { result: upload };
      }

      // Presence-bearing, like ReplaceScheduleEntry: a key the fixture omits
      // never reaches the request object, so an unaddressed description stays
      // off the wire while an explicit "" is sent and clears it.
      case "CreateUploadVersion":
        await client.uploads.createVersion(Number(params.uploadId), {
          attachableSgid: String(body.attachable_sgid),
          ...(body.base_name !== undefined ? { baseName: String(body.base_name) } : {}),
          ...(body.description !== undefined ? { description: String(body.description) } : {}),
          ...(body.notify !== undefined ? { notify: String(body.notify) } : {}),
          ...(body.subscriptions !== undefined
            ? { subscriptions: body.subscriptions as number[] }
            : {}),
        });
        break;

      case "UpdateUpload":
        await client.uploads.update(Number(params.uploadId), {
          ...(body.base_name !== undefined ? { baseName: String(body.base_name) } : {}),
          ...(body.description !== undefined ? { description: String(body.description) } : {}),
        });
        break;

      case "ListUploadVersions": {
        const versions = await client.uploads.listVersions(Number(params.uploadId));
        return { result: summarizeUploadVersions(versions) };
      }

      case "UploadsDownload": {
        const result = await client.uploads.download(Number(params.uploadId));
        // Drain the stream so the socket can be reused and we don't leak.
        await new Response(result.body).arrayBuffer();
        break;
      }

      case "DownloadURL": {
        if (!tc.path) {
          throw new Error("DownloadURL test case requires a non-empty path");
        }
        const rawURL = "https://storage.3.basecamp.com" + tc.path;
        const result = await client.downloadURL(rawURL);
        // Fire-and-forget cancel — matches typescript/tests/download.test.ts.
        // Awaiting MSW's mocked ReadableStream.cancel() can hang past vitest's
        // default 5s test timeout, so don't await it here. void marks intent;
        // .catch() suppresses any unhandled-rejection from the discarded Promise.
        void result.body.cancel().catch(() => {});
        return {};
      }

      case "ListForwards":
        await client.forwards.list(Number(params.inboxId));
        break;

      // #588: nine flat spellings bc3 only draws bucket-scoped. Each pins the
      // bucketId segment on the wire — the segment whose absence made them 404.
      case "ListChatbots":
        await client.campfires.listChatbots(
          Number(params.bucketId),
          Number(params.campfireId),
        );
        break;

      case "GetChatbot":
        await client.campfires.getChatbot(
          Number(params.bucketId),
          Number(params.campfireId),
          Number(params.chatbotId),
        );
        break;

      case "CreateChatbot":
        await client.campfires.createChatbot(
          Number(params.bucketId),
          Number(params.campfireId),
          {
            serviceName: String(body.service_name),
            commandUrl: String(body.command_url),
          },
        );
        break;

      case "UpdateChatbot":
        await client.campfires.updateChatbot(
          Number(params.bucketId),
          Number(params.campfireId),
          Number(params.chatbotId),
          {
            serviceName: String(body.service_name),
            commandUrl: String(body.command_url),
          },
        );
        break;

      case "DeleteChatbot":
        await client.campfires.deleteChatbot(
          Number(params.bucketId),
          Number(params.campfireId),
          Number(params.chatbotId),
        );
        break;

      case "ListClientApprovals":
        await client.clientApprovals.list(Number(params.bucketId));
        break;

      case "ListClientCorrespondences":
        await client.clientCorrespondences.list(Number(params.bucketId));
        break;

      case "ListClientReplies":
        await client.clientReplies.list(
          Number(params.bucketId),
          Number(params.recordingId),
        );
        break;

      case "GetClientReply":
        await client.clientReplies.get(
          Number(params.bucketId),
          Number(params.recordingId),
          Number(params.replyId),
        );
        break;

      case "ListTodolistGroups": {
        // Groups decode into the same flat Todolist as their parent list.
        // Dispatch convention documented on the fixture: the FIRST element is
        // the case result, so the responseBody assertions read element 0. An
        // empty decode is a failure, not a vacuous pass — that is precisely the
        // regression these cases exist to catch.
        const groups = await client.todolistGroups.list(Number(params.todolistId));
        if (groups.length === 0) {
          throw new Error(
            "ListTodolistGroups decoded no groups; the fixture serves a non-empty list",
          );
        }
        return { result: groups[0] };
      }

      case "RepositionTodolistGroup":
        await client.todolistGroups.reposition(Number(params.groupId), {
          position: Number(body.position),
          ...("parent_id" in body ? { parentId: Number(body.parent_id) } : {}),
        });
        break;

      case "CreateTodolistGroup":
        await client.todolistGroups.create(Number(params.todolistId), {
          name: body.name as string,
          ...("color" in body ? { color: body.color as string } : {}),
        });
        break;

      case "UpdateTodolistGroup":
        await client.todolistGroups.update(
          Number(params.bucketId),
          Number(params.todolistId),
          Number(params.groupId),
          {
            color: body.color as string,
            ...("name" in body ? { name: body.name as string } : {}),
          },
        );
        break;

      case "CreateTodolist":
        await client.todolists.create(Number(params.todosetId), mapTodolistWireFields(body) as { name: string });
        break;

      case "RepositionTodolist":
        await client.todolists.reposition(Number(params.todolistId), {
          position: Number(body.position),
          ...("show_completed" in body ? { showCompleted: body.show_completed as boolean } : {}),
          ...("parent_id" in body ? { parentId: Number(body.parent_id) } : {}),
        });
        break;

      case "UncompleteTodo":
        await client.todos.uncomplete(Number(params.todoId));
        break;

      case "RepositionTodo":
        await client.todos.reposition(Number(params.todoId), {
          position: Number(body.position),
          ...("parent_id" in body ? { parentId: Number(body.parent_id) } : {}),
        });
        break;

      case "TrashRecording":
        await client.recordings.trash(Number(params.recordingId));
        break;

      case "ArchiveRecording":
        await client.recordings.archive(Number(params.recordingId));
        break;

      case "MarkAsRead":
        await client.myNotifications.markAsRead({ readables: body.readables as string[] });
        break;

      case "UngroupTodolistGroup":
        await client.todolistGroups.ungroupTodolistGroup(
          Number(params.todolistId),
          Number(params.groupId),
          tc.queryParams?.parent_id === undefined ? undefined : { parentId: Number(tc.queryParams.parent_id) },
        );
        break;

      case "AssignCard":
        await client.cards.assign(Number(params.cardId), { assigneeId: String(body.assignee_id) });
        break;

      case "GetMyNotificationSettings":
        await client.myNotifications.myNotificationSettings();
        break;

      case "UpdateMyNotificationSettings":
        await client.myNotifications.updateMyNotificationSettings({
          sortPingsFirst: body.sort_pings_first as boolean,
        });
        break;

      case "EnableMyNotifications":
        await client.myNotifications.enableMyNotifications();
        break;

      case "DisableMyNotifications":
        await client.myNotifications.disableMyNotifications();
        break;

      case "SnoozeMyNotifications":
        await client.myNotifications.snoozeMyNotifications({ duration: Number(body.duration) });
        break;

      case "GetNavigationPings":
        await client.internal.navigationPings();
        break;

      case "GetNavigationAssignments":
        await client.internal.navigationAssignments();
        break;

      case "CreateDevice":
        await client.internal.createDevice({
          name: String(body.name),
          token: String(body.token),
          platform: String(body.platform) as "ios" | "android",
          uuid: String(body.uuid),
        });
        break;

      case "GetDevice":
        await client.internal.device(Number(params.deviceId));
        break;

      case "UpdateDevice":
        await client.internal.updateDevice(Number(params.deviceId), { token: String(body.token) });
        break;

      case "DeleteDevice":
        await client.internal.deleteDevice(Number(params.deviceId));
        break;

      case "CreateReply":
        await client.internal.createReply(Number(params.recordingId), { content: String(body.content) });
        break;

      case "ListProjectsDirectory":
        await client.projects.listProjectsDirectory();
        break;

      case "GetHome":
        await client.projects.home();
        break;

      case "GetMatchingPingGroups": {
        const groups = await client.pings.matchingPingGroups([1049715915, 1049715916]);
        return { result: groups };
      }

      case "ListProjectAutocompletables":
        await client.people.listProjectAutocompletables(Number(params.projectId), {
          peopleScope: "team_users",
          includeGroups: true,
          excludeAgents: true,
          mentionable: true,
        });
        break;

      case "ListPingAutocompletables":
        await client.pings.listPingAutocompletables();
        break;

      // Same fixed window as GetUpcomingSchedule, for the same reason.
      case "GetMyUpcomingSchedule":
        await client.reports.myUpcomingSchedule(UPCOMING_WINDOW_START, UPCOMING_WINDOW_END);
        break;

      // The merged composites (SPEC §18 "Merged Upcoming Schedule") read their
      // window from the case: the bad-window case's start is the input under
      // test. A time_zone there is the method's argument, which it sends on its read. Projected flat, as summarizeUpcoming is, for the same reason.
      case "ReportsUpcomingMerged":
        return {
          result: summarizeMergedUpcoming(
            await client.reports.upcomingMerged(
              String(tc.queryParams?.window_starts_on),
              String(tc.queryParams?.window_ends_on),
              mergedUpcomingOptions(tc),
            ),
          ),
        };

      case "ReportsMyUpcomingScheduleMerged":
        return {
          result: summarizeMergedUpcoming(
            await client.reports.myUpcomingScheduleMerged(
              String(tc.queryParams?.window_starts_on),
              String(tc.queryParams?.window_ends_on),
              mergedUpcomingOptions(tc),
            ),
          ),
        };

      case "RecordingsSummarize": {
        // The pointer is the whole input: bucket, recording, and whichever of
        // the two type spellings the fixture carries. An absent one stays
        // absent rather than becoming "", which the routing reads differently.
        const ref: RecordingRef = {
          bucketId: Number(params.bucketId),
          recordingId: Number(params.recordingId),
          ...(params.eventType !== undefined ? { eventType: String(params.eventType) } : {}),
          ...(params.recordingType !== undefined
            ? { recordingType: String(params.recordingType) }
            : {}),
        };
        return { result: await client.recordings.summarize(ref) };
      }

      case "AttachmentsUpload": {
        // The composite over the fixture's file: its UTF-8 bytes, named. The
        // result is projected onto the create's wire keys, which is what the
        // fixture's responseBody assertions read.
        const uploaded = await client.attachments.upload(
          new TextEncoder().encode(String(body.data ?? "")),
          { filename: String(body.filename), contentType: String(body.contentType) },
          requestOptionsOf(tc),
        );
        return {
          result: {
            attachable_sgid: uploaded.attachableSgid,
            filename: uploaded.filename,
            content_type: uploaded.contentType,
            byte_size: uploaded.byteSize,
            ...(uploaded.previewable !== undefined ? { previewable: uploaded.previewable } : {}),
            ...(uploaded.previewStatusUrl !== undefined ? { preview_status_url: uploaded.previewStatusUrl } : {}),
          },
        };
      }

      case "UploadDirectUpload":
        await client.attachments.uploadDirectUpload(
          String(params.attachableSgid),
          new TextEncoder().encode(String(body.data ?? "")),
          String(body.contentType),
          requestOptionsOf(tc),
        );
        break;

      case "CreateDirectUpload":
        return {
          result: await client.attachments.createDirectUpload(
            body as unknown as CreateDirectUploadAttachmentRequest,
            requestOptionsOf(tc),
          ),
        };

      case "RecordingsMoveAndWait":
        return {
          result: await client.recordings.moveAndWait(
            Number(params.recordingId),
            { filingDestinationId: Number(body.filing_destination_id) },
            undefined,
            requestOptionsOf(tc),
          ),
        };

      case "RecordingsCopyAndWait":
        return {
          result: await client.recordings.copyAndWait(
            Number(params.recordingId),
            { filingDestinationId: Number(body.filing_destination_id) },
            undefined,
            requestOptionsOf(tc),
          ),
        };

      case "CommentsCreateWithMentions": {
        const mentions = Array.isArray(body.mentions)
          ? (body.mentions as unknown[]).map(Number)
          : [];
        const comment = await client.comments.createWithMentions(
          Number(params.recordingId),
          String(body.content ?? ""),
          mentions,
        );
        return { result: comment };
      }

      // Link siblings (SPEC section 24): the typed link value is constructed
      // from the case's string; validation is the SDK's, not the runner's.
      case "GetBookmarkByLink":
        return { result: await client.bookmarks.getBookmarkByLink(bookmarkLink(link())) };

      case "BookmarkReadableByLink":
        await client.bookmarks.bookmarkReadableByLink(bookmarkLink(link()));
        break;

      case "DeleteBookmarkByLink":
        await client.bookmarks.deleteBookmarkByLink(bookmarkLink(link()));
        break;

      case "CreateBubbleUpByLink":
        await client.bubbleUps.createBubbleUpByLink(bubbleUpLink(link()), {
          ...(body.at !== undefined ? { at: String(body.at) } : {}),
        });
        break;

      case "MarkReadableReadByLink":
        await client.myNotifications.markReadableReadByLink(unreadLink(link()));
        break;

      case "UnsubscribeByLink":
        await client.subscriptions.unsubscribeByLink(subscriptionLink(link()));
        break;

      case "CompleteTodoByLink":
        await client.todos.completeByLink(todoCompletionLink(link()));
        break;

      default:
      throw new Error(`Unknown operation: ${tc.operation}`);
    }

    // Success path: no error
    return {};
  } catch (err) {
    if (err instanceof BasecampError) {
      return { error: err, httpStatus: err.httpStatus };
    }
    if (err instanceof Error) {
      return { error: err };
    }
    return { error: new Error(String(err)) };
  }
}

// =============================================================================
// Mock server setup
// =============================================================================

/** True when any mock response advertises a Link rel="next" header (the TS SDK auto-paginates). */
function suiteHasLinkNext(tc: TestCase): boolean {
  return tc.mockResponses.some((r) => r.headers?.["Link"]?.includes('rel="next"'));
}

/**
 * Installs a method-agnostic catch-all MSW handler on the active API origin
 * that serves mockResponses sequentially (per hop, regardless of method or
 * path). A second, foreign origin (`{{foreignOrigin}}`) is answered from the
 * SAME queue in the same order and recorded the same way, and additionally
 * counted, for foreignRequestCount. Requests to any other origin are NOT
 * swallowed — MSW's unhandled-request behavior still applies to them.
 * Returns a tracker object with request metadata.
 */
function installMockHandlers(tc: TestCase): {
  foreignOrigin: string;
  foreignRequestCount: () => number;
  requestCount: () => number;
  requestTimes: () => number[];
  requestPaths: () => string[];
  requestQueries: () => URLSearchParams[];
  requestMethods: () => string[];
  requestBodies: () => unknown[];
  requestRawBodies: () => Uint8Array[];
  requestHeaders: () => Record<string, string>[];
} {
  // Defense-in-depth backstop for the operationally-harmful mockResponses
  // shapes: neither mode set (would be served as `status ?? 200`, a false
  // positive) or both active. The AUTHORITATIVE oneOf enforcement is
  // `make conformance-fixtures-check` (check-jsonschema against
  // conformance/schema.json), which runs before the runners and rejects
  // {status, networkError:false} / non-true networkError that this truthiness
  // backstop intentionally lets through for cross-runner parity.
  tc.mockResponses.forEach((mock, i) => {
    const hasStatus = mock.status !== undefined;
    const hasNetworkError = mock.networkError === true;
    if (hasStatus === hasNetworkError) {
      throw new Error(
        `[${tc.name}] mockResponses[${i}] must set exactly one of status or networkError (got status=${String(mock.status)}, networkError=${String(mock.networkError)})`,
      );
    }
    // Header tokens are checked here, before dispatch: a resolver error raised
    // while serving would reach the SDK as a transport error, and an errorRaised
    // case would count it as the error it expects. This throw fails the case
    // from outside the dispatch, so no errorRaised can absorb it.
    for (const [name, value] of Object.entries(mock.headers ?? {})) {
      try {
        resolveHeaderValue(value, Date.now(), "http://127.0.0.1:1");
      } catch (e) {
        throw new Error(`[${tc.name}] fixture error: mockResponses[${i}].headers.${name}: ${(e as Error).message}`);
      }
    }
  });

  let responseIndex = 0;
  const times: number[] = [];
  const paths: string[] = [];
  const queries: URLSearchParams[] = [];
  const methods: string[] = [];
  const bodies: unknown[] = [];
  const rawBodies: Uint8Array[] = [];
  const requestHeadersList: Record<string, string>[] = [];
  let count = 0;
  let foreignCount = 0;

  // Active API origin: from configOverrides.baseUrl when present, else the
  // runner's default base URL.
  const baseUrl =
    tc.configOverrides?.baseUrl ?? `http://localhost:9876/${TEST_ACCOUNT_ID}`;
  const origin = new URL(baseUrl).origin;

  // Catch-all handler for all requests to the active API origin. Matched as
  // a RegExp on the request URL — a string pattern goes through MSW's
  // path-to-regexp parsing, which trips over bracketed IPv6 origins like
  // http://[::1]:3000.
  const originPatternOf = (o: string) =>
    new RegExp(`^${o.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}/`);
  const originPattern = originPatternOf(origin);
  const foreignOrigin = foreignOriginFor(origin);

  const respond = async ({ request }: { request: Request }) => {
    count++;
    // performance.now(), not Date.now(): Date.now() is floored to whole
    // milliseconds, so bracketing a 2000ms sleep can read 1999 purely from
    // rounding. See TIMER_SLACK_MS for the second, separate reason this
    // assertion needs care.
    times.push(performance.now());
    const url = new URL(request.url);
    paths.push(url.pathname);
    // The query of the URL the SDK actually sent, for requestQueryAbsent.
    queries.push(new URLSearchParams(url.search));
    methods.push(request.method);
    const headerObj: Record<string, string> = {};
    request.headers.forEach((v, k) => { headerObj[k] = v; });
    requestHeadersList.push(headerObj);

    // Capture the JSON request body (parsed), or undefined when there is no
    // body or it isn't JSON. Clone first: the resolver must not consume the
    // request body MSW may still need.
    // The raw bytes are kept too, for requestBodyRaw.
    const raw = new Uint8Array(await request.clone().arrayBuffer());
    rawBodies.push(raw);
    let parsedBody: unknown;
    try {
      const text = new TextDecoder().decode(raw);
      parsedBody = text ? JSON.parse(text) : undefined;
    } catch {
      parsedBody = undefined;
    }
    bodies.push(parsedBody);

    const idx = responseIndex++;

    if (idx >= tc.mockResponses.length) {
      // Queue exhausted. When a mock response advertises a Link rel="next"
      // header, the TS SDK auto-paginates past the scripted responses; an
      // empty 200 (with no Link header) terminates that loop cleanly.
      // Otherwise a beyond-queue request is unexpected — fail loudly with 500.
      if (suiteHasLinkNext(tc)) {
        return new HttpResponse(JSON.stringify([]), {
          status: 200,
          headers: { "Content-Type": "application/json" },
        });
      }
      return new HttpResponse(
        JSON.stringify({ error: `mock response queue exhausted: request ${idx + 1} beyond ${tc.mockResponses.length} scripted responses` }),
        { status: 500, headers: { "Content-Type": "application/json" } },
      );
    }

    const mock = tc.mockResponses[idx]!;

    // Apply delay if specified
    if (mock.delay && mock.delay > 0) {
      await new Promise((resolve) => setTimeout(resolve, mock.delay));
    }

    // Genuine transport failure for this queued entry: MSW's
    // HttpResponse.error() rejects the fetch the way a real network error does
    // (the request counter is already incremented above).
    if (mock.networkError) {
      return HttpResponse.error();
    }

    // Build response headers
    const headers: Record<string, string> = {
      "Content-Type": "application/json",
    };
    if (mock.headers) {
      // Resolved at serve time: a `{{httpdate+Ns}}` value is relative to NOW,
      // not to when the fixture was loaded.
      for (const [k, v] of Object.entries(mock.headers)) {
        headers[k] = resolveHeaderValue(v, Date.now(), foreignOrigin);
      }
    }

    // Build response body.
    // For list operations, ensure the mock body is an array (the TS SDK's
    // openapi-fetch integration expects a raw JSON array for list endpoints,
    // not a wrapper object like {"projects": [...]}).
    let bodyToSerialize = mock.body;
    if (bodyToSerialize !== undefined && bodyToSerialize !== null) {
      // If body is an object with a single array property (e.g. {"projects": [...]}),
      // unwrap it for the TS SDK which expects raw arrays from list endpoints.
      //
      // Success bodies only: an error body with one array-valued key is the
      // unwrapped field map ({"payload_url": ["is invalid"]}), and unwrapping
      // it would rewrite the fixture on the wire.
      if (
        mock.status < 400 &&
        typeof bodyToSerialize === "object" &&
        !Array.isArray(bodyToSerialize)
      ) {
        const values = Object.values(bodyToSerialize as Record<string, unknown>);
        if (values.length === 1 && Array.isArray(values[0])) {
          bodyToSerialize = values[0];
        }
      }
    }

    const responseBody =
      bodyToSerialize !== undefined ? JSON.stringify(bodyToSerialize) : null;

    return new HttpResponse(responseBody, {
      // networkError entries return early above; the schema guarantees a
      // status is present on every non-networkError entry.
      status: mock.status ?? 200,
      headers,
    });
  };

  const handler = http.all(originPattern, respond);
  // The foreign origin shares the queue and the recording; it only adds that
  // it was reached. Without this handler a request there would be an
  // unhandled-request error, which a walk that wrongly followed a foreign
  // link could pass as an ordinary error.
  const foreignHandler = http.all(originPatternOf(foreignOrigin), async (info) => {
    foreignCount++;
    return respond(info);
  });

  // Every other listed development host shares the queue and the recording
  // too, at any port, so a request the SDK wrongly sends to one is counted
  // (requestCount, urlOrigin) rather than failing as an unhandled request
  // that a refusal case would also accept.
  // The API origin's own host is left out: a request to it on another scheme
  // or port must stay unhandled, so a case on a listed base still pins the
  // origin the SDK dialed.
  const apiHost = new URL(origin).hostname;
  const devHostHandlers = (tc.configOverrides?.developmentHttpHosts ?? [])
    .filter((host) => host.toLowerCase() !== apiHost)
    .map((host) =>
      http.all(
        new RegExp(`^https?://${host.toLowerCase().replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}(:\\d+)?/`),
        respond,
      ),
    );

  server.use(handler, foreignHandler, ...devHostHandlers);

  return {
    foreignOrigin,
    foreignRequestCount: () => foreignCount,
    requestCount: () => count,
    requestTimes: () => times,
    requestPaths: () => paths,
    requestQueries: () => queries,
    requestMethods: () => methods,
    requestBodies: () => bodies,
    requestRawBodies: () => rawBodies,
    requestHeaders: () => requestHeadersList,
  };
}

// =============================================================================
// Assertion checker
// =============================================================================

/**
 * Resolve a per-request assertion index (0-based; negative counts from end)
 * against the number of captured requests. Returns the concrete index, or
 * undefined if out of range.
 */
function resolveRequestIndex(count: number, index: number): number | undefined {
  let i = index;
  if (i < 0) i += count;
  return i >= 0 && i < count ? i : undefined;
}

/** Resolve captured headers at index (0-based; negative counts from end), or undefined if out of range. */
function requestHeadersAt(
  all: Record<string, string>[],
  index: number,
): Record<string, string> | undefined {
  const i = resolveRequestIndex(all.length, index);
  return i === undefined ? undefined : all[i];
}

/**
 * Look up a dot-notation key inside a captured JSON request body,
 * distinguishing an absent key from a present-but-falsy value.
 */
function lookupBodyPath(
  body: unknown,
  dotPath: string,
): { present: boolean; value?: unknown } {
  let current: unknown = body;
  for (const key of dotPath.split(".")) {
    if (current === null || typeof current !== "object" || Array.isArray(current)) {
      return { present: false };
    }
    const obj = current as Record<string, unknown>;
    if (!(key in obj)) return { present: false };
    current = obj[key];
  }
  return { present: true, value: current };
}

/** Substitute {param} placeholders in a fixture path with pathParams values. */
function substitutePathParams(
  fixturePath: string,
  pathParams: Record<string, number | string> | undefined,
): string {
  return fixturePath.replace(/\{(\w+)\}/g, (match, name: string) => {
    const value = pathParams?.[name];
    return value === undefined ? match : String(value);
  });
}

/**
 * What an executed case hands the assertions: the error it raised, if any, and
 * the value it returned. `result` is declared here because the responseBody
 * assertion reads it; leaving it off the type made that read depend on a
 * property the signature did not admit to.
 */
interface OperationOutcome {
  error?: BasecampError | Error;
  httpStatus?: number;
  meta?: Record<string, unknown>;
  result?: unknown;
}

function checkAssertions(
  tc: TestCase,
  tracker: ReturnType<typeof installMockHandlers>,
  result: OperationOutcome,
  ownStart = 0,
): void {
  // DownloadURL implicit invariant: hop 1 must hit the test case path.
  // The MSW handler is origin-wide so hop 2's relative-resolved URL is
  // served, but a regression that misroutes hop 1 to a different path on
  // the same origin would otherwise pass silently.
  if (tc.operation === "DownloadURL") {
    const recordedPaths = tracker.requestPaths();
    if (recordedPaths.length > 0 && recordedPaths[0] !== tc.path) {
      throw new Error(
        `[${tc.name}] DownloadURL hop 1 expected path ${tc.path}, got ${recordedPaths[0]}`,
      );
    }
  }

  // Generic implicit invariant for single-target operations: the handler is
  // an origin-wide catch-all, so a misrouted first request would otherwise be
  // served silently. When the fixture defines a path, the FIRST captured
  // request's URL path must contain the pathParams-substituted fixture path.
  // DownloadURL-style multi-hop operations are exempt (DownloadURL keeps its
  // stricter hop-1 check above).
  // The case's own first request: after any prior calls' requests (SPEC §19).
  if (tc.path && !MULTI_HOP_OPERATIONS.has(tc.operation)) {
    const recordedPaths = tracker.requestPaths();
    if (recordedPaths.length > ownStart) {
      const expectedFragment = substitutePathParams(tc.path, tc.pathParams);
      if (!recordedPaths[ownStart]!.includes(expectedFragment)) {
        throw new Error(
          `[${tc.name}] expected first request path to contain ${expectedFragment}, got ${recordedPaths[ownStart]}`,
        );
      }
    }
  }

  // Implicit method invariant: the MSW handler is method-agnostic, so a
  // wrong-verb request (e.g. a PUT regressing to POST) would consume a
  // queued response silently. When the fixture declares a method and carries
  // no explicit requestMethod assertions, the first request must use it.
  if (tc.method && !tc.assertions.some((a) => a.type === "requestMethod")) {
    const methods = tracker.requestMethods();
    if (methods.length > ownStart && methods[ownStart] !== tc.method.toUpperCase()) {
      throw new Error(
        `[${tc.name}] expected first request method ${tc.method.toUpperCase()}, got ${methods[ownStart]}`,
      );
    }
  }

  for (const assertion of tc.assertions) {
    switch (assertion.type) {
      case "requestCount": {
        // The TS SDK auto-paginates list operations, so a fixture that counts
        // first-page requests only is inapplicable — but ONLY its count is.
        // The rest of the case still runs. See requestCountApplies (#573).
        if (!requestCountApplies(tc.tags)) break;
        const failure = checkRequestCount(tracker.requestCount(), Number(assertion.expected));
        if (failure) throw new Error(`[${tc.name}] ${failure}`);
        break;
      }

      case "delayBetweenRequests": {
        // Not all gaps are retry gaps — the download flow's final gap is the
        // redirect hop to the signed URL, which is deliberately un-delayed —
        // so those fixtures name a gap with an index. See checkDelayGaps for
        // the contract and for why timer slack exists.
        const failure = checkDelayGaps(
          tracker.requestTimes(),
          assertion.min,
          assertion.index,
          TIMER_SLACK_MS,
        );
        expect(failure, `[${tc.name}] ${failure}`).toBeUndefined();
        break;
      }

      case "noError": {
        expect(
          result.error,
          `[${tc.name}] expected no error, got: ${result.error?.message}`,
        ).toBeUndefined();
        break;
      }

      // The inverse of noError, and deliberately code-agnostic. See
      // errorRaisedFailure for the contract and for why the branch lives there
      // rather than inline: no committed fixture can reach its failing side, so
      // it is unit-tested instead.
      case "errorRaised": {
        const failure = errorRaisedFailure(result.error !== undefined);
        expect(failure, `[${tc.name}] ${failure}`).toBeUndefined();
        break;
      }

      case "statusCode": {
        const expected = Number(assertion.expected);
        if (result.error instanceof BasecampError) {
          expect(
            result.error.httpStatus,
            `[${tc.name}] expected HTTP status ${expected}, got ${result.error.httpStatus}`,
          ).toBe(expected);
        } else if (result.error) {
          // Non-BasecampError: the operation threw but not with an HTTP status.
          throw new Error(
            `[${tc.name}] expected HTTP status ${expected}, but got non-HTTP error: ${result.error.message}`,
          );
        } else {
          // No error: check that the expected status is a success code
          // (2xx codes don't produce errors in the SDK)
          if (expected >= 400) {
            throw new Error(
              `[${tc.name}] expected error with HTTP status ${expected}, but operation succeeded`,
            );
          }
          // For 2xx, the assertion passes (the operation returned successfully)
        }
        break;
      }

      case "requestPath": {
        const expected = String(assertion.expected);
        const idx = assertion.index ?? 0;
        const recordedPaths = tracker.requestPaths();
        const i = resolveRequestIndex(recordedPaths.length, idx);
        if (i === undefined) {
          throw new Error(
            `[${tc.name}] expected request path ${expected} on request index ${idx}, but only ${recordedPaths.length} requests were recorded`,
          );
        }
        expect(
          recordedPaths[i],
          `[${tc.name}] expected request path ${expected} on request index ${idx}, got ${recordedPaths[i]}`,
        ).toBe(expected);
        break;
      }

      case "requestQueryAbsent": {
        const failure = checkRequestQueryAbsent(
          tracker.requestQueries(),
          assertion.path!,
          assertion.index ?? 0,
        );
        if (failure) throw new Error(`[${tc.name}] ${failure}`);
        break;
      }

      case "foreignRequestCount": {
        const failure = checkForeignRequestCount(
          tracker.foreignRequestCount(),
          assertion.expected,
          assertion.max,
        );
        if (failure) throw new Error(`[${tc.name}] ${failure}`);
        break;
      }

      case "requestQueryParam": {
        const name = String(assertion.path);
        const idx = assertion.index ?? 0;
        const recordedQueries = tracker.requestQueries();
        const i = resolveRequestIndex(recordedQueries.length, idx);
        if (i === undefined) {
          throw new Error(
            `[${tc.name}] expected query parameter ${name} on request index ${idx}, but only ${recordedQueries.length} requests were recorded`,
          );
        }
        const failure = checkQueryParam(recordedQueries[i], name, assertion.expected);
        expect(failure, `[${tc.name}] ${failure} on request index ${idx}`).toBeUndefined();
        break;
      }

      case "requestMethod": {
        const expected = String(assertion.expected);
        const idx = assertion.index ?? 0;
        const methods = tracker.requestMethods();
        const i = resolveRequestIndex(methods.length, idx);
        if (i === undefined) {
          throw new Error(
            `[${tc.name}] expected request method ${expected} on request index ${idx}, but only ${methods.length} requests were recorded`,
          );
        }
        expect(
          methods[i],
          `[${tc.name}] expected request method ${expected} on request index ${idx}, got ${methods[i]}`,
        ).toBe(expected);
        break;
      }

      case "requestBody": {
        // `path` names one key; absent, `expected` is the WHOLE body, compared
        // exactly, so a key the SDK added fails rather than slipping past.
        const key = assertion.path;
        const idx = assertion.index ?? 0;
        const what = key === undefined ? "request body" : `request body key ${key}`;
        const bodies = tracker.requestBodies();
        const i = resolveRequestIndex(bodies.length, idx);
        if (i === undefined) {
          throw new Error(
            `[${tc.name}] expected ${what} on request index ${idx}, but only ${bodies.length} requests were recorded`,
          );
        }
        const body = bodies[i];
        if (body === undefined) {
          throw new Error(
            `[${tc.name}] expected ${what} on request index ${idx}, but the request had no JSON body`,
          );
        }
        if (key === undefined) {
          expect(
            body,
            `[${tc.name}] expected request body on request index ${idx} to equal ${JSON.stringify(assertion.expected)} exactly, got ${JSON.stringify(body)}`,
          ).toStrictEqual(assertion.expected);
          break;
        }
        const { present, value } = lookupBodyPath(body, key);
        if (!present) {
          throw new Error(
            `[${tc.name}] expected request body key ${key} on request index ${idx}, but it was absent (body: ${JSON.stringify(body)})`,
          );
        }
        expect(
          value,
          `[${tc.name}] expected request body ${key} = ${JSON.stringify(assertion.expected)} on request index ${idx}, got ${JSON.stringify(value)}`,
        ).toEqual(assertion.expected);
        break;
      }

      case "requestBodyRaw": {
        const idx = assertion.index ?? 0;
        const raws = tracker.requestRawBodies();
        const i = resolveRequestIndex(raws.length, idx);
        if (i === undefined) {
          throw new Error(
            `[${tc.name}] expected a raw request body on request index ${idx}, but only ${raws.length} requests were recorded`,
          );
        }
        const failure = requestBodyRawFailure(raws[i], assertion.expected, assertion.encoding);
        if (failure) throw new Error(`[${tc.name}] request index ${idx}: ${failure}`);
        break;
      }

      case "requestHeaderValue": {
        const headerName = assertion.path!;
        const idx = assertion.index ?? 0;
        const headers = requestHeadersAt(tracker.requestHeaders(), idx);
        if (headers === undefined) {
          throw new Error(
            `[${tc.name}] expected header ${headerName} on request index ${idx}, but only ${tracker.requestCount()} requests were recorded`,
          );
        }
        // Fetch's Headers joins a repeated header into one comma-joined value,
        // so "the first value" is not observable here; the joined value is
        // compared. No fixture repeats a header.
        const failure = requestHeaderValueFailure(headers, headerName, assertion.expected);
        if (failure) throw new Error(`[${tc.name}] request index ${idx}: ${failure}`);
        break;
      }

      case "requestHeaderSame": {
        const headerName = assertion.path!;
        const idx = assertion.index ?? 0;
        const otherIdx = assertion.otherIndex;
        if (otherIdx === undefined) throw new Error(`[${tc.name}] requestHeaderSame needs an otherIndex`);
        const all = tracker.requestHeaders();
        const headers = requestHeadersAt(all, idx);
        const other = requestHeadersAt(all, otherIdx);
        if (headers === undefined || other === undefined) {
          throw new Error(
            `[${tc.name}] expected header ${headerName} on request indexes ${idx} and ${otherIdx}, but only ${tracker.requestCount()} requests were recorded`,
          );
        }
        const failure = requestHeaderSameFailure(headers, other, headerName, assertion.expected);
        if (failure) throw new Error(`[${tc.name}] request indexes ${idx} and ${otherIdx}: ${failure}`);
        break;
      }

      case "requestBodyAbsent": {
        const key = assertion.path!;
        const idx = assertion.index ?? 0;
        const bodies = tracker.requestBodies();
        const i = resolveRequestIndex(bodies.length, idx);
        if (i === undefined) {
          throw new Error(
            `[${tc.name}] expected request body key ${key} absent on request index ${idx}, but only ${bodies.length} requests were recorded`,
          );
        }
        const body = bodies[i];
        // No JSON body at all trivially satisfies absence.
        if (body !== undefined) {
          const { present, value } = lookupBodyPath(body, key);
          if (present) {
            throw new Error(
              `[${tc.name}] expected request body key ${key} absent on request index ${idx}, got ${JSON.stringify(value)}`,
            );
          }
        }
        break;
      }

      case "headerPresent": {
        const headerName = assertion.path!;
        const idx = assertion.index ?? 0;
        const headers = requestHeadersAt(tracker.requestHeaders(), idx);
        if (headers === undefined) {
          throw new Error(
            `[${tc.name}] expected header ${headerName} on request index ${idx}, but only ${tracker.requestCount()} requests were recorded`,
          );
        }
        const actual = headers[headerName.toLowerCase()];
        expect(
          actual,
          `[${tc.name}] expected header ${headerName} on request index ${idx}, but it was empty or missing`,
        ).toBeTruthy();
        break;
      }

      case "headerAbsent": {
        const headerName = assertion.path!;
        const idx = assertion.index ?? 0;
        const headers = requestHeadersAt(tracker.requestHeaders(), idx);
        if (headers === undefined) {
          throw new Error(
            `[${tc.name}] expected header ${headerName} absent on request index ${idx}, but only ${tracker.requestCount()} requests were recorded`,
          );
        }
        const actual = headers[headerName.toLowerCase()];
        expect(
          actual,
          `[${tc.name}] expected header ${headerName} absent on request index ${idx}, got "${actual}"`,
        ).toBeFalsy();
        break;
      }

      case "headerValue": {
        const headerName = assertion.path!;
        const expected = String(assertion.expected);
        const mockHeaders = tc.mockResponses[0]?.headers;
        expect(
          mockHeaders,
          `[${tc.name}] expected response header ${headerName}=${expected}, but no mock response headers defined`,
        ).toBeDefined();
        const actual = mockHeaders![headerName];
        expect(
          actual,
          `[${tc.name}] expected response header ${headerName}=${expected}, got ${actual}`,
        ).toBe(expected);
        break;
      }

      case "errorType": {
        const expectedType = String(assertion.expected);
        expect(
          result.error,
          `[${tc.name}] expected an error of type ${expectedType}`,
        ).toBeDefined();
        // Classify the error. A mapped BasecampError carries a canonical
        // `.code`. On the network path the TS SDK does NOT wrap the fetch
        // rejection into a BasecampError — it surfaces the raw transport
        // failure (a TypeError / "Failed to fetch") — so recognize that as
        // "network". Anything else is unknown: fail rather than silently pass.
        let actualType: string;
        const semantic = semanticErrorType(result.error);
        if (semantic !== undefined) {
          // A composite's own identity (SPEC §18, Appendix F): what a consumer
          // matches, never an HTTP status.
          actualType = semantic;
        } else if (result.error instanceof BasecampError) {
          actualType = result.error.code;
        } else if (isNetworkRejection(result.error)) {
          actualType = "network";
        } else {
          throw new Error(
            `[${tc.name}] expected error type "${expectedType}", got unrecognized error: ${String(result.error)}`,
          );
        }
        expect(
          actualType,
          `[${tc.name}] expected error type "${expectedType}", got "${actualType}"`,
        ).toBe(expectedType);
        break;
      }

      case "errorCode": {
        const expected = String(assertion.expected);
        if (!result.error) {
          throw new Error(`[${tc.name}] expected error code "${expected}", but got no error`);
        }
        if (result.error instanceof OutcomeUnknownError) {
          // A BasecampError whose code stays api_error (ErrorCode is a closed
          // union); the fixtures' outcome_unknown is its class (SPEC §13 "The
          // outcome-unknown error").
          expect("outcome_unknown", `[${tc.name}] expected error code "${expected}", got "outcome_unknown"`).toBe(expected);
        } else if (result.error instanceof BasecampError) {
          expect(
            result.error.code,
            `[${tc.name}] expected error code "${expected}", got "${result.error.code}"`,
          ).toBe(expected);
        } else if (result.error instanceof NotConfirmedError) {
          // Its own class, not a BasecampError code (ErrorCode is a closed
          // union); the fixtures' not_confirmed (SPEC §13 "Freshness mode").
          expect("not_confirmed", `[${tc.name}] expected error code "${expected}", got "not_confirmed"`).toBe(expected);
        } else {
          throw new Error(`[${tc.name}] expected BasecampError with code "${expected}", got ${result.error.constructor.name}`);
        }
        break;
      }

      case "errorMessage": {
        const expected = String(assertion.expected);
        if (!result.error) {
          throw new Error(`[${tc.name}] expected error message containing "${expected}", but got no error`);
        }
        expect(
          result.error.message,
          `[${tc.name}] expected error message containing "${expected}"`,
        ).toContain(expected);
        break;
      }

      case "errorField": {
        const fieldPath = assertion.path!;
        if (!result.error) {
          throw new Error(`[${tc.name}] expected error field ${fieldPath}, but got no error`);
        }
        if (!(result.error instanceof BasecampError)) {
          throw new Error(`[${tc.name}] expected BasecampError for field ${fieldPath}, got ${result.error.constructor.name}`);
        }
        const err = result.error as BasecampError;
        let actual: unknown;
        switch (fieldPath) {
          case "httpStatus": actual = err.httpStatus; break;
          case "retryable": actual = err.retryable; break;
          case "requestId": actual = err.requestId; break;
          case "retryAfter": actual = err.retryAfter; break;
          case "code": actual = err.code; break;
          case "message": actual = err.message; break;
          case "hint": actual = err.hint; break;
          case "confirmationPeople.0.id":
            actual = err instanceof PeopleConfirmationRequiredError ? err.people[0]?.id : undefined;
            break;
          case "idempotencyKey":
            // SPEC §13: the key a keyed create sent, on the outcome-unknown
            // error and on every other error it fails with.
            actual = err.idempotencyKey;
            break;
          case "contentVersion":
            actual = err instanceof ContentVersionConflictError ? err.contentVersion : undefined;
            break;
          default:
            throw new Error(`[${tc.name}] unknown error field: ${fieldPath}`);
        }
        expect(
          actual,
          `[${tc.name}] expected error.${fieldPath} = ${JSON.stringify(assertion.expected)}, got ${JSON.stringify(actual)}`,
        ).toEqual(assertion.expected);
        break;
      }

      case "headerInjected": {
        const headerName = assertion.path!;
        const expected = String(assertion.expected);
        const idx = assertion.index ?? 0;
        const headers = requestHeadersAt(tracker.requestHeaders(), idx);
        if (headers === undefined) {
          throw new Error(
            `[${tc.name}] expected header ${headerName}="${expected}" on request index ${idx}, but only ${tracker.requestCount()} requests were recorded`,
          );
        }
        const actual = headers[headerName.toLowerCase()];
        expect(
          actual,
          `[${tc.name}] expected header ${headerName}="${expected}" on request index ${idx}, got "${actual}"`,
        ).toBe(expected);
        break;
      }

      case "requestScheme": {
        // HTTPS enforcement: SDK should refuse HTTP for non-localhost.
        // The errorCode assertion handles the specific error check.
        const expected = String(assertion.expected);
        if (expected === "https" && !result.error) {
          throw new Error(`[${tc.name}] expected HTTPS enforcement error, but request succeeded over HTTP`);
        }
        break;
      }

      case "urlOrigin": {
        // Cross-origin rejection: the link is not followed, and a page read
        // raises. See checkUrlOrigin.
        const failure = checkUrlOrigin(
          tc.tags,
          String(assertion.expected),
          tracker.requestCount(),
          result.error !== undefined,
        );
        if (failure) throw new Error(`[${tc.name}] ${failure}`);
        break;
      }

      case "responseMeta": {
        const fieldPath = assertion.path!;
        const expected = assertion.expected;
        expect(
          result.meta,
          `[${tc.name}] expected response meta ${fieldPath}, but no metadata returned`,
        ).toBeDefined();
        const actual = result.meta![fieldPath];
        expect(
          actual,
          `[${tc.name}] expected meta.${fieldPath} = ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
        ).toEqual(expected);
        break;
      }

      case "responseStatus": {
        const expected = Number(assertion.expected);
        if (result.error) {
          // A statusless BasecampError is a failure of this assertion, not a
          // pass: composite verdicts (SPEC §18) are BasecampErrors with no
          // httpStatus by design, so skipping the comparison when the status is
          // absent would make every such case vacuously green.
          if (result.error instanceof BasecampError && result.error.httpStatus !== expected) {
            throw new Error(
              `[${tc.name}] expected response status ${expected}, got ${result.error.httpStatus}`,
            );
          }
        } else if (expected >= 400) {
          throw new Error(
            `[${tc.name}] expected error with status ${expected}, but operation succeeded`,
          );
        }
        break;
      }

      case "responseBody": {
        const fieldPath = assertion.path!;
        const expected = assertion.expected;
        if (result.result === undefined || result.result === null) {
          throw new Error(`[${tc.name}] expected responseBody.${fieldPath}, but no result returned`);
        }
        const { value: actual, present } = digPath(result.result, fieldPath);
        if (!present) {
          throw new Error(`[${tc.name}] expected responseBody.${fieldPath}, but field not present`);
        }
        if (sameInstant(expected, actual)) break;
        expect(
          actual,
          `[${tc.name}] expected responseBody.${fieldPath} = ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
        ).toEqual(expected);
        break;
      }

      default:
        throw new Error(
          `[${tc.name}] unknown assertion type: ${assertion.type}`,
        );
    }
  }
}

// =============================================================================
// Load and run tests
// =============================================================================

/**
 * Fails loudly when a test case the TS runner would actually run carries an
 * integer above 2^53. JSON.parse has already rounded such a literal by the
 * time this runs (deliberately — waiver 1B.6), and installMockHandlers
 * serializes the rounded value back onto the wire, so a summary-shaped
 * assertion on a big id would compare rounded-vs-rounded and spuriously pass
 * for TS while every other runner compares true values. A parsed integer that
 * is integral but not safe can only have come from such a literal, so walking
 * the parsed tree flags exactly the dangerous class — digit runs inside
 * strings never trip it.
 *
 * The exemption is keyed to TS_SDK_SKIPS per case, not to a fixture file: a
 * case is exempt only while the TS runner skips it (the roster is kept
 * per-line in sync with SPEC §19), so a runnable case added next to
 * integer-precision.json's skipped one is still scanned.
 */
function assertNoUnsafeIntegers(node: unknown, filename: string, at: string): void {
  if (typeof node === "number") {
    if (Number.isInteger(node) && !Number.isSafeInteger(node)) {
      throw new Error(
        `${filename}: integer above Number.MAX_SAFE_INTEGER at ${at}. ` +
          "JSON.parse has already rounded it (waiver 1B.6), so any assertion " +
          "on it would be rounded-vs-rounded and vacuously green for TS. " +
          "Add the case to TS_SDK_SKIPS with its waiver, or assert on a " +
          "string form.",
      );
    }
  } else if (Array.isArray(node)) {
    node.forEach((v, i) => assertNoUnsafeIntegers(v, filename, `${at}[${i}]`));
  } else if (typeof node === "object" && node !== null) {
    for (const [k, v] of Object.entries(node)) {
      assertNoUnsafeIntegers(v, filename, `${at}.${k}`);
    }
  }
}

function loadTestSuites(): { filename: string; tests: TestCase[] }[] {
  const files = fs
    .readdirSync(TESTS_DIR)
    .filter((f) => f.endsWith(".json"))
    .sort();

  return files
    .map((filename) => {
      const content = fs.readFileSync(path.join(TESTS_DIR, filename), "utf-8");
      // Rounds integer literals above 2^53 as every JSON.parse does — kept
      // deliberately, per waiver 1B.6; the load-time guard below is what
      // keeps that rounding from silently falsifying a future fixture.
      const all = JSON.parse(content) as TestCase[];
      for (const tc of all) {
        if (!TS_SDK_SKIPS.has(tc.name)) {
          assertNoUnsafeIntegers(tc, filename, `"${tc.name}"`);
        }
      }
      // Live tests are owned by live-runner.test.ts. Drop them here so they
      // never reach installMockHandlers / MSW.
      const tests = all.filter((tc) => isMockMode(tc.mode));
      return { filename, tests };
    })
    .filter((suite) => suite.tests.length > 0);
}

/**
 * Determine whether retry should be enabled for a given test case.
 *
 * Retry tests, idempotency tests, and network-retry tests need retry enabled.
 * Status-code tests generally need retry disabled to avoid interference,
 * except for the 429-retries-exhausted test which requires retry.
 *
 * A case carrying configOverrides.maxRetries decides for itself and wins over
 * every rule below. TypeScript exposes no numeric cap by design (SPEC §2
 * validation step 4) — its loop is driven by the per-operation retry.max
 * ceiling — so the cap maps onto the on/off knob that IS its spelling of the
 * same contract.
 *
 * The cutoff is `> 1`, not `> 0`, because the key is a TOTAL attempt count: 0
 * and 1 both mean exactly one attempt, and "one attempt" is what
 * enableRetry: false spells here. Mapping 1 to enabled would hand this runner
 * the per-operation ceiling of 2-3 attempts while the four numeric SDKs made
 * exactly one — a fixture producing contradictory results across the matrix
 * from a single declared cap. A cap above 1 only re-asserts the default policy
 * here; an exact attempt count constrains the numeric SDKs, not this one.
 */
function shouldEnableRetry(tc: TestCase, filename: string): boolean {
  const cap = tc.configOverrides?.maxRetries;
  if (cap != null) {
    return cap > 1;
  }

  if (
    filename === "retry.json" ||
    filename === "idempotency.json" ||
    filename === "network-retry.json" ||
    filename === "downloads.json" ||
    filename === "request_options.json" ||
    filename === "idempotency_key.json" ||
    filename === "recordings_filing_wait.json"
  ) {
    // network-retry.json's CreateTodo safety case must run retry-ENABLED so it
    // actually proves the SDK doesn't re-send a non-idempotent POST on a network
    // error (with retry off, the requestCount:1 assertion would be vacuous).
    // downloads.json exercises the hop-1 retry policy (SPEC §14), and its
    // no-retry cases (500, redirect-no-Location) stay single-attempt because
    // those failures are outside the declared retry set, not because retry is
    // disabled. request_options.json pins that options reach every retry
    // attempt, so its 503-then-200 case needs the retry it asserts on.
    // idempotency_key.json pins that a create on an honoured origin retries
    // and one on an origin not known to honour keys is attempted once, and
    // when the probe goes out, which only means something with retry on.
    // recordings_filing_wait.json pins the same two answers for a copy's start.
    return true;
  }

  if (filename === "status-codes.json") {
    // The "429 Rate Limit error is surfaced after retries exhausted" test
    // needs retry enabled so the SDK exhausts retries and surfaces the 429.
    if (tc.tags?.includes("rate-limit") && tc.mockResponses.length > 1) {
      return true;
    }
    return false;
  }

  if (filename === "error-mapping.json") {
    // Rate-limit tests need retry to exhaust attempts
    if (tc.tags?.includes("rate-limit") && tc.mockResponses.length > 1) {
      return true;
    }
    return false;
  }

  // Path and pagination tests don't need retry
  return false;
}

// Generate test suites dynamically from JSON definitions
const suites = loadTestSuites();

// Case census (#602) — see case-census.ts. The other five runners compare
// passed+failed+skipped against the census after their run loop; vitest owns
// that accounting here, so the equivalent claim is that every non-live fixture
// case became a registered `it`. `it.skip` cases still count: they are
// registered and reported, which is what distinguishes them from a case dropped
// at load and printed nowhere.
describe("conformance case census", () => {
  const registered = suites.reduce((total, suite) => total + suite.tests.length, 0);

  it("registers every non-live fixture case", () => {
    expect(caseCountFailure(registered, countNonLiveCases(TESTS_DIR))).toBeNull();
  });

  // The exclusion set for the cross-runner gate (#602). Derived from the SAME
  // roster the `it.skip` branch below consults, so the manifest cannot claim a
  // different set than the run registered — and restricted to cases actually
  // loaded, so a stale TS_SDK_SKIPS entry for a deleted fixture does not
  // contribute a phantom exclusion.
  it("writes its execution manifest", () => {
    const excluded = suites.flatMap((suite) =>
      suite.tests
        .filter((tc) => TS_SDK_SKIPS.has(tc.name))
        .map((tc) => ({
          file: suite.filename,
          name: tc.name,
          reason: TS_SDK_SKIPS.get(tc.name)!,
        })),
    );

    writeExecutionManifest(
      "typescript",
      registered,
      registered - excluded.length,
      excluded,
      path.resolve(__dirname, "../../manifests"),
    );
  });
});

// The foreign origin's wiring, which no fixture can show is live: both cases
// that use it assert zero or at most one foreign request, so a counter that
// never moved, or a foreign request that escaped MSW, would pass them.
describe("foreign mock origin", () => {
  const wiringCase = (mockResponses: MockResponse[], assertions: Assertion[] = []): TestCase => ({
    name: "foreign origin wiring",
    operation: "ListProjects",
    mockResponses,
    assertions,
  });
  const apiOrigin = new URL(`http://localhost:9876/${TEST_ACCOUNT_ID}`).origin;

  it("answers the foreign origin from the shared queue and counts it", async () => {
    const tracker = installMockHandlers(
      wiringCase([
        { status: 200, body: [{ id: 1 }] },
        { status: 200, body: [{ id: 2 }] },
      ]),
    );
    expect(tracker.foreignOrigin).not.toBe(apiOrigin);
    const first = await fetch(`${apiOrigin}/a.json?page=2`);
    expect(await first.json()).toEqual([{ id: 1 }]);
    const second = await fetch(`${tracker.foreignOrigin}/b.json?page=`);
    expect(await second.json()).toEqual([{ id: 2 }]);
    expect(tracker.requestCount()).toBe(2);
    expect(tracker.requestPaths()).toEqual(["/a.json", "/b.json"]);
    expect(tracker.foreignRequestCount()).toBe(1);
    expect(checkRequestQueryAbsent(tracker.requestQueries(), "page", 1)).toBeDefined();
    expect(() =>
      checkAssertions(
        wiringCase([], [{ type: "foreignRequestCount", expected: 0 }]),
        tracker,
        {},
      ),
    ).toThrow(/foreign origin/);
    checkAssertions(wiringCase([], [{ type: "foreignRequestCount", max: 1 }]), tracker, {});
  });

  it("sends a followed redirect to the foreign origin through the same queue", async () => {
    const tracker = installMockHandlers(
      wiringCase([
        { status: 302, headers: { Location: "{{foreignOrigin}}/moved.json" } },
        { status: 200, body: [{ id: 3 }] },
      ]),
    );
    const response = await fetch(`${apiOrigin}/start.json`);
    expect(await response.json()).toEqual([{ id: 3 }]);
    expect(response.url).toBe(`${tracker.foreignOrigin}/moved.json`);
    expect(tracker.requestCount()).toBe(2);
    expect(tracker.foreignRequestCount()).toBe(1);
  });

  // Checked before dispatch, so an errorRaised case cannot take the resolver's
  // error for the SDK's own.
  it("fails a case whose header carries an unresolved token before dispatch", () => {
    expect(() =>
      installMockHandlers(
        wiringCase(
          [{ status: 200, headers: { Link: '<{{foreignOrign}}/projects.json?page=2>; rel="next"' }, body: [] }],
          [{ type: "errorRaised" }],
        ),
      ),
    ).toThrow(/fixture error: mockResponses\[0\]\.headers\.Link/);
  });

  it("fails an unknown assertion type", () => {
    const tracker = installMockHandlers(wiringCase([]));
    expect(() =>
      checkAssertions(wiringCase([], [{ type: "noSuchAssertion" }]), tracker, {}),
    ).toThrow(/unknown assertion type: noSuchAssertion/);
  });
});

describe("prior calls", () => {
  it("carry every field the prior call names, its queryParams among them, and the case's config", () => {
    const prior: PriorCall = {
      operation: "ListProjects",
      method: "GET",
      path: "/{accountId}/projects.json",
      pathParams: { accountId: 1 },
      queryParams: { status: "archived" },
      requestBody: { name: "x" },
      requestOptions: { headers: { "X-Trace": "1" } },
    };
    const tc: TestCase = { name: "a case", operation: "GetProject", mockResponses: [], assertions: [], configOverrides: { maxPages: 2 } };
    const sub = priorCase(tc, prior, 0);
    expect(sub).toMatchObject({ ...prior, configOverrides: { maxPages: 2 }, mockResponses: [], assertions: [] });
    expect(sub.name).toBe(`${tc.name} (prior call 1, ListProjects)`);
  });
});

for (const { filename, tests } of suites) {
  describe(`conformance/${filename}`, () => {
    for (const tc of tests) {
      if (TS_SDK_SKIPS.has(tc.name)) {
        it.skip(`${tc.name} (${TS_SDK_SKIPS.get(tc.name)!})`, () => {});
        continue;
      }

      it(tc.name, async () => {
        const enableRetry = shouldEnableRetry(tc, filename);
        const tracker = installMockHandlers(tc);

        // If configOverrides.baseUrl is set, use it for client construction.
        // The SDK may throw at construction time (e.g., HTTPS enforcement).
        const baseUrl = tc.configOverrides?.baseUrl
          ?? `http://localhost:9876/${TEST_ACCOUNT_ID}`;

        let result: OperationOutcome;
        let executed = false;
        let priorFailure: string | undefined;
        let ownStart = 0;
        try {
          const client = createBasecampClient({
            accountId: TEST_ACCOUNT_ID,
            accessToken: "conformance-test-token",
            baseUrl,
            enableRetry,
            maxPages: tc.configOverrides?.maxPages,
            // Passed through the SDK's own option. MSW intercepts by the
            // base URL's origin, so a listed host that does not resolve
            // (a nip.io LAN name) still reaches the mock.
            ...(tc.configOverrides?.developmentHttpHosts
              ? { developmentHttpHosts: tc.configOverrides.developmentHttpHosts }
              : {}),
            ...(tc.configOverrides?.webOrigins
              ? {
                  webOrigins: tc.configOverrides.webOrigins.map((entry) =>
                    entry.replaceAll("{{foreignOrigin}}", () => tracker.foreignOrigin)),
                }
              : {}),
            ...(tc.configOverrides?.cacheEnabled ? { enableCache: true } : {}),
            // The probe transport only where a case (or a prior call) carries
            // request options; every other case keeps the default transport.
            ...(tc.requestOptions || tc.priorCalls?.some((p) => p.requestOptions)
              ? { fetch: probeTransport }
              : {}),
          });

          // Prior calls on the same client, in order (SPEC §19). One that
          // fails is a fixture error, raised outside this try so it never
          // becomes the case's result.
          for (const [position, prior] of (tc.priorCalls ?? []).entries()) {
            const sub = priorCase(tc, prior, position);
            const before = tracker.requestCount();
            const outcome = await executeOperation(client, sub);
            priorFailure ??= requestOptionsForwarding.check(sub);
            if (outcome.error) {
              priorFailure ??= `[${tc.name}] fixture error: prior call ${position + 1} (${prior.operation}) failed: ${outcome.error.name}: ${outcome.error.message}`;
            }
            const methods = tracker.requestMethods();
            if (prior.method && methods.length > before && methods[before] !== prior.method.toUpperCase()) {
              priorFailure ??= `[${tc.name}] prior call ${position + 1} (${prior.operation}) expected method ${prior.method.toUpperCase()}, got ${methods[before]}`;
            }
            if (priorFailure) break;
          }
          ownStart = tracker.requestCount();

          executed = priorFailure === undefined;
          if (executed) result = await executeOperation(client, tc);
          else result = {};
        } catch (err) {
          if (err instanceof BasecampError) {
            result = { error: err, httpStatus: err.httpStatus };
          } else if (err instanceof Error) {
            result = { error: err };
          } else {
            result = { error: new Error(String(err)) };
          }
        }

        if (priorFailure) throw new Error(priorFailure);
        const unforwarded = executed ? requestOptionsForwarding.check(tc) : undefined;
        if (unforwarded) throw new Error(unforwarded);

        checkAssertions(tc, tracker, result, ownStart);
      }, caseTimeoutMs(tc));
    }
  });
}
