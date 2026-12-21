/**
 * Per-call request options (SPEC §13 "Per-Call Request Options").
 *
 * An app that brings its own transport (the `fetch` client option) often
 * needs to tell it something about one call: a cache policy its repository
 * layer chose, a tracing tag, an idempotency key it minted. The SDK cannot
 * know what those mean, so it carries them unread: every generated operation
 * takes a trailing `requestOptions`, and every request that call makes —
 * each retry attempt, each page a walk follows — reaches the transport
 * registered against them, readable with {@link requestOptionsFor}.
 *
 * Only `headers`, `configure` and `signal` are interpreted. `values` is
 * never read, copied onto the request, logged or serialized.
 */

import type { Middleware } from "openapi-fetch";
import { BasecampError } from "./errors.js";
import { applyCachePolicyHeader } from "./cache.js";
import type { OperationInfo } from "./hooks.js";
import { PAGE_WALK, walkIn, type PageWalk } from "./page-walk.js";
import { isCarriableIdempotencyKey, requireFresh } from "./fresh-after.js";

/**
 * Options attached to one SDK call and carried to the transport on every
 * request that call makes. The call takes a frozen snapshot of them at its
 * entry (values shallow-copied, each value by reference) and uses only that:
 * changing the object afterwards affects only calls started afterwards.
 * Options never persist past the call.
 */
export interface RequestOptions {
  /**
   * Opaque caller-keyed values the SDK never reads. Key them by a symbol (or
   * string) your own code owns, and read them back inside your `fetch` with
   * {@link requestOptionsFor}.
   */
  readonly values?: Readonly<Record<string | symbol, unknown>>;
  /**
   * Extra headers sent on every request the call makes. `Authorization`,
   * `User-Agent`, `Accept` and `Content-Type` are the SDK's and are refused
   * (case-insensitively) with a `usage` error before anything is sent, as are
   * names that are not RFC 9110 tokens, two names differing only by case,
   * and values containing CR, LF or NUL.
   * A caller `If-None-Match` makes the ETag cache leave the request alone.
   */
  readonly headers?: Readonly<Record<string, string>>;
  /**
   * Runs on every attempt and every page, after the SDK's last word on the
   * request (auth, User-Agent, caller headers), just before it is handed to
   * the transport. Mutate the request in place, or return a replacement to
   * the same origin; a replacement to another origin, a changed method, an
   * `Idempotency-Key` added, removed or changed, or a return that is not a
   * Request, is refused with a `usage` error and that request is not sent
   * (on a retry, the call ends with it). To send your own key, pass it in
   * `headers`.
   */
  readonly configure?: (request: Request) => Request | void;
  /**
   * Cancels the call: every attempt, the backoff between attempts, and every
   * page a walk fetches. Combined with the client's per-request timeout on
   * the first request of a call and on uploads; a walk's follow-up pages carry
   * this signal alone (they never carried the client timeout).
   */
  readonly signal?: AbortSignal;
}

/**
 * The extra openapi-fetch init a base entry point hands a generated call
 * closure. Undefined when the call carries no options, so an option-less call
 * builds exactly the request it built before request options existed.
 */
export interface RequestCallInit {
  middleware?: Middleware[];
  signal?: AbortSignal;
}

/** Every Request the SDK hands to a transport, mapped to its call's options. */
const bound = new WeakMap<Request, RequestOptions>();

/**
 * The options of the SDK call that produced `request`, for use inside the
 * `fetch` passed to `createBasecampClient`: the call's frozen snapshot,
 * taken when the call began (equal to the options passed then, not the same
 * object). Undefined for a request made without options (or one the SDK did
 * not make).
 *
 * @example
 * ```ts
 * const CachePolicy = Symbol("cachePolicy");
 * const client = createBasecampClient({
 *   accountId, accessToken,
 *   fetch: (request) => {
 *     const policy = requestOptionsFor(request)?.values?.[CachePolicy];
 *     return policy === "cache-first" ? cachedFetch(request) : fetch(request);
 *   },
 * });
 * await client.projects.list(undefined, { values: { [CachePolicy]: "cache-first" } });
 * ```
 */
export function requestOptionsFor(request: Request): RequestOptions | undefined {
  return bound.get(request);
}

/**
 * Refuses `configure` on a client built with an executor, as usage: it edits
 * the default executor's native request, which an app executor has none of.
 * Called before anything is sent or any request hook fires.
 */
export function refuseConfigureUnderExecutor(options: RequestOptions | undefined): void {
  if (options?.configure) {
    throw new BasecampError("usage", "Request option configure is not supported on a client built with an executor", {
      hint: "configure edits the default executor's native request; carry what your executor needs in values or headers.",
    });
  }
}

/** The per-call snapshots {@link snapshotRequestOptions} made. */
const snapshots = new WeakSet<RequestOptions>();

/**
 * Validates a call's options and returns the one frozen per-call snapshot the
 * call uses from its entry on (SPEC §13): its headers as validated, its
 * values (a shallow copy; each value kept by reference, never read), its
 * configure and its signal. Every request the call makes, every page of a
 * walk, the default stack, an app executor and a transport's
 * {@link requestOptionsFor} see this snapshot and never the caller's object,
 * so a caller who mutates or reuses that object changes only the calls it
 * starts afterwards. A snapshot passed in is returned as it is.
 */
export function snapshotRequestOptions(options: RequestOptions | undefined): RequestOptions | undefined {
  if (!options || snapshots.has(options)) return options;
  const headers = validatedSnapshot(options);
  // A page walk the SDK did not make is the caller's, and never carried
  // (SPEC §13 "Page walks"): the SDK sets the key itself, on walks alone.
  const values = options.values === undefined ? undefined : Object.freeze(withoutForeignWalk(options.values));
  const { configure, signal } = options;
  const call: RequestOptions = Object.freeze({
    ...(headers ? { headers } : {}),
    ...(values ? { values } : {}),
    ...(configure ? { configure } : {}),
    ...(signal ? { signal } : {}),
  });
  snapshots.add(call);
  if (headers) callSnapshots.set(call, headers);
  const sdk = sdkSetHeaders.get(options);
  if (sdk) sdkSetHeaders.set(call, sdk);
  return call;
}

/**
 * A call's snapshot with its cache policy replaced: a new frozen snapshot
 * carrying everything else the call's did (headers as validated, the SDK's
 * own headers marked as such).
 */
export function withCachePolicyValue(options: RequestOptions, key: symbol | string, policy: unknown, signal?: AbortSignal): RequestOptions {
  const base = snapshotRequestOptions(options)!;
  const call: RequestOptions = Object.freeze({
    ...base,
    values: Object.freeze({ ...base.values, [key]: policy }),
    ...(signal ? { signal } : {}),
  });
  snapshots.add(call);
  const headers = callSnapshots.get(base);
  if (headers) callSnapshots.set(call, headers);
  const sdk = sdkSetHeaders.get(base);
  if (sdk) sdkSetHeaders.set(call, sdk);
  return call;
}

/** `values` less a page walk the SDK did not make. */
function withoutForeignWalk(values: Readonly<Record<string | symbol, unknown>>): Record<string | symbol, unknown> {
  const copy: Record<string | symbol, unknown> = { ...values };
  if (PAGE_WALK in copy && !walkIn(copy)) delete copy[PAGE_WALK];
  return copy;
}

/**
 * A call's snapshot with its page walk replaced (SPEC §13 "Page walks"):
 * `walk` set under the walk key, or, when undefined, the key removed. Returns
 * the snapshot itself when it already says so. `signal`, when given, replaces
 * the call's.
 */
export function withPageWalkValue(options: RequestOptions | undefined, walk: PageWalk | undefined, signal?: AbortSignal): RequestOptions | undefined {
  const base = snapshotRequestOptions(options);
  const carries = base?.values !== undefined && PAGE_WALK in base.values;
  if (!signal && (walk === undefined ? !carries : base?.values?.[PAGE_WALK] === walk)) return base;
  const values: Record<string | symbol, unknown> = { ...base?.values };
  if (walk) values[PAGE_WALK] = walk;
  else delete values[PAGE_WALK];
  const call: RequestOptions = Object.freeze({
    ...base,
    values: Object.freeze(values),
    ...(signal ? { signal } : {}),
  });
  snapshots.add(call);
  if (base) {
    const headers = callSnapshots.get(base);
    if (headers) callSnapshots.set(call, headers);
    const sdk = sdkSetHeaders.get(base);
    if (sdk) sdkSetHeaders.set(call, sdk);
  }
  return call;
}

/** A call's snapshot with no page walk: for every request that is not a walk's page. */
export function withoutPageWalk(options: RequestOptions | undefined): RequestOptions | undefined {
  return options?.values !== undefined && PAGE_WALK in options.values ? withPageWalkValue(options, undefined) : snapshotRequestOptions(options);
}

/**
 * The same call snapshot under another signal, keeping what the SDK recorded
 * about it (its validated headers, the ones the SDK set).
 */
export function withSignal(options: RequestOptions, signal: AbortSignal): RequestOptions {
  const base = snapshotRequestOptions(options)!;
  const call: RequestOptions = Object.freeze({ ...base, signal });
  snapshots.add(call);
  const headers = callSnapshots.get(base);
  if (headers) callSnapshots.set(call, headers);
  const sdk = sdkSetHeaders.get(base);
  if (sdk) sdkSetHeaders.set(call, sdk);
  return call;
}

const OWNED_HEADERS = new Set(["authorization", "user-agent", "accept", "content-type"]);
// RFC 9110 §5.6.2 token.
const TOKEN = /^[!#$%&'*+\-.^_`|~0-9A-Za-z]+$/;
const UNSAFE_VALUE = /[\r\n\0]/;
// SPEC §13 "Transport headers": framing and routing are the transport's. One
// list in every SDK, whatever a given stack would let through: a stack that
// refuses one mid-send fails as a network error that is retried, and one that
// sends it lets a caller reframe or reroute the request.
const TRANSPORT_HEADERS = new Set([
  "host", "content-length", "transfer-encoding", "connection", "keep-alive", "upgrade", "expect", "te", "trailer",
]);

// Each per-call copy's caller headers, as validated and frozen. Only the
// copies snapshotRequestOptions makes are keys, never a caller's object, so
// no call can read another call's headers.
const callSnapshots = new WeakMap<RequestOptions, Readonly<Record<string, string>>>();

/**
 * Refuses, with a `usage` error, caller headers the SDK owns or that the HTTP
 * stack cannot send safely. Called once per call, before any request.
 */
export function validateRequestOptions(options: RequestOptions | undefined): void {
  if (options) validatedSnapshot(options);
}

/** Validates `options`' caller headers and returns a frozen copy of them. */
function validatedSnapshot(options: RequestOptions): Readonly<Record<string, string>> | undefined {
  if (!options.headers) return undefined;
  const seen = new Set<string>();
  const snapshot: Record<string, string> = {};
  for (const [name, value] of Object.entries(options.headers)) {
    if (!TOKEN.test(name)) {
      throw new BasecampError("usage", `Request option header name is not a valid HTTP token: ${JSON.stringify(name)}`);
    }
    if (OWNED_HEADERS.has(name.toLowerCase())) {
      throw new BasecampError(
        "usage",
        `Request option header ${name} is set by the SDK and cannot be overridden`,
        { hint: "Use configure to change an SDK-owned header deliberately." },
      );
    }
    // Two names differing only by case are one HTTP header; which value would
    // win is an accident of iteration order, so neither is chosen.
    const lower = name.toLowerCase();
    if (seen.has(lower)) {
      throw new BasecampError("usage", `Request option header ${name} is given more than once (header names are case-insensitive)`);
    }
    seen.add(lower);
    if (TRANSPORT_HEADERS.has(lower)) {
      throw new BasecampError("usage", `Request option header ${name} is managed by the HTTP transport (framing or routing) and cannot be set per call`);
    }
    if (typeof value !== "string") {
      throw new BasecampError("usage", `Request option header ${name} has a non-string value (${value === null ? "null" : typeof value})`);
    }
    if (UNSAFE_VALUE.test(value)) {
      throw new BasecampError("usage", `Request option header ${name} has a value containing CR, LF or NUL`);
    }
    // A caller's Idempotency-Key is sent exactly as given, bare or quoted;
    // only a value no header can carry as a key is refused (SPEC §13
    // "Idempotency Keys").
    if (lower === "idempotency-key" && !isCarriableIdempotencyKey(value)) {
      throw new BasecampError("usage", `Request option header ${name} cannot carry a key: it must be 1 to 257 printable ASCII characters`, {
        hint: "Pass the key you persisted, bare or quoted, with no control or non-ASCII characters.",
      });
    }
    // Anything else the platform's Headers refuses (a character above U+00FF,
    // say) is refused here too, as usage, rather than as a TypeError from
    // inside the first attempt.
    try {
      new Headers().set(name, value);
    } catch (error) {
      throw new BasecampError("usage", `Request option header ${name} has a value HTTP cannot carry`, { cause: error as Error });
    }
    snapshot[name] = value;
  }
  return Object.freeze(snapshot);
}

/**
 * The caller headers this call sends: a per-call copy's snapshot, never the
 * live object. Options that are not a call's copy are validated now, and
 * what they hold now is what is returned.
 */
function callerHeaders(options: RequestOptions): Readonly<Record<string, string>> | undefined {
  return callSnapshots.get(options) ?? validatedSnapshot(options);
}

/**
 * The names of the call's caller headers as validated (and sent), never the
 * caller's live map: a caller who edits a reused map mid-call cannot make the
 * redirect policy forget a header the request carries.
 */
export function callerHeaderNames(options: RequestOptions | undefined): string[] {
  const headers = options ? callerHeaders(options) : undefined;
  return headers ? Object.keys(headers) : [];
}

/**
 * Header names the SDK itself put among a call's headers (lower-cased): an
 * `edit` composite's `Cache-Control: no-cache` on its read
 * (SPEC §18 rule 7). They reach the wire like the caller's, but are not the
 * caller's, so the ETag store does not step aside for them.
 */
const sdkSetHeaders = new WeakMap<RequestOptions, ReadonlySet<string>>();

/** Records that the SDK, not the caller, set `names` among `options`' headers. */
export function markSdkSetHeaders(options: RequestOptions, names: string[]): void {
  sdkSetHeaders.set(options, new Set(names.map((name) => name.toLowerCase())));
}

/** The call's caller headers' names, less any the SDK set itself (see {@link markSdkSetHeaders}). */
export function ownCallerHeaderNames(options: RequestOptions | undefined): string[] {
  const names = callerHeaderNames(options);
  const sdk = options ? sdkSetHeaders.get(options) : undefined;
  return sdk ? names.filter((name) => !sdk.has(name.toLowerCase())) : names;
}

/** True when the call's caller headers include `name` (case-insensitive). */
export function callerSetsHeader(options: RequestOptions | undefined, name: string): boolean {
  const headers = options ? callerHeaders(options) : undefined;
  if (!headers) return false;
  const lower = name.toLowerCase();
  return Object.keys(headers).some((k) => k.toLowerCase() === lower);
}

/**
 * Decisions a client middleware defers until the call's options are known.
 * The client's own middleware (auth, lifecycle, cache) runs before the
 * per-call binder, so it cannot read the options it is deciding for; it
 * registers here, and the binder runs the decision once it has bound them.
 * A Response returned answers the call without a send.
 */
const deferred = new WeakMap<Request, (options: RequestOptions | undefined) => Response | undefined>();

/** Registers `decide` to run on `request` once the call's options are bound. */
export function deferUntilOptions(
  request: Request,
  decide: (options: RequestOptions | undefined) => Response | undefined,
): void {
  deferred.set(request, decide);
}

/**
 * The init a base entry point passes to a generated call closure: a
 * per-request middleware that runs after the client's own (auth, User-Agent,
 * cache) and binds the final Request to the call's options, plus the signal.
 */
export function requestCallInit(
  options: RequestOptions | undefined,
  operation?: OperationInfo,
): RequestCallInit | undefined {
  if (!options && !operation) return undefined;
  // Only a snapshot is ever bound: a caller's object reaching here is
  // snapshotted (and validated) now, once, for every request the call makes.
  options = snapshotRequestOptions(options);
  const binder: Middleware = {
    onRequest({ request }) {
      if (options) bound.set(request, options);
      if (operation) operations.set(request, operation);
      const decide = deferred.get(request);
      deferred.delete(request);
      const answer = decide ? decide(options) : undefined;
      // The store's own answer skips every onResponse, so the freshness
      // check that runs there runs here (SPEC §13 "Freshness mode").
      if (answer) requireFresh(request.method, options, answer);
      return answer;
    },
  };
  return options?.signal ? { middleware: [binder], signal: options.signal } : { middleware: [binder] };
}

/**
 * The operation each executor-bound Request belongs to. Bound on a client
 * built with an executor (whose ExecutorRequest carries it); on the default
 * stack only a link sibling's request (SPEC section 24) binds one, for the
 * retry loop, whose path lookup cannot map a link's route.
 */
const operations = new WeakMap<Request, OperationInfo>();

/** Binds `request` to the operation it belongs to. */
export function bindOperation(request: Request, operation: OperationInfo): void {
  operations.set(request, operation);
}

/** The operation `request` was bound to, if any. */
export function operationFor(request: Request): OperationInfo | undefined {
  return operations.get(request);
}

/** Binds `request` to `options` without applying anything. */
export function bindRequestOptions(request: Request, options: RequestOptions): void {
  bound.set(request, snapshotRequestOptions(options)!);
}

/**
 * Applies a call's options to one SDK-built request, just before it goes to the
 * transport: caller headers (replacing same-named non-owned headers), then
 * `configure`, then binds the request actually sent. Returns that request.
 *
 * `configure` may change anything but the request's origin, its method and
 * its `Idempotency-Key` (a different method, or a key added, removed or
 * changed, is refused as `usage`, nothing sent): a replacement
 * Request pointed at another scheme, host or port would carry the
 * Authorization the SDK set there, so it is refused as `usage` and nothing is
 * sent. So is a return that is neither undefined nor a Request.
 */
export function applyRequestOptions(request: Request, options: RequestOptions | undefined): Request {
  if (!options) return request;
  // The cache policy's Cache-Control, before the caller's headers so that a
  // caller Cache-Control replaces it (SPEC §13 "No SDK store").
  applyCachePolicyHeader(request, options);
  const headers = callerHeaders(options);
  if (headers) {
    for (const [name, value] of Object.entries(headers)) {
      request.headers.set(name, value);
    }
  }
  return applyConfigure(request, options);
}

/**
 * Binds the options to `request` and runs their `configure`, without setting
 * the caller's headers again: for a request whose headers are already the
 * complete set (an executor's request, which an app may have changed).
 */
export function applyConfigure(request: Request, options: RequestOptions | undefined): Request {
  if (!options) return request;
  const final = options.configure ? runConfigure(request, options.configure) : request;
  bound.set(final, snapshotRequestOptions(options)!);
  return final;
}

/** Runs `configure` and returns the request to send, refusing a bad return. */
function runConfigure(request: Request, configure: (request: Request) => Request | void): Request {
  const origin = new URL(request.url).origin;
  const method = request.method.toUpperCase();
  // Read before the hook, which may edit the request in place.
  const key = request.headers.get("Idempotency-Key");
  const replaced: unknown = configure(request);
  if (replaced !== undefined && !(replaced instanceof Request)) {
    throw new BasecampError(
      "usage",
      "Request option configure must return undefined or a Request",
      { hint: "Mutate the request in place, or return a replacement Request." },
    );
  }
  const final = (replaced as Request | undefined) ?? request;
  if (new URL(final.url).origin !== origin) {
    throw new BasecampError("usage", "Request option configure may not change the request's origin (scheme, host or port)");
  }
  // Retry eligibility and the cache were decided for this method: a GET's
  // retries applied to a write would repeat it when a response is lost.
  if (final.method.toUpperCase() !== method) {
    throw new BasecampError("usage", "Request option configure may not change the request's method");
  }
  // The key is the SDK's, as the method is (SPEC §13 "Idempotency Keys"):
  // every attempt it sends carries the key it set, or none where it set none.
  if (final.headers.get("Idempotency-Key") !== key) {
    throw new BasecampError("usage", "Request option configure may not add, remove or change the Idempotency-Key", {
      hint: "Pass your own key as a caller header (headers: { \"Idempotency-Key\": ... }); every attempt then carries it.",
    });
  }
  return final;
}
