/**
 * Base service class for Basecamp API services.
 *
 * Provides shared functionality for all service classes including:
 * - Error handling with typed BasecampError
 * - Hooks integration for observability
 * - Request/response processing
 * - Automatic pagination via Link headers
 *
 * @example
 * ```ts
 * export class TodosService extends BaseService {
 *   async list(projectId: number, todolistId: number): Promise<ListResult<Todo>> {
 *     return this.requestPaginated(
 *       { service: "Todos", operation: "List", resourceType: "todo", isMutation: false, projectId },
 *       () => this.client.GET("/buckets/{projectId}/todolists/{todolistId}/todos.json", {
 *         params: { path: { projectId, todolistId } },
 *       })
 *     );
 *   }
 * }
 * ```
 */

import type { BasecampHooks, OperationInfo, OperationResult } from "../hooks.js";
import {
  BasecampError,
  errorFromParsedBody,
  errorFromResponse,
  idempotencyKeyOf,
  keyedBodyFailure,
  malformedResponse,
  parseRetryAfter,
  truncateErrorMessage,
} from "../errors.js";
import metadata from "../generated/metadata.js";
import { PERSON_ID_SITES } from "../generated/person-id-sites.js";
import { ListResult, parseOptionalTotalCount, parseTotalCount, type Page, type PaginationOptions } from "../pagination.js";
import { personIdNumber, scanPersonId } from "../person-id.js";
import { parseNextLink, resolveURL, isSameOrigin, DEFAULT_MAX_PAGES, assertValidMaxPages } from "../pagination-utils.js";
import { saturatingBackoff, timerSafeDelayMs } from "../retry.js";
import { bindRequestBody, clientBase, hookError, isRequestBody, openBody, usesExecutor, type RequestBody } from "../executor.js";
import type { WirePaths } from "../wire-paths.js";
import type createClient from "openapi-fetch";
import type { Middleware } from "openapi-fetch";
import {
  applyRequestOptions,
  bindOperation,
  requestCallInit,
  refuseConfigureUnderExecutor,
  snapshotRequestOptions,
  withPageWalkValue,
  withoutPageWalk,
  type RequestCallInit,
  type RequestOptions,
} from "../request-options.js";
import { policyOf } from "../cache.js";
import { WalkSession, pageWalksFor } from "../page-walk.js";
import { linkContextOf, validateLink } from "../links.js";
import { createDefaultTransport } from "../redirect.js";
import type { LinkKind } from "../generated/links.js";

/**
 * Raw client type from openapi-fetch, over WirePaths (see wire-paths.ts for why
 * open enums are plain strings at this layer).
 */
export type RawClient = ReturnType<typeof createClient<WirePaths>>;

/**
 * openapi-fetch's view of a response model: its `Readable<T>`
 * (openapi-typescript-helpers), which strips `$Write` members, restated for a
 * schema generated without read/write markers, so it is structurally the same
 * type and needs no import from a transitive dependency.
 *
 * For a marker-free model it is the model itself, except at a branded link
 * member (SPEC section 24): a `string & { brand }` is an object to the
 * mapping, which turns it into a plain object type that is no longer a
 * string. Generated methods therefore name their declared model and accept
 * this view of it (the second overloads of {@link BaseService.request} and
 * {@link BaseService.requestPaginated}); the JSON at runtime is the same.
 */
export type ResponseView<T> = T extends (infer E)[]
  ? ResponseView<E>[]
  : T extends object
    ? { [K in keyof T as K]: ResponseView<T[K]> }
    : T;

/**
 * Response type from openapi-fetch methods.
 */
export interface FetchResponse<T> {
  data?: T;
  error?: unknown;
  response: Response;
}

/**
 * Waits out a backoff, rejecting with the signal's reason if the caller's
 * per-call signal (SPEC §13 request options) aborts first.
 */
export function sleepUnlessAborted(ms: number, signal: AbortSignal | undefined): Promise<void> {
  if (!signal) return new Promise((resolve) => setTimeout(resolve, ms));
  return new Promise((resolve, reject) => {
    if (signal.aborted) {
      reject(signal.reason);
      return;
    }
    const onAbort = () => {
      clearTimeout(timer);
      reject(signal.reason);
    };
    const timer = setTimeout(() => {
      signal.removeEventListener("abort", onAbort);
      resolve();
    }, ms);
    signal.addEventListener("abort", onAbort, { once: true });
  });
}

/**
 * True when the caller pinned a single page (SPEC section 8).
 *
 * A positive `page` is a selector, not a starting offset: the operation issues
 * exactly one request and never follows `Link: rel="next"`. Absent, 0, and
 * negative all mean "walk the collection".
 */
function isPageSelected(opts?: PaginationOptions): boolean {
  return typeof opts?.page === "number" && opts.page > 0;
}

/**
 * Builds the ListResult for a pinned page.
 *
 * `truncated` still answers "were there more items than these": true when the
 * selected page carried a next link, or when the maxItems cap dropped items
 * from it.
 */
function selectedPageResult<T>(
  response: Response,
  items: T[],
  totalCount: number,
  maxItems: number | undefined,
): ListResult<T> {
  const capped = maxItems !== undefined && maxItems > 0 && items.length > maxItems;
  const truncated = capped || parseNextLink(response.headers.get("Link")) !== null;
  return new ListResult(
    capped ? items.slice(0, maxItems) : items,
    { totalCount, truncated },
  );
}

/**
 * Rewrites one Person-shaped object's string `id` in place.
 *
 * This is `coercePersonID` (`go/pkg/basecamp/normalize.go:38-68`), outcome for
 * outcome, over the one rule in `../person-id.js` — Go's
 * `strconv.ParseInt(s, 10, 64)`:
 *
 * - it reads a number: write the number, no `system_label` (`:58`)
 * - SYNTAX ("basecamp", " 7", "12.0", "1e3"): id `0`, the raw string kept as
 *   `system_label` (`:66-67`) — Go's non-numeric sentinel
 * - RANGE ("9223372036854775808"): leave the string exactly as it arrived
 *   (`:62-63`), so whoever reads it refuses rather than inventing an id
 *
 * An object whose `id` is already a number, or absent, is left alone — which is
 * also what makes this IDEMPOTENT, and both passes below depend on that.
 *
 * The `^-?\d+$` + `Number.isSafeInteger` pair this replaces was wrong at both
 * ends. It refused the leading `+` that `ParseInt` takes, so `"+7"` — a real
 * person — became the sentinel. And it collapsed EVERY id past
 * `Number.MAX_SAFE_INTEGER` to `id: 0` with a `system_label`: range errors and
 * genuine large ids alike, which is to say it turned people into LocalPerson,
 * silently, in the shape callers trust. Measured against the reference, 26 of
 * the 74 corpus rows in `tests/helpers/person-id-corpus.ts` disagreed with Go
 * (25 of them on the id itself; `"+0"` agreed on `0` and added a spurious
 * label). The 11 that remain are the unrepresentable-value rows
 * {@link personIdNumber} argues about.
 */
function coercePersonId(rec: Record<string, unknown>): void {
  if (typeof rec.id !== "string") return;
  const idStr = rec.id;
  const scan = scanPersonId(idStr);
  if (scan.kind === "syntax") {
    // Go's non-numeric sentinel, with the label the id came in as.
    rec.system_label = idStr;
    rec.id = 0;
  } else if (scan.kind === "value") {
    const id = personIdNumber(scan.value);
    // `undefined` is an id Go read and a `number` cannot hold. Leaving the
    // string is the RANGE treatment, for the reason at personIdNumber: a
    // rounded id names a different person and `0` names the system actor,
    // while the digits, left alone, name whoever they always named.
    if (id !== undefined) rec.id = id;
  }
  // RANGE: nothing. The string stays put and the caller refuses it.
}

/** A JSON object — what Go's `.(map[string]any)` assertion accepts, and no array. */
function isJSONObject(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

/**
 * The keys Go's positional pass finds a person under, with the shape each holds.
 *
 * These are `normalizeEmbeddedPersonIds`'s two (`go/pkg/basecamp/normalize.go:83-104`)
 * and nothing else, and the pass runs only on {@link EMBEDDED_PERSON_SERVICES}.
 * `tests/services/person-id-normalization.test.ts` pins both halves.
 *
 * THIS REPLACED A WIDER SET, and the reason is worth keeping. Go has two ways a
 * person id becomes a number: this normalizer, on the wrapper paths whose
 * `basecamp.Person.ID` is a plain `int64`; and its decoder, because
 * `generated.Person.Id` is `types.FlexibleInt64`, so every other `Person`-typed
 * field converts at read time. TypeScript has no decoder, so the set was
 * briefly widened to all twelve keys the spec types as `Person` — `assignees`,
 * `subscribers`, `completion_subscribers` among them — to stand in for both.
 *
 * The derivation was right and the application was not. The keys were matched
 * by NAME at any depth in every response, and a name that is `Person`-valued on
 * one schema is not on every other: `creator`, `participants`, `assignees` and
 * `person` also hold people whose id is a plain `int64` in the reference
 * (`UpcomingSchedulePerson`, `MyAssignmentAssignee`, `OutOfOfficePerson`). A
 * string there is a decode error in Go, and this turned it into the system
 * actor. See {@link normalizeEmbeddedPersonIds} for the six sites.
 *
 * The arity is honoured because Go's type assertions carry it: the wrapper pass
 * asserts `.(map[string]any)` for the creator and `[]any` for participants
 * (`:85-95`), so a `creator` that is not an object is not a person.
 */
export const EMBEDDED_PERSON_KEYS: ReadonlyMap<string, "object" | "array"> = new Map([
  ["creator", "object"],
  ["participants", "array"],
] as const);

/**
 * The services whose responses Go runs the positional pass over.
 *
 * `normalizeEmbeddedPeopleJSON` is a FUNCTION in the reference, not a layer, and
 * it is called from exactly two places: `gauges.go:171` and
 * `my_notifications.go:171,281,296`. Matching that is the whole point — see
 * {@link normalizeEmbeddedPersonIds}.
 */
const EMBEDDED_PERSON_SERVICES: ReadonlySet<string> = new Set(["Gauges", "MyNotifications"]);

/**
 * Normalizes Person-shaped objects in API responses, by `personable_type`.
 *
 * The BC3 API conflates real Person records (numeric id) with system actors
 * like LocalPerson (symbolic id: "basecamp", "campfire"), and it serializes
 * person ids as strings in some payloads. This is Go's `normalizePersonIds`
 * (`go/pkg/basecamp/normalize.go:16-29`): any object at any depth carrying a
 * `personable_type` key, whatever its value, gets {@link coercePersonId}.
 *
 * The key's presence is the whole test, and it is a safe one to run on every
 * response: an object that declares itself personable IS the Person projection,
 * whose id is `FlexibleInt64` in the reference and therefore a number to every
 * caller. This pass predates the person-id work and its reach is unchanged by
 * it.
 *
 * The POSITIONAL pass is a separate function with a much smaller reach, for
 * reasons {@link normalizeEmbeddedPersonIds} sets out.
 */
function normalizePersonIds(obj: unknown): void {
  if (!obj || typeof obj !== "object") return;
  if (Array.isArray(obj)) {
    for (const item of obj) normalizePersonIds(item);
    return;
  }
  const rec = obj as Record<string, unknown>;
  if ("personable_type" in rec) coercePersonId(rec);
  for (const val of Object.values(rec)) {
    if (typeof val === "object" && val !== null) normalizePersonIds(val);
  }
}

/**
 * Coerces the string ids of people embedded under `creator` and `participants`.
 *
 * Go's `normalizeEmbeddedPersonIds` (`go/pkg/basecamp/normalize.go:83-104`),
 * with Go's reach: it runs ONLY where `normalizeEmbeddedPeopleJSON` is called,
 * which is `gauges.go:171` and `my_notifications.go:171,281,296` and nowhere
 * else. {@link EMBEDDED_PERSON_SERVICES} is that call list.
 *
 * It exists because the wrapper types on those two paths (Notification, Gauge,
 * GaugeNeedle) embed a `*Person` whose `ID` is a plain `int64`, and embedded
 * creator and participant people frequently omit `personable_type`, so the pass
 * above skips exactly the payloads this one exists to fix.
 *
 * WHY IT IS NOT WIDER, WHICH IS A CORRECTION. This walk briefly ran on every
 * response over a twelve-key set derived from the spec's `Person`-valued
 * fields, to stand in for the decoder TypeScript does not have. The derivation
 * was right and the APPLICATION was wrong: the keys were matched by NAME at any
 * depth, so a name that is `Person`-valued on one schema reached every other
 * schema that happens to use it. Three schemas have a person-shaped field under
 * one of these names whose id is a plain `int64` in the reference, so a string
 * there is a decode error in Go and became the SYSTEM ACTOR here:
 *
 * - `UpcomingSchedulePerson` — `UpcomingScheduleEntry.creator`, `.participants`,
 *   `UpcomingAssignable.assignees`, `UpcomingAssignableCompletion.creator`
 * - `MyAssignmentAssignee` — `MyAssignment.assignees`
 * - `OutOfOfficePerson` — `DisableOutOfOfficeOutput.person`
 *
 * A body the reference REFUSES outright read as person 0 with a `system_label`,
 * on the field that says who acted — a divergence in the accepting direction on
 * an identity field, which is the exact class this work exists to remove. It was
 * latent (BC3 sends integers at all six sites today) and it was still wrong, and
 * the rule it broke is the one that settles these: a port normalizes exactly
 * where the reference does, never wider.
 *
 * The gap that widening was covering is real and is NOT closed here: `assignees`,
 * `subscribers` and `completion_subscribers` carry string ids that Go's decoder
 * converts. That is decoder coverage rather than normalizer reach, and it is
 * closed by {@link decodeResponsePersonIds}, per operation at the generated
 * `FlexibleInt64` sites.
 */
function normalizeEmbeddedPersonIds(obj: unknown): void {
  if (!obj || typeof obj !== "object") return;
  if (Array.isArray(obj)) {
    for (const item of obj) normalizeEmbeddedPersonIds(item);
    return;
  }
  const rec = obj as Record<string, unknown>;
  for (const [key, val] of Object.entries(rec)) {
    // Go's type assertions skip anything else — a `creator: "me"` or a
    // `participants: {}` is not a person (`:85-95`), and neither is a list
    // element that is not an object.
    const arity = EMBEDDED_PERSON_KEYS.get(key);
    if (arity === "object") {
      if (isJSONObject(val)) coercePersonId(val);
    } else if (arity === "array" && Array.isArray(val)) {
      for (const element of val) {
        if (isJSONObject(element)) coercePersonId(element);
      }
    }
    if (typeof val === "object" && val !== null) normalizeEmbeddedPersonIds(val);
  }
}

/**
 * Both of the reference's passes, applied the way the reference applies them:
 * the `personable_type` pass to every response, the positional pass only on the
 * services Go calls `normalizeEmbeddedPeopleJSON` from.
 */
function normalizeResponsePersonIds(obj: unknown, service: string): void {
  normalizePersonIds(obj);
  if (EMBEDDED_PERSON_SERVICES.has(service)) normalizeEmbeddedPersonIds(obj);
}

/** `ParseInt`'s int64 bounds as doubles. `2^63 - 1` rounds to `2^63`; see {@link decodeFlexiblePersonId}. */
const INT64_MIN_DOUBLE = -(2 ** 63);
const INT64_MAX_DOUBLE = 2 ** 63;

/** Parsed {@link PERSON_ID_SITES} paths, split once per operation. */
const personIdSiteSegments = new Map<string, readonly (readonly string[])[]>();

function siteSegments(operation: string): readonly (readonly string[])[] | undefined {
  let segments = personIdSiteSegments.get(operation);
  if (segments === undefined) {
    const sites = Object.hasOwn(PERSON_ID_SITES, operation) ? PERSON_ID_SITES[operation] : undefined;
    if (sites === undefined) return undefined;
    segments = sites.map((site) => (site === "$" ? [] : site.split(".")));
    personIdSiteSegments.set(operation, segments);
  }
  return segments;
}

/**
 * Reads one person's `id` the way `types.FlexibleInt64.UnmarshalJSON` does
 * (`go/pkg/types/flexible_int64.go:27-65`), writing the result in place.
 *
 * - a string goes through {@link scanPersonId}: a value is written as the
 *   number (`:34-37`), SYNTAX writes `0` (`:46` — no `system_label`, which only
 *   the pre-decode normalizer adds), RANGE fails the read (`:43-44`). A value
 *   outside ±(2^53 − 1) leaves the string, the {@link personIdNumber} residual.
 * - a number must be an integer inside int64 (`:59-61`). `JSON.parse` has
 *   already rounded it, so `1024.0` and `1e3` are indistinguishable from `1024`
 *   and `1000`, and the one double both `2^63 − 1` and `2^63` round to is
 *   accepted rather than refusing a real int64 Go reads.
 * - `null`, a boolean, an array or an object is not an int64 and fails the read
 *   (`:56-61`).
 */
function decodeFlexiblePersonId(person: Record<string, unknown>, operation: string, site: string, scope: DecodeScope): void {
  const id = person.id;
  // A plain `int64` field reads JSON null as 0 without error; left as null here,
  // the same representation residual as an absent id. See {@link DecodeScope}.
  if (id === null && scope.nullIdReadsZero) return;
  if (typeof id === "string") {
    const scan = scanPersonId(id);
    if (scan.kind === "syntax") {
      person.id = 0;
      return;
    }
    if (scan.kind === "value") {
      const value = personIdNumber(scan.value);
      if (value !== undefined) person.id = value;
      return;
    }
    throw malformedPersonId(operation, site, id, "overflows int64");
  }
  if (typeof id === "number" && Number.isInteger(id) && id >= INT64_MIN_DOUBLE && id <= INT64_MAX_DOUBLE) {
    return;
  }
  throw malformedPersonId(operation, site, id, "is not a valid int64");
}

function malformedPersonId(operation: string, site: string, id: unknown, why: string): BasecampError {
  return malformedResponse(
    `${operation} returned a person id at ${site} that ${why}: ${JSON.stringify(id)}`,
    "The reference SDK refuses this response when it decodes the person id; it is not retryable.",
  );
}

function decodeSite(
  node: unknown,
  segments: readonly string[],
  index: number,
  operation: string,
  site: string,
  scope: DecodeScope,
): void {
  // The last `[]` of an array site is the list of people, handled below, so the
  // walk stops one segment short of it.
  const arraySite = segments.length > 0 && segments[segments.length - 1] === "[]";
  const end = arraySite ? segments.length - 1 : segments.length;
  if (index === end) {
    if (arraySite) {
      if (!Array.isArray(node)) return;
      for (const person of node) {
        if (isJSONObject(person) && Object.hasOwn(person, "id")) decodeFlexiblePersonId(person, operation, site, scope);
      }
    } else if (isJSONObject(node) && Object.hasOwn(node, "id")) {
      decodeFlexiblePersonId(node, operation, site, scope);
    }
    return;
  }
  const segment = segments[index]!;
  if (segment === "[]") {
    if (Array.isArray(node)) for (const element of node) decodeSite(element, segments, index + 1, operation, site, scope);
  } else if (segment === "{}") {
    if (isJSONObject(node)) for (const value of Object.values(node)) decodeSite(value, segments, index + 1, operation, site, scope);
  } else if (isJSONObject(node) && Object.hasOwn(node, segment)) {
    decodeSite(node[segment], segments, index + 1, operation, site, scope);
  }
}

/**
 * The one typed decode Go performs on a person id, at the fields Go performs it.
 *
 * `generated.Person.Id` is `types.FlexibleInt64`, and every generated Go service
 * decodes its body through `Parse<Op>Response`, so an untagged `creator` of
 * `{"id": "7"}` on a comment is `7` in Go. This SDK has no decoder, and after
 * the pre-decode normalizer it was still the string `"7"` in a field typed
 * `number` (SPEC.md section 10, "Person Ids Off the Wire").
 *
 * The sites are {@link PERSON_ID_SITES}, generated per OPERATION from the
 * `x-go-type` marker on `Person.id` — not by key name, which is what reached
 * `UpcomingSchedulePerson`, `MyAssignmentAssignee` and `OutOfOfficePerson`
 * (plain `int64` in Go) when the normalizer was widened. An operation with no
 * entry is left exactly as the normalizer left it.
 *
 * Runs AFTER the normalizer on the same body, which keeps both idempotent: an id
 * the normalizer converted is a number here, and one it left (RANGE) is refused
 * here, as Go's decoder refuses it. A person that is `null`, not an object, or
 * has no `id` is left alone: Go zero-fills or refuses it as part of a
 * whole-body decode this SDK does for no field.
 */
function decodeResponsePersonIds(body: unknown, operation: string, scope: DecodeScope = {}): void {
  const segments = siteSegments(operation);
  if (segments === undefined) return;
  const sites = PERSON_ID_SITES[operation]!;
  const prefix = scope.wrappedKey === undefined ? undefined : `${scope.wrappedKey}.`;
  segments.forEach((path, i) => {
    const site = sites[i]!;
    if (prefix !== undefined && !site.startsWith(prefix)) return;
    decodeSite(body, path, 0, operation, site, scope);
  });
}

/**
 * How much of a FOLLOWED page Go decodes, which is less than page 1.
 *
 * Page 1 of every generated read goes through `Parse<Op>Response`, whole. The
 * pages after it do not, and the difference is Go SDK behaviour rather than
 * schema, so it is written out here instead of generated:
 *
 * - `wrappedKey`: a wrapped listing's followed page is read as
 *   `struct{ Events []json.RawMessage }` and each event decoded as
 *   `generated.TimelineEvent` (`go/pkg/basecamp/timeline.go:445-458`); the
 *   page's other keys (`person`) are never read. Only sites under the key apply.
 * - `nullIdReadsZero`: see {@link PLAIN_INT64_FOLLOWED_PAGE_OPERATIONS}.
 */
interface DecodeScope {
  readonly wrappedKey?: string;
  readonly nullIdReadsZero?: boolean;
}

/**
 * The operations whose followed-page items Go decodes into HAND-WRITTEN types
 * after the positional normalizer — `Gauge`, `GaugeNeedle`, `Notification` —
 * whose `Person.ID` is a plain `int64` (`go/pkg/basecamp/todos.go:77-78`), not
 * `FlexibleInt64`: `gauges.go:236-241`, `gauges.go:307-312`,
 * `my_notifications.go:266-268,295-304`. A plain `int64` refuses what
 * `FlexibleInt64` refuses once the normalizer has run, with one exception —
 * JSON `null`, which `encoding/json` leaves at 0 without error. Page 1 of these
 * still goes through `Parse<Op>Response`, where `null` is refused.
 */
const PLAIN_INT64_FOLLOWED_PAGE_OPERATIONS: ReadonlySet<string> = new Set(["ListGauges", "ListGaugeNeedles", "GetBubbleUps"]);

/**
 * Everything a generated read does to a decoded body's person ids, in Go's
 * order: the pre-decode normalizer, then the `FlexibleInt64` decode.
 */
function processResponsePersonIds(body: unknown, info: Pick<OperationInfo, "service" | "operation">): void {
  normalizeResponsePersonIds(body, info.service);
  decodeResponsePersonIds(body, info.operation);
}

/**
 * The same, for a page reached by following `Link: rel="next"`: the kept items
 * of a bare-array page, or a wrapped page. See {@link DecodeScope}.
 */
function processFollowedPagePersonIds(
  body: unknown,
  info: Pick<OperationInfo, "service" | "operation">,
  wrappedKey?: string,
): void {
  normalizeResponsePersonIds(body, info.service);
  decodeResponsePersonIds(body, info.operation, {
    wrappedKey,
    nullIdReadsZero: PLAIN_INT64_FOLLOWED_PAGE_OPERATIONS.has(info.operation),
  });
}

/**
 * Whether a rejection denotes invalid JSON rather than a failed read.
 *
 * `response.json()` rejects for two unrelated reasons, and only one of them is
 * a malformed body: the bytes arrived and would not parse (SyntaxError), or the
 * bytes never finished arriving — a socket reset or a decompression failure
 * (TypeError), an aborted read (AbortError). Those are transport failures and
 * keep their own semantics.
 *
 * Matched on `name`, not `instanceof`, and the engines force that rather than
 * merely permitting it: Node/undici rejects with a real `SyntaxError`, but
 * WebKit rejects with a **DOMException** named "SyntaxError", which
 * `instanceof SyntaxError` answers `false` for. Narrowing by constructor would
 * classify nothing in Safari and let every malformed body escape there — and
 * excluding DOMException, to keep a DOMException named "SyntaxError" from
 * matching, would break exactly the engine that produces one. A cross-realm
 * error is the third case the name survives and `instanceof` does not, which is
 * why the OAuth device flow matches AbortError the same way. Nothing else
 * `response.json()` can reject with is named "SyntaxError".
 */
function isJsonSyntaxError(err: unknown): err is SyntaxError {
  return typeof err === "object" && err !== null && (err as { name?: unknown }).name === "SyntaxError";
}

/**
 * `init` with one more per-request middleware, which hands `seen` the
 * response the transport answered with, before openapi-fetch reads its body.
 * Added last, so its onResponse runs first, on the transport's own Response.
 */
function watchAnswer(init: RequestCallInit | undefined, seen: (response: Response) => void): RequestCallInit {
  const watch: Middleware = {
    onResponse({ response }) {
      seen(response);
      return undefined;
    },
  };
  return { ...init, middleware: [...(init?.middleware ?? []), watch] };
}

/**
 * The next page's URL from a response's `Link: rel="next"`, or null when it
 * names none: the target resolved against `answeredUrl` and required to be
 * same-origin with `originUrl`, else the walk's cross-origin `api_error`.
 *
 * The one next-link step of SPEC section 8: the walk's follow loops and the
 * page reads both call it, so they cannot disagree about what the next page is.
 */
function nextPageUrl(response: Response, answeredUrl: string, originUrl: string): string | null {
  const rawNextUrl = parseNextLink(response.headers.get("Link"));
  if (!rawNextUrl) return null;

  const nextUrl = resolveURL(answeredUrl, rawNextUrl);
  if (!isSameOrigin(nextUrl, originUrl)) {
    throw new BasecampError(
      "api_error",
      `Pagination Link header points to different origin: ${nextUrl}`,
    );
  }
  return nextUrl;
}

/**
 * The next link of a page that was REQUESTED at `requestedUrl`: resolved
 * against the URL that answered (after any redirect the transport followed)
 * and origin-checked against `requestedUrl`, never the post-redirect URL.
 * A synthesized response (a cache hit, a stubbed fetch) can carry no URL; the
 * request's own URL is then the one it answered.
 */
function followedNextUrl(response: Response, requestedUrl: string): string | null {
  return nextPageUrl(response, response.url || requestedUrl, requestedUrl);
}

/**
 * A Page over `items`, frozen along with its items array: a page is a
 * snapshot of one response, so neither it nor its item list is mutable
 * through it. Always an object, so never falsy, even with no items.
 */
function makePage<T>(items: T[], next: string | null, totalCount: number | null): Page<T> {
  return Object.freeze({ items: Object.freeze(items), next, totalCount, hasNext: next !== null });
}

/**
 * Checks a caller-held page continuation before anything is sent (SPEC section
 * 8, "Single-Page Reads" step 2): it must parse as an absolute URL and be
 * same-origin with the configured base URL, so a tampered or foreign
 * continuation never receives credentials. Every refusal is a `usage` error.
 */
function continuationTarget(continuation: string, configuredBaseUrl: string, route: PageRoute): URL {
  let url: URL;
  try {
    url = new URL(continuation);
  } catch {
    throw new BasecampError(
      "usage",
      `Page continuation is not an absolute URL: ${truncateErrorMessage(continuation)}`,
      { hint: "Pass the next string of an earlier Page unchanged." },
    );
  }
  if (!url.host) {
    throw new BasecampError(
      "usage",
      `Page continuation has no host: ${truncateErrorMessage(continuation)}`,
      { hint: "Pass the next string of an earlier Page unchanged." },
    );
  }
  if (!configuredBaseUrl) {
    throw new BasecampError(
      "usage",
      "Cannot follow a page continuation: this service has no configured base URL to check its origin against",
      { hint: "Use a service from createBasecampClient(), or pass baseUrl when constructing it." },
    );
  }
  if (!isSameOrigin(url.href, configuredBaseUrl)) {
    throw new BasecampError(
      "usage",
      `Page continuation is not on the configured origin: ${truncateErrorMessage(continuation)}`,
      { hint: "A continuation is only valid on the client that produced it." },
    );
  }
  const expected = firstRequestPath(configuredBaseUrl, route);
  if (url.pathname !== expected) {
    throw new BasecampError(
      "usage",
      `Page continuation is for another list: its path ${truncateErrorMessage(url.pathname)} is not this call's ${expected}`,
      { hint: "Pass a continuation back with the same path parameters (account, project, list) that produced it." },
    );
  }
  return url;
}

/**
 * The route of a page sibling's first request: the openapi-fetch path template
 * and the path parameters it fills, exactly as the sibling's own request sends
 * them.
 */
export interface PageRoute {
  path: string;
  params: Record<string, string | number>;
}

/**
 * The URL path a page sibling's first request goes to (SPEC section 8, step
 * 2c): the route's template filled as openapi-fetch's default path serializer
 * fills a simple-style parameter (`encodeURIComponent`), appended to the
 * configured base URL, which carries the account, then parsed so it compares
 * in the same form as the continuation's `pathname`. The base URL loses one
 * trailing slash, as openapi-fetch's removeTrailingSlash does to the request.
 */
function firstRequestPath(configuredBaseUrl: string, route: PageRoute): string {
  const filled = route.path.replace(/\{([^}]+)\}/g, (_, name: string) => {
    const value = route.params[name];
    if (value === undefined) {
      throw new BasecampError("usage", `Missing path parameter ${name} for ${route.path}`);
    }
    return encodeURIComponent(String(value));
  });
  return new URL(`${configuredBaseUrl.replace(/\/$/, "")}${filled}`).pathname;
}

/**
 * Abstract base class for all Basecamp API services.
 *
 * Services extend this class to inherit common functionality
 * for making API requests, handling errors, and integrating
 * with the hooks system.
 */
export abstract class BaseService {
  /** The underlying openapi-fetch client */
  protected readonly client: RawClient;

  /** Optional hooks for observability */
  protected readonly hooks?: BasecampHooks;

  /**
   * Authenticated fetch for pagination follow-up requests.
   *
   * Note: Subsequent pages use this raw fetch rather than the openapi-fetch
   * middleware stack (retry, cache, hooks). This is intentional — Link header
   * URLs are absolute and don't map to openapi-fetch path patterns. The
   * createBasecampClient() factory provides an authenticated fetchPage closure
   * with Bearer token and User-Agent. When services are instantiated directly
   * (without the factory), the fallback is unauthenticated — page 1 will
   * succeed via the authenticated raw client, but page 2+ may 401.
   */
  protected readonly fetchPage: (url: string, requestOptions?: RequestOptions, operation?: OperationInfo) => Promise<Response>;

  /**
   * Maximum pages to follow before stopping (safety cap).
   *
   * A native #private field, not `protected readonly`: TypeScript's
   * `readonly` is compile-time only, so `(svc as any).maxPages = Infinity`
   * would have replaced the validated cap after construction. The pagination
   * loops read the #field directly — an own-property shadow cannot reach
   * them — and the getter below preserves the supported subclass read.
   */
  readonly #maxPages: number;

  /** Read-only view of the cap; the loops bypass it and read #maxPages. */
  protected get maxPages(): number {
    return this.#maxPages;
  }

  /** Base URL for building multipart upload URLs. */
  protected readonly baseUrl: string;

  /**
   * Authenticated fetch for multipart uploads and other raw requests.
   * Provided by the client factory with Bearer token and User-Agent.
   */
  protected readonly authenticatedFetch: (
    url: string,
    init: RequestInit,
    requestOptions?: RequestOptions,
    operation?: OperationInfo,
  ) => Promise<Response>;

  constructor(
    client: RawClient,
    hooks?: BasecampHooks,
    fetchPage?: (url: string, requestOptions?: RequestOptions, operation?: OperationInfo) => Promise<Response>,
    maxPages?: number,
    authenticatedFetch?: (
      url: string,
      init: RequestInit,
      requestOptions?: RequestOptions,
      operation?: OperationInfo,
    ) => Promise<Response>,
    baseUrl?: string,
    private readonly enableRetry = true,
  ) {
    // BaseService is exported, and so is every generated service extending it,
    // so `new ProjectsService(client, hooks, fetchPage, Infinity)` is a
    // supported call that reaches followPagination's `page < this.maxPages`
    // without passing through createBasecampClient. Validating only at the
    // client factory would leave this door open. Checked only when supplied, so
    // an omitted cap still falls through to the default.
    // `!= null` rather than `!== undefined`, to agree with the `??` below:
    // that treats an explicit `null` as "not supplied" and falls back to the
    // default, so the guard must treat it the same way. A JS caller passing
    // `null` — outside the declared type, but reachable from untyped code —
    // would otherwise have started throwing where it previously defaulted.
    if (maxPages != null) {
      assertValidMaxPages(maxPages);
    }

    this.client = client;
    this.hooks = hooks;
    // Without the client's fetch, still the SDK's redirect policy (SPEC §13):
    // the platform's would follow a write's redirect, and carry a read's
    // headers across origins.
    const transport = createDefaultTransport();
    this.fetchPage = fetchPage ?? ((url, requestOptions) =>
      transport(applyRequestOptions(
        new Request(url, { headers: { Accept: "application/json" }, signal: requestOptions?.signal }),
        requestOptions,
      )));
    this.#maxPages = maxPages ?? DEFAULT_MAX_PAGES;
    this.authenticatedFetch = authenticatedFetch ?? ((url, init, requestOptions) =>
      transport(applyRequestOptions(
        new Request(url, requestOptions?.signal ? { ...init, signal: requestOptions.signal } : init),
        requestOptions,
      )));
    this.baseUrl = baseUrl ?? "";
  }

  /**
   * The openapi-fetch init for a raw (`application/octet-stream`) body.
   * Bytes and strings pass as they are, unserialized. A caller-built
   * {@link RequestBody} is sent from its source — a stream opened lazily, on
   * the platform's first pull — and bound to the request that carries it, so
   * a retry re-opens it (a write's 307/308 is never followed) and an app
   * executor receives it as given.
   */
  protected rawBody(
    init: RequestCallInit | undefined,
    data: ArrayBuffer | Uint8Array | string | RequestBody,
  ): RequestCallInit & { body: string; bodySerializer: (body: unknown) => string; duplex?: "half" } {
    const verbatim = (body: unknown) => body as string;
    if (!isRequestBody(data)) {
      return { ...init, body: data as unknown as string, bodySerializer: verbatim };
    }
    const opened = openBody(data);
    const binder: Middleware = {
      onRequest({ request }) {
        bindRequestBody(request, data);
        return undefined;
      },
    };
    return {
      ...init,
      middleware: [...(init?.middleware ?? []), binder],
      body: opened.init as unknown as string,
      bodySerializer: verbatim,
      ...(opened.stream ? { duplex: "half" as const } : {}),
    };
  }

  /**
   * Uploads a file as multipart/form-data with hooks integration.
   *
   * @param info - Operation metadata for hooks
   * @param url - The full API URL
   * @param method - HTTP method (PUT, POST)
   * @param file - File or Blob to upload
   * @param fieldName - The form field name
   * @param filename - Display name for the uploaded file
   * @param query - Query parameters; undefined values are omitted
   * @param requestOptions - Per-call request options (SPEC §13), carried to every attempt
   */
  protected async requestMultipartUpload(
    info: OperationInfo,
    url: string,
    method: string,
    file: Blob | File,
    fieldName: string,
    filename?: string,
    query?: Record<string, string | number | boolean | undefined>,
    requestOptions?: RequestOptions,
  ): Promise<void> {
    // No write carries a page walk (SPEC §13 "Page walks").
    requestOptions = withoutPageWalk(requestOptions);
    if (usesExecutor(this.client)) refuseConfigureUnderExecutor(requestOptions);
    const search = new URLSearchParams();
    for (const [key, value] of Object.entries(query ?? {})) {
      if (value !== undefined) search.append(key, String(value));
    }
    if (search.toString()) url = `${url}?${search}`;
    const start = performance.now();
    let result: OperationResult = { durationMs: 0 };

    try { this.hooks?.onOperationStart?.(info); } catch { /* hooks should not interrupt */ }

    try {
      const formData = new FormData();
      formData.append(fieldName, file, filename ?? (file instanceof File ? file.name : fieldName));

      // Look up retry config from operation metadata
      const opMeta = (metadata as any).operations?.[info.operation];
      const retryConfig = opMeta?.retry ?? { maxAttempts: 1, baseDelayMs: 1000, backoff: "exponential", retryOn: [] };
      // An app executor owns retry: each upload is exactly one execute.
      const maxAttempts: number = this.enableRetry && !usesExecutor(this.client) ? (retryConfig.maxAttempts ?? 1) : 1;
      const retryOn: number[] = retryConfig.retryOn ?? [];

      let response: Response | undefined;
      for (let attempt = 0; attempt < maxAttempts; attempt++) {
        const reqInfo = { method, url, attempt: attempt + 1 };
        try { this.hooks?.onRequestStart?.(reqInfo); } catch { /* hooks should not interrupt */ }

        const reqStart = performance.now();
        try {
          response = usesExecutor(this.client)
            ? await this.authenticatedFetch(url, { method, body: formData }, requestOptions, info)
            : requestOptions
              ? await this.authenticatedFetch(url, { method, body: formData }, requestOptions)
              : await this.authenticatedFetch(url, { method, body: formData });
        } catch (fetchErr) {
          const durationMs = Math.round(performance.now() - reqStart);
          const error = hookError(fetchErr);
          try { this.hooks?.onRequestEnd?.(reqInfo, { statusCode: 0, durationMs, fromCache: false, error }); } catch { /* */ }
          // Under an app executor what it threw reaches the caller as it is
          // (SPEC §13), a non-Error value included; the hook gets it as an Error.
          throw usesExecutor(this.client) ? fetchErr : error;
        }

        const reqDurationMs = Math.round(performance.now() - reqStart);
        try { this.hooks?.onRequestEnd?.(reqInfo, { statusCode: response.status, durationMs: reqDurationMs, fromCache: false }); } catch { /* */ }

        if (!retryOn.includes(response.status) || attempt >= maxAttempts - 1) {
          break;
        }

        // Drain response body before retry to free resources and enable connection reuse
        response.body?.cancel();

        // Backoff before retry. A Retry-After replaces the curve at every
        // status this branch reaches (SPEC §6 "Retry-After Honouring"), and
        // the header goes through errors.ts's parseRetryAfter — the single
        // SPEC §6 implementation — rather than a local parseInt: the copy this
        // replaced had no HTTP-date branch and guarded with `>= 0`, so it
        // honoured `Retry-After: 0` as a zero-millisecond delay and retried
        // with no wait at all.
        const retryAfterSeconds = parseRetryAfter(response.headers.get("Retry-After"));
        // The locally-computed term is bounded by SPEC §7's ceiling; the
        // server-directed Retry-After is not, per the same section.
        const delay = retryAfterSeconds !== undefined
          ? timerSafeDelayMs(retryAfterSeconds)
          : saturatingBackoff(retryConfig.baseDelayMs ?? 1000, "exponential", attempt);

        try {
          // SPEC §7 step 3i: the status-mapped error, carrying the parsed
          // retryAfter that governs this sleep — the same value, not a
          // second parse — rather than a bare Error.
          const retryError = errorFromParsedBody(
            response,
            null,
            response.headers.get("X-Request-Id") ?? undefined,
            retryAfterSeconds,
          );
          // SPEC section 7: RequestInfo.attempt is the attempt that just failed
          // (1-based), while the standalone argument is the UPCOMING attempt.
          this.hooks?.onRetry?.(
            { method, url, attempt: attempt + 1 },
            attempt + 2,
            retryError,
            delay,
          );
        } catch { /* hooks should not interrupt */ }

        await sleepUnlessAborted(delay, requestOptions?.signal);
      }

      result.durationMs = Math.round(performance.now() - start);

      if (!response!.ok) {
        const basecampError = await errorFromResponse(response!);
        result.error = basecampError;
        throw basecampError;
      }

      // Drain body for 204 No Content
      if (response!.status === 204) {
        response!.body?.cancel();
      }
    } catch (err) {
      result.durationMs = Math.round(performance.now() - start);
      const failed = this.operationError(err);
      if (failed) result.error = failed;
      throw err;
    } finally {
      try { this.hooks?.onOperationEnd?.(info, result); } catch { /* hooks should not interrupt */ }
    }
  }

  /**
   * Checks a server-provided link for a link sibling (SPEC section 24 "Link
   * Validation") against the configured base URL and account of the client
   * this service belongs to, and returns the URL to send to. Throws a usage
   * error before anything is sent; called before {@link request}, so no
   * operation hook fires for a refused link.
   */
  protected resolveLink(link: string, kind: LinkKind, pathSuffix: string): URL {
    return validateLink(link, kind, pathSuffix, linkContextOf(this.client));
  }

  /**
   * The openapi-fetch call of a link sibling: the operation's method sent to a
   * validated link, from inside the closure the sibling hands to
   * {@link request}, so it is that entry point's request in every respect
   * (hooks, per-call options, the executor or the default stack's auth, cache
   * and retry). openapi-fetch appends the path to the per-request `baseUrl`
   * verbatim when no params are given, so origin + path is exactly the link,
   * nothing added.
   *
   * It keeps the init's middleware (the per-call options binder) and adds one
   * binding the operation to the request: the default stack's retry loop finds
   * an id-addressed request's policy from its path, which for a link is the
   * server's route, not the operation's template. Under an app executor the
   * same binding is already made, and the executor receives the operation.
   */
  protected sendLink<T>(
    method: "GET" | "POST" | "PUT" | "DELETE" | "PATCH",
    info: OperationInfo,
    target: URL,
    init: RequestCallInit | undefined,
    body?: unknown,
  ): Promise<FetchResponse<T>> {
    const send = this.client[method] as unknown as (
      path: string,
      init: RequestCallInit & { baseUrl: string; body?: unknown },
    ) => Promise<FetchResponse<T>>;
    const naming: Middleware = {
      onRequest({ request }) {
        bindOperation(request, info);
        return undefined;
      },
    };
    return send(`${target.pathname}${target.search}`, {
      ...init,
      middleware: [...(init?.middleware ?? []), naming],
      baseUrl: target.origin,
      ...(body === undefined ? {} : { body }),
    });
  }

  /**
   * Executes an API request with error handling and hooks integration.
   *
   * @param info - Operation metadata for hooks
   * @param fn - The function that performs the actual API call; it spreads the
   *   init it is given into its openapi-fetch call
   * @param requestOptions - Per-call request options (SPEC §13)
   * @returns The response data
   * @throws BasecampError on API errors
   */
  protected async request<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<T>>,
    requestOptions?: RequestOptions,
  ): Promise<T>;
  /**
   * The same request, typed as the operation's declared model: generated
   * methods name `T`, and openapi-fetch's view of it must match exactly (see
   * {@link ResponseView}), so a declared type the response contradicts still
   * fails to compile while link members keep their brand.
   */
  protected async request<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<ResponseView<T>>>,
    requestOptions?: RequestOptions,
  ): Promise<T>;
  protected async request<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<T>>,
    requestOptions?: RequestOptions,
  ): Promise<T> {
    // A single read or a write is no walk's page (SPEC §13 "Page walks").
    requestOptions = withoutPageWalk(requestOptions);
    const start = performance.now();
    let result: OperationResult = { durationMs: 0 };

    // Notify hooks of operation start (wrapped to prevent hook failures from breaking operations)
    try {
      this.hooks?.onOperationStart?.(info);
    } catch {
      // Hooks should not interrupt operations
    }

    // The answer the transport gave, before anything reads its body: a keyed
    // create's error after its 2xx carries the key its request sent.
    let answered: Response | undefined;
    try {
      const { data, error, response } = await fn(watchAnswer(
        requestCallInit(requestOptions, usesExecutor(this.client) ? info : undefined),
        (response) => { answered = response; },
      ));
      result.durationMs = Math.round(performance.now() - start);

      // Check for errors
      if (!response.ok || error) {
        const basecampError = await this.handleError(response, error);
        result.error = basecampError;
        throw basecampError;
      }

      // For void responses (204, etc.), return undefined as T
      if (response.status === 204 || data === undefined) {
        return undefined as T;
      }

      processResponsePersonIds(data, info);
      return data;
    } catch (thrown) {
      result.durationMs = Math.round(performance.now() - start);

      // A keyed create's body that failed to read or decode after its 2xx
      // (SPEC §13 "The key on an ambiguous failure"). The key is the one the
      // answering request sent, so the keyless resend's answer carries none.
      // A body nothing read did not fail: that is a caller's middleware
      // throwing, and its error is its own.
      const key = answered?.ok && answered.bodyUsed ? idempotencyKeyOf(answered) : undefined;
      const err = key ? keyedBodyFailure(thrown, key, requestOptions?.signal) : thrown;
      const failed = this.operationError(err);
      if (failed) result.error = failed;

      throw err;
    } finally {
      // Always notify hooks of operation end (wrapped to prevent hook failures from breaking operations)
      try {
        this.hooks?.onOperationEnd?.(info, result);
      } catch {
        // Hooks should not interrupt operations
      }
    }
  }

  /**
   * Executes a paginated API request, automatically following Link headers.
   *
   * Returns a ListResult<T> which extends Array<T> — fully backwards-compatible
   * with array operations, plus `.meta.totalCount` for total item count.
   *
   * @param info - Operation metadata for hooks
   * @param fn - The function that performs the initial API call
   * @param paginationOpts - Optional pagination control (maxItems)
   * @param requestOptions - Per-call request options (SPEC §13), carried to every page
   * @returns A ListResult containing all items across pages
   * @throws BasecampError on API errors or cross-origin Link headers
   */
  protected async requestPaginated<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<T[]>>,
    paginationOpts?: PaginationOptions,
    requestOptions?: RequestOptions,
  ): Promise<ListResult<T>>;
  /** {@link requestPaginated} typed as the declared element model; see {@link ResponseView}. */
  protected async requestPaginated<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<ResponseView<T>[]>>,
    paginationOpts?: PaginationOptions,
    requestOptions?: RequestOptions,
  ): Promise<ListResult<T>>;
  protected async requestPaginated<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<T[]>>,
    paginationOpts?: PaginationOptions,
    requestOptions?: RequestOptions,
  ): Promise<ListResult<T>> {
    requestOptions = withoutPageWalk(requestOptions);
    const start = performance.now();
    let result: OperationResult = { durationMs: 0 };
    const walk = this.walkFor(paginationOpts, requestOptions);
    let whole = false;

    // Notify hooks of operation start
    try {
      this.hooks?.onOperationStart?.(info);
    } catch {
      // Hooks should not interrupt operations
    }

    try {
      await walk?.begun();
      const firstOptions = walk ? withPageWalkValue(requestOptions, walk.page(1)) : requestOptions;
      const { data, error, response } = await fn(requestCallInit(firstOptions, usesExecutor(this.client) ? info : undefined));
      result.durationMs = Math.round(performance.now() - start);

      // Check for errors
      if (!response.ok || error) {
        const basecampError = await this.handleError(response, error);
        result.error = basecampError;
        throw basecampError;
      }

      const firstPageItems: T[] = data ?? [];
      processResponsePersonIds(firstPageItems, info);
      const totalCount = parseTotalCount(response);
      const maxItems = paginationOpts?.maxItems;

      // A pinned page is the whole answer: return it without following links.
      if (isPageSelected(paginationOpts)) {
        result.durationMs = Math.round(performance.now() - start);
        return selectedPageResult(response, firstPageItems, totalCount, maxItems);
      }

      // If maxItems is set and first page satisfies it, return early
      if (maxItems && maxItems > 0 && firstPageItems.length >= maxItems) {
        // Only mark truncated if there are actually more items beyond maxItems
        // (either more items on this page than maxItems, or a Link header for more pages)
        const hasMore = firstPageItems.length > maxItems
          || parseNextLink(response.headers.get("Link")) !== null;
        result.durationMs = Math.round(performance.now() - start);
        return new ListResult(firstPageItems.slice(0, maxItems), { totalCount, truncated: hasMore });
      }

      // Follow pagination
      const { items: allItems, truncated } = await this.followPagination(
        response,
        firstPageItems,
        maxItems,
        info,
        requestOptions,
        walk,
      );

      // Update duration to reflect total time across all pages
      result.durationMs = Math.round(performance.now() - start);

      whole = true;
      return new ListResult(allItems, { totalCount, truncated });
    } catch (err) {
      result.durationMs = Math.round(performance.now() - start);

      const failed = this.operationError(err);
      if (failed) result.error = failed;

      throw err;
    } finally {
      // The walk ended: committed when every page arrived, else abandoned.
      await walk?.finish(whole);
      try {
        this.hooks?.onOperationEnd?.(info, result);
      } catch {
        // Hooks should not interrupt operations
      }
    }
  }

  /**
   * Executes a paginated API request for wrapped responses.
   *
   * For endpoints that return `{ wrapper_field: ..., key: [items] }` on every page.
   * Follows Link headers, extracting items from the specified key on each page.
   * Returns wrapper fields from page 1 + all items across pages as a ListResult.
   */
  protected async requestPaginatedWrapped<K extends string, TItem>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<Record<string, unknown>>>,
    key: K,
    paginationOpts?: PaginationOptions,
    requestOptions?: RequestOptions,
  ): Promise<Omit<Record<string, unknown>, K> & Record<K, ListResult<TItem>>> {
    requestOptions = withoutPageWalk(requestOptions);
    const start = performance.now();
    let result: OperationResult = { durationMs: 0 };
    const walk = this.walkFor(paginationOpts, requestOptions);
    let whole = false;

    try {
      this.hooks?.onOperationStart?.(info);
    } catch {
      // Hooks should not interrupt operations
    }

    try {
      await walk?.begun();
      const firstOptions = walk ? withPageWalkValue(requestOptions, walk.page(1)) : requestOptions;
      const { data, error, response } = await fn(requestCallInit(firstOptions, usesExecutor(this.client) ? info : undefined));
      result.durationMs = Math.round(performance.now() - start);

      if (!response.ok || error) {
        const basecampError = await this.handleError(response, error);
        result.error = basecampError;
        throw basecampError;
      }

      const firstPageData = (data ?? {}) as Record<string, unknown>;
      processResponsePersonIds(firstPageData, info);
      const totalCount = parseTotalCount(response);

      // Extract wrapper fields (everything except the paginated key)
      const wrapper: Record<string, unknown> = {};
      for (const [k, v] of Object.entries(firstPageData)) {
        if (k !== key) wrapper[k] = v;
      }

      const firstPageItems: TItem[] = (firstPageData[key] as TItem[]) ?? [];
      const maxItems = paginationOpts?.maxItems;

      // A pinned page is the whole answer: return it without following links.
      if (isPageSelected(paginationOpts)) {
        result.durationMs = Math.round(performance.now() - start);
        const listResult = selectedPageResult(response, firstPageItems, totalCount, maxItems);
        return { ...wrapper, [key]: listResult } as Omit<Record<string, unknown>, K> & Record<K, ListResult<TItem>>;
      }

      // If maxItems is set and first page satisfies it, return early
      if (maxItems && maxItems > 0 && firstPageItems.length >= maxItems) {
        const hasMore = firstPageItems.length > maxItems
          || parseNextLink(response.headers.get("Link")) !== null;
        result.durationMs = Math.round(performance.now() - start);
        const listResult = new ListResult(firstPageItems.slice(0, maxItems), { totalCount, truncated: hasMore });
        return { ...wrapper, [key]: listResult } as Omit<Record<string, unknown>, K> & Record<K, ListResult<TItem>>;
      }

      // Follow pagination, extracting items from key on each subsequent page
      const { items: allItems, truncated } = await this.followPaginationWrapped<TItem>(
        response,
        firstPageItems,
        key,
        maxItems,
        info,
        requestOptions,
        walk,
      );

      result.durationMs = Math.round(performance.now() - start);
      const listResult = new ListResult(allItems, { totalCount, truncated });
      whole = true;
      return { ...wrapper, [key]: listResult } as Omit<Record<string, unknown>, K> & Record<K, ListResult<TItem>>;
    } catch (err) {
      result.durationMs = Math.round(performance.now() - start);
      const failed = this.operationError(err);
      if (failed) result.error = failed;
      throw err;
    } finally {
      await walk?.finish(whole);
      try {
        this.hooks?.onOperationEnd?.(info, result);
      } catch {
        // Hooks should not interrupt operations
      }
    }
  }

  /**
   * A page sibling's walk-required query option (SPEC section 8, steps 1 and
   * 2d): a continuation carries the query, so the option is needed only for the
   * first page. With no continuation and no value, a `usage` error before any
   * request. With a continuation the first request is never built, so the value
   * returned then is never sent.
   */
  protected requireUnlessContinuation<V>(continuation: string | undefined, name: string, value: V | undefined): V {
    if (value == null && !continuation) {
      throw new BasecampError("usage", `${name} is required unless a continuation is given`);
    }
    return value as V;
  }

  /**
   * Reads ONE page of a link-paginated bare-array operation (SPEC section 8,
   * "Single-Page Reads"): exactly one request, no Link following.
   *
   * Without a continuation, `fn` is sent — the same first request the walking
   * method builds. With one, the continuation is checked (absolute, on the
   * configured origin; `usage` otherwise, before anything is sent) and a GET
   * to it goes through the same client, so the same auth, middleware, retry
   * policy and error mapping apply, and the hooks see `info`, which names the
   * walking operation.
   */
  protected async requestPage<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<T[]>>,
    continuation: string | undefined,
    route: PageRoute,
    requestOptions?: RequestOptions,
  ): Promise<Page<T>>;
  /** {@link requestPage} typed as the declared element model; see {@link ResponseView}. */
  protected async requestPage<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<ResponseView<T>[]>>,
    continuation: string | undefined,
    route: PageRoute,
    requestOptions?: RequestOptions,
  ): Promise<Page<T>>;
  protected async requestPage<T>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<T[]>>,
    continuation: string | undefined,
    route: PageRoute,
    requestOptions?: RequestOptions,
  ): Promise<Page<T>> {
    return this.readOnePage<T[], Page<T>>(info, fn, continuation, route, requestOptions, (data, next, totalCount) =>
      makePage(data ?? [], next, totalCount));
  }

  /**
   * {@link requestPage} for a wrapped operation: the wrapper fields of this
   * response, with the paginated member `key` as a Page of this page's items.
   */
  protected async requestPageWrapped<K extends string, TItem>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<Record<string, unknown>>>,
    key: K,
    continuation: string | undefined,
    route: PageRoute,
    requestOptions?: RequestOptions,
  ): Promise<Omit<Record<string, unknown>, K> & Record<K, Page<TItem>>> {
    return this.readOnePage(info, fn, continuation, route, requestOptions, (data, next, totalCount) => {
      const body = (data ?? {}) as Record<string, unknown>;
      const wrapper: Record<string, unknown> = {};
      for (const [k, v] of Object.entries(body)) {
        if (k !== key) wrapper[k] = v;
      }
      const page = makePage((body[key] as TItem[] | undefined) ?? [], next, totalCount);
      return { ...wrapper, [key]: page } as Omit<Record<string, unknown>, K> & Record<K, Page<TItem>>;
    });
  }

  /**
   * The one request of a page read, shared by both shapes. The body is decoded
   * whole, as the walk decodes its first page.
   */
  private async readOnePage<D, R>(
    info: OperationInfo,
    fn: (init?: RequestCallInit) => Promise<FetchResponse<D>>,
    continuation: string | undefined,
    route: PageRoute,
    requestOptions: RequestOptions | undefined,
    build: (data: D | undefined, next: string | null, totalCount: number | null) => R,
  ): Promise<R> {
    // Every check runs before any request, and before the operation's hooks:
    // like a generated method's client-side validation, nothing was attempted.
    requestOptions = snapshotRequestOptions(requestOptions);
    const target = continuation ? continuationTarget(continuation, this.baseUrl, route) : undefined;
    // The call's options (SPEC section 13) ride the one request, whichever URL
    // it goes to, and under an app executor it is bound to its operation, as
    // every other generated call's is.
    const init = requestCallInit(requestOptions, usesExecutor(this.client) ? info : undefined);
    const send: () => Promise<FetchResponse<D>> = target
      ? () => this.getContinuation<D>(target, init)
      : () => fn(init);

    const start = performance.now();
    const result: OperationResult = { durationMs: 0 };

    try {
      this.hooks?.onOperationStart?.(info);
    } catch {
      // Hooks should not interrupt operations
    }

    try {
      const { data, error, response } = await send();
      result.durationMs = Math.round(performance.now() - start);

      if (!response.ok || error) {
        const basecampError = await this.handleError(response, error);
        result.error = basecampError;
        throw basecampError;
      }

      if (data !== undefined) processResponsePersonIds(data, info);

      // SPEC section 8 step 5: `next` resolves against the URL that answered
      // (after any redirect the transport followed), and its origin is checked
      // against the URL this call REQUESTED: the validated continuation, or the
      // first-page URL, which is built from the configured base URL. Checking
      // against the answered URL instead would let a redirect off-origin carry
      // the next page with it. A service constructed without a base URL has no
      // other record of where its first request went than the answer.
      // A synthesized response (a cache hit) can carry no URL; the request's
      // own URL is then the one it answered.
      const next = followedNextUrl(response, target?.href || this.firstRequestedUrl(response));
      return build(data, next, parseOptionalTotalCount(response));
    } catch (err) {
      result.durationMs = Math.round(performance.now() - start);
      const failed = this.operationError(err);
      if (failed) result.error = failed;
      throw err;
    } finally {
      try {
        this.hooks?.onOperationEnd?.(info, result);
      } catch {
        // Hooks should not interrupt operations
      }
    }
  }

  /**
   * GETs a validated continuation through the operation's ordinary client, so
   * the request is built before any middleware runs (auth, cache keying and
   * retry all see the continuation itself). openapi-fetch appends the path to
   * the per-request `baseUrl` verbatim when no params are given, so origin +
   * path + query is exactly the continuation.
   */
  private getContinuation<D>(target: URL, init?: RequestCallInit): Promise<FetchResponse<D>> {
    const get = this.client.GET as unknown as (
      path: string,
      init: RequestCallInit & { baseUrl: string },
    ) => Promise<FetchResponse<D>>;
    return get(`${target.pathname}${target.search}`, { ...init, baseUrl: target.origin });
  }

  /**
   * Decodes a followed page's body, refusing one that is not JSON.
   *
   * The raw-fetch pagination path is the only place this SDK decodes a body
   * itself — every other response comes back through `openapi-fetch` — and an
   * unwrapped `await response.json()` let a `SyntaxError` escape with no code,
   * no hint and nothing to distinguish "the server sent garbage on page 4" from
   * a bug in the caller's own code. Ruby and Python already classify this exact
   * failure with this exact message; TypeScript was the outlier.
   *
   * `cause` carries the decoder's own error, which is the #750 contract: the
   * message says which page failed, the slot says whether the body was truncated
   * mid-object or was never JSON, and neither answer is parsed back out of the
   * other. Statusless per SPEC §6 — the transport returned 2xx — and
   * non-retryable, because re-requesting cannot repair a malformed body.
   *
   * Only a syntax failure is classified. A read that dies partway through — a
   * reset socket, a corrupt gzip stream, an aborted request — rejects here too,
   * and it is transient: relabelling it non-retryable would be a worse answer
   * than the bare error this replaced. It propagates with its own type.
   */
  private async parsePage<T>(response: Response, page: number): Promise<T> {
    try {
      return (await response.json()) as T;
    } catch (err) {
      throw isJsonSyntaxError(err)
        ? new BasecampError(
            "api_error",
            truncateErrorMessage(`Failed to parse paginated response (page ${page}): ${err.message}`),
            { retryable: false, cause: err },
          )
        : err;
    }
  }

  /**
   * The page walk a paginated read is (SPEC §13 "Page walks"): a read of
   * every page (no page selected, no item cap), not cache-only, on a client
   * with a store or an app executor. Begun on the client's staging store, if
   * any, when made; undefined for any other read.
   */
  private walkFor(paginationOpts: PaginationOptions | undefined, requestOptions: RequestOptions | undefined): WalkSession | undefined {
    const walks = pageWalksFor(this.client);
    if (!walks || isPageSelected(paginationOpts)) return undefined;
    const maxItems = paginationOpts?.maxItems;
    if (maxItems !== undefined && maxItems > 0) return undefined;
    if (policyOf(requestOptions) === "cache-only") return undefined;
    return new WalkSession(walks.staging);
  }

  /**
   * The origin a walk's next links must be on (SPEC §13 walk rule): the base
   * URL the client was configured with. A service built over a raw client the
   * SDK did not build falls back to its own base URL, then to page 1's URL.
   */
  private walkBase(initialResponse: Response): string {
    return clientBase(this.client) ?? (this.baseUrl || initialResponse.url);
  }

  /**
   * The URL a walk's or page read's first request went to, for the origin
   * check of SPEC section 8: generated paths are built from the configured
   * base URL, so it stands for that request. A service constructed without a
   * base URL has no other record of where its first request went than the
   * answer.
   */
  private firstRequestedUrl(response: Response): string {
    return this.baseUrl || response.url;
  }

  /**
   * Follows Link header pagination, accumulating items across pages.
   * Returns items and whether results were truncated: true only when items
   * beyond maxItems were dropped, or a next-page link was left unfetched
   * (maxItems met at a page boundary, or the page safety cap).
   */
  private async followPagination<T>(
    initialResponse: Response,
    firstPageItems: T[],
    maxItems: number | undefined,
    info: OperationInfo,
    requestOptions?: RequestOptions,
    walk?: WalkSession,
  ): Promise<{ items: T[]; truncated: boolean }> {
    const allItems = [...firstPageItems];
    let response = initialResponse;
    let requestedUrl = this.walkBase(initialResponse);

    for (let page = 1; page < this.#maxPages; page++) {
      // Validates same-origin to prevent SSRF / token leakage: each link is
      // checked against the URL its page was requested at, which a walk
      // starts at the configured base (SPEC §13 walk rule).
      const nextUrl = followedNextUrl(response, requestedUrl);
      if (nextUrl === null) break;

      // Under an app executor each page is one execute, carrying the
      // operation it belongs to; the default stack's call shape is unchanged.
      // A walk's page k carries its PageWalk (SPEC §13 "Page walks").
      const pageOptions = walk ? withPageWalkValue(requestOptions, walk.page(page + 1)) : requestOptions;
      response = usesExecutor(this.client)
        ? await this.fetchPage(nextUrl, pageOptions, info)
        : pageOptions ? await this.fetchPage(nextUrl, pageOptions) : await this.fetchPage(nextUrl);
      requestedUrl = nextUrl;

      if (!response.ok) {
        throw await errorFromResponse(response, response.headers.get("X-Request-Id") ?? undefined);
      }

      const pageItems: T[] = await this.parsePage<T[]>(response, page + 1);

      // Trim to the cap BEFORE decoding. Go collects followed pages as
      // `[]json.RawMessage`, trims them to the limit, and only the kept items
      // are decoded (`go/pkg/basecamp/client.go:620-631`), so an item past the
      // cap on a followed page can never fail the read. Page 1 is decoded whole
      // by `Parse<Op>Response` before the cap, and is processed that way above.
      const capped = !!maxItems && maxItems > 0 && allItems.length + pageItems.length >= maxItems;
      const kept = capped ? pageItems.slice(0, maxItems! - allItems.length) : pageItems;
      processFollowedPagePersonIds(kept, info);
      allItems.push(...kept);

      // Only mark truncated when items were actually dropped, or the
      // just-fetched page links to a further page.
      if (capped) {
        const hasMore = kept.length < pageItems.length
          || parseNextLink(response.headers.get("Link")) !== null;
        return { items: allItems, truncated: hasMore };
      }
    }

    // If we exited the loop because page >= maxPages and there's still a next link,
    // the results are truncated by the safety cap
    const hasMore = parseNextLink(response.headers.get("Link")) !== null;
    return { items: allItems, truncated: hasMore };
  }

  /**
   * Follows Link header pagination for wrapped responses.
   * Each page is a wrapper object; items are extracted from data[key].
   */
  private async followPaginationWrapped<T>(
    initialResponse: Response,
    firstPageItems: T[],
    key: string,
    maxItems: number | undefined,
    info: OperationInfo,
    requestOptions?: RequestOptions,
    walk?: WalkSession,
  ): Promise<{ items: T[]; truncated: boolean }> {
    const allItems = [...firstPageItems];
    let response = initialResponse;
    let requestedUrl = this.walkBase(initialResponse);

    for (let page = 1; page < this.#maxPages; page++) {
      // Validates same-origin to prevent SSRF / token leakage: each link is
      // checked against the URL its page was requested at, which a walk
      // starts at the configured base (SPEC §13 walk rule).
      const nextUrl = followedNextUrl(response, requestedUrl);
      if (nextUrl === null) break;

      // Under an app executor each page is one execute, carrying the
      // operation it belongs to; the default stack's call shape is unchanged.
      // A walk's page k carries its PageWalk (SPEC §13 "Page walks").
      const pageOptions = walk ? withPageWalkValue(requestOptions, walk.page(page + 1)) : requestOptions;
      response = usesExecutor(this.client)
        ? await this.fetchPage(nextUrl, pageOptions, info)
        : pageOptions ? await this.fetchPage(nextUrl, pageOptions) : await this.fetchPage(nextUrl);
      requestedUrl = nextUrl;

      if (!response.ok) {
        throw await errorFromResponse(response, response.headers.get("X-Request-Id") ?? undefined);
      }

      const pageData = await this.parsePage<Record<string, unknown>>(response, page + 1);
      // Every item on the page is decoded before the cap trims, as Go's
      // `GetPersonProgress` loop does (timeline.go:452-464) — but only under the key.
      processFollowedPagePersonIds(pageData, info, key);
      const pageItems: T[] = (pageData[key] as T[]) ?? [];
      allItems.push(...pageItems);

      // Check maxItems cap. Only mark truncated when items were actually
      // dropped, or the just-fetched page links to a further page.
      if (maxItems && maxItems > 0 && allItems.length >= maxItems) {
        const hasMore = allItems.length > maxItems
          || parseNextLink(response.headers.get("Link")) !== null;
        return { items: allItems.slice(0, maxItems), truncated: hasMore };
      }
    }

    const hasMore = parseNextLink(response.headers.get("Link")) !== null;
    return { items: allItems, truncated: hasMore };
  }

  /**
   * The error an operation hook's `error` field carries: the thrown Error
   * itself, the app executor's instance included (SPEC §13). Under an app
   * executor a thrown non-Error value is reported as an Error carrying it as
   * `cause`, so the hook still sees the failure; the default stack keeps
   * reporting none for one.
   */
  private operationError(err: unknown): Error | undefined {
    return err instanceof Error ? err : usesExecutor(this.client) ? hookError(err) : undefined;
  }

  /**
   * Converts an HTTP error response to a typed BasecampError.
   *
   * @param response - The HTTP response
   * @param error - Optional error object from openapi-fetch
   * @returns A BasecampError with appropriate code and metadata
   */
  protected async handleError(response: Response, error?: unknown): Promise<BasecampError> {
    // If already a BasecampError, just return it
    if (error instanceof BasecampError) {
      return error;
    }

    // Extract request ID from response headers if available
    const requestId = response.headers.get("X-Request-Id") ?? undefined;

    // openapi-fetch has already consumed and parsed the error body into
    // `error`; re-reading the response would throw and lose the server's
    // message (and any field-keyed 422 errors map).
    if (error !== undefined) {
      return errorFromParsedBody(response, error, requestId);
    }

    // Use the errorFromResponse helper to create the appropriate error
    return errorFromResponse(response, requestId);
  }
}
