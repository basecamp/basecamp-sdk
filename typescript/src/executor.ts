/**
 * The request executor (SPEC §13 "Request Executor").
 *
 * A client built with `executor` hands every API request (each call, each
 * page of a walk, each multipart upload, a download's first hop) to it as an
 * {@link ExecutorRequest} and steps aside: no auth, no retry, no ETag cache, no
 * redirect policy. The executor returns the final `Response`, which the SDK
 * maps (SPEC §6) and decodes as it always has.
 *
 * {@link defaultExecutor} is the SDK's own stack (auth, retry by
 * `idempotent`, the default transport's redirect policy) as an executor, for
 * an app that wants to wrap it rather than replace it.
 */

import type { AuthStrategy } from "./auth-strategy.js";
import { bearerAuth } from "./auth-strategy.js";
import type { TokenProvider } from "./client.js";
import { BasecampError, Errors, noteCacheDirective, renderThrown } from "./errors.js";
import metadata from "./generated/metadata.js";
import type { OperationInfo } from "./hooks.js";
import { createDefaultTransport, recordCredentialHeaders, refuseUnsendableCredentials } from "./redirect.js";
import { isInProgressRefusal } from "./fresh-after.js";
import { applyConfigure, bindRequestOptions, type RequestOptions } from "./request-options.js";
import type { PageWalkStaging } from "./page-walk.js";
import { assertCredentialBaseUrl, assertRequestTimeoutMs, isSameOriginAllowingLocalhost, normalizeDevelopmentHttpHosts } from "./security.js";
import {
  DEFAULT_RETRY_CONFIG,
  DOWNLOAD_RETRY_CONFIG,
  NO_RETRY_CONFIG,
  TerminalRetryError,
  WithheldRetry,
  executeWithRetry,
  type RetryConfig,
  type RetryGate,
} from "./retry.js";

// =============================================================================
// Types
// =============================================================================

/**
 * Where a request body's bytes come from: bytes in memory, a `Blob` (a
 * `File` included), or a function that opens a fresh stream of them. The
 * function may be called again for a resend (a retry; a write's 307/308 is
 * never followed), so it must start from the first byte each time.
 */
export type RequestBodySource = Uint8Array | Blob | (() => ReadableStream<Uint8Array>);

/**
 * A raw request body the caller builds, for the `application/octet-stream`
 * uploads (`attachments.create`, `campfires.createUpload`), so a large file
 * is never held in memory and its progress reaches the caller's UI.
 *
 * Progress under the SDK's own stack: a stream source reports each chunk as
 * the platform pulls it from the stream; bytes and `Blob` sources, which
 * the platform sends whole, report once (`sent === total`) when the response
 * arrives. Streaming a request body needs `fetch` with `duplex: "half"`
 * support: Node 18+, Deno and Bun do; among browsers, Chromium-based ones
 * (over HTTP/2 or HTTP/3), while Firefox and Safari refuse a stream body, so
 * in a browser pass a `Blob` (or `File`) instead.
 */
export interface RequestBody {
  source: RequestBodySource;
  /** The body's length in bytes, when known (a stream's is otherwise unknown). */
  length?: number;
  /** Upload progress: bytes sent so far and the total, when known. */
  onProgress?: (sent: number, total: number | undefined) => void;
}

/** A body as the executor receives it: a {@link RequestBody} with its content type. */
export interface ExecutorRequestBody extends RequestBody {
  contentType: string;
}

/**
 * One API request, as the SDK hands it to an executor.
 *
 * JSON bodies arrive as bytes (`source` a `Uint8Array`), multipart bodies as
 * their encoded bytes, and a caller's {@link RequestBody} as given.
 */
export interface ExecutorRequest {
  /** What the call is (the same value the operation hooks see). */
  operation: OperationInfo;
  /** The method the SDK built; never changed after this point. */
  method: string;
  /** Absolute, on the API origin (a walk's next page: same-origin, checked). */
  url: string;
  /** User-Agent, Accept, Content-Type and the caller's validated headers; never Authorization. */
  headers: Headers;
  body: ExecutorRequestBody | null;
  /**
   * Whether resending it after a lost answer is safe: an idempotent request,
   * or a create carrying an `Idempotency-Key` built while the client's API
   * origin honours keys (SPEC §13; resend it only with the same key).
   */
  idempotent: boolean;
  /**
   * The operation's own retry policy (SPEC §7), read-only: what the default
   * executor would do. The SDK never retries under an app executor and does
   * not check what the executor does with it.
   */
  readonly retryPolicy: RetryPolicy;
  /** The call's options, values untouched. */
  requestOptions: RequestOptions;
  /** The call's cancellation (the same signal as `requestOptions.signal`). */
  signal: AbortSignal | undefined;
}

/**
 * An operation's retry policy (SPEC §7), from the same per-operation metadata
 * the SDK's own stack uses. `maxAttempts` is 1 when the request is not
 * retry-eligible (not idempotent, and not a keyed create built while the API
 * origin honours `Idempotency-Key`). A `Retry-After` at a retried status
 * replaces the computed delay. For such a keyed create, a 409 whose error
 * body's `code` is `idempotency_in_progress` is retried too, though `retryOn`
 * does not list it.
 */
export interface RetryPolicy {
  readonly maxAttempts: number;
  /** Statuses the default executor retries. */
  readonly retryOn: readonly number[];
  readonly baseDelayMs: number;
  readonly backoff: "exponential" | "linear" | "constant";
}

/** The retry policy for an operation, by name, as the default stack would apply it. */
export function retryPolicyFor(operation: string, idempotent: boolean): RetryPolicy {
  const meta = (metadata.operations as Record<string, { retry?: RetryConfig } | undefined>)[operation];
  // A download's hop 1 has §14's own set, not the general GET one.
  const declared = operation === DOWNLOAD_HOP_1 ? DOWNLOAD_RETRY_CONFIG : (meta?.retry ?? DEFAULT_RETRY_CONFIG);
  return Object.freeze({
    maxAttempts: idempotent ? declared.maxAttempts : 1,
    retryOn: Object.freeze([...declared.retryOn]),
    baseDelayMs: declared.baseDelayMs,
    backoff: declared.backoff,
  });
}

/**
 * Sends one API request and returns the final response, whatever its status:
 * an integer from 200 to 599. A 1xx (interim) or a number outside 100 to 599
 * is refused with `usage`, naming it, before the SDK maps anything.
 *
 * Throw {@link CacheMissError} for an `only-if-cached` request it cannot
 * answer (or return a 504), {@link TimeoutError} when it gave up waiting, and
 * let an abort of `request.signal` reject as the platform does. Any other
 * throw is the app's own error and reaches the caller as thrown, the same
 * instance, unwrapped (SPEC §13); only a download's first hop projects it to
 * the fixed `network` error, since a transport's error there can render the
 * signed URL (SPEC §9, §14). A `Response` built by hand has an empty `url`;
 * the SDK then takes `request.url` as where it came from.
 */
export interface RequestExecutor {
  (request: ExecutorRequest): Promise<Response>;
  /**
   * Whether this executor calls a body's `onProgress` as bytes go out
   * (SPEC §13 "Bodies"); absent means false. Set it as a property on the
   * function. The SDK never depends on progress firing: a caller showing
   * progress reads `client.supportsUploadProgress` and shows an indeterminate
   * state otherwise.
   */
  readonly supportsUploadProgress?: boolean;
  /**
   * Optional page-walk staging (SPEC §13 "Page walks", {@link PageWalkStaging}):
   * set both `beginWalk` and `finishWalk` as properties on the function to
   * have the SDK begin each walk before its first page and finish it, once,
   * when it ends. Without both, the executor does not stage.
   */
  readonly beginWalk?: PageWalkStaging["beginWalk"];
  readonly finishWalk?: PageWalkStaging["finishWalk"];
}

/** The executor's staging calls, when it implements both. */
export function stagingOf(executor: RequestExecutor): PageWalkStaging | undefined {
  return typeof executor.beginWalk === "function" && typeof executor.finishWalk === "function"
    ? (executor as RequestExecutor & PageWalkStaging)
    : undefined;
}

/** Where {@link markNotModified} records the mark; shared across copies of the SDK. */
const NOT_MODIFIED: unique symbol = Symbol.for("@37signals/basecamp.notModified");

/**
 * Marks a response an executor returns as a revalidation (SPEC §13
 * "Revalidated responses"): its cache sent validators, the origin answered
 * *this* request 304, and the response is the stored 200. Not for a response
 * the cache served as fresh without asking the origin, nor for a cache-only
 * answer: set wrongly, it hides a change. Returns the same response.
 *
 * The SDK reads it on a GET answered 2xx only: `client.observe` and
 * `client.observePages` count it as their store's 304, and the request hooks
 * report it as `fromCache`. The mark rides on this response object alone, so
 * a wrapper that builds a new response decides for itself.
 *
 * @example
 * ```ts
 * if (answer.status === 304) return markNotModified(storedResponse(entry));
 * ```
 */
export function markNotModified(response: Response): Response {
  Object.defineProperty(response, NOT_MODIFIED, { value: true, configurable: true });
  return response;
}

/** Whether an executor marked `response` with {@link markNotModified}. */
export function isNotModified(response: Response): boolean {
  return (response as Response & { [NOT_MODIFIED]?: boolean })[NOT_MODIFIED] === true;
}

/** Where {@link markWalkTag} records the tag; shared across copies of the SDK. */
const WALK_TAG: unique symbol = Symbol.for("@37signals/basecamp.walkTag");

/**
 * Gives a cache-only answer the page-walk tag stored with its entry (SPEC §13
 * "Page walks"): the `tag` of the `PageWalk` the request that last
 * stored or refreshed the entry carried, none when that request carried none.
 * An empty string is none. The SDK reads it on a GET answered 2xx only, and
 * `observePages`' cache pass joins a stored page to the next only when their
 * tags name the same walk. An executor that keeps no tags returns none, and
 * its cache emissions hold the first page alone. Returns the same response.
 *
 * @example
 * ```ts
 * if (policy === "cache-only" && entry) return markWalkTag(storedResponse(entry), entry.walkTag);
 * ```
 */
export function markWalkTag(response: Response, tag: string | undefined): Response {
  Object.defineProperty(response, WALK_TAG, { value: tag ?? "", configurable: true });
  return response;
}

/** The walk tag an executor gave `response` with {@link markWalkTag}, if any. */
export function walkTagOf(response: Response): string | undefined {
  const tag = (response as Response & { [WALK_TAG]?: unknown })[WALK_TAG];
  return typeof tag === "string" && tag !== "" ? tag : undefined;
}

/** An executor's typed miss: a cache-only read found nothing stored. Maps to `cache_miss`. */
export class CacheMissError extends Error {
  constructor(message = "Nothing is cached for this request") {
    super(message);
    this.name = "CacheMissError";
  }
}

/** An executor gave up waiting. Maps to a retryable `network` error. */
export class TimeoutError extends Error {
  constructor(message = "The request timed out") {
    super(message);
    this.name = "TimeoutError";
  }
}

// =============================================================================
// Bodies
// =============================================================================

/** True for a caller-built {@link RequestBody} (as opposed to raw bytes or a string). */
export function isRequestBody(value: unknown): value is RequestBody {
  return (
    typeof value === "object" &&
    value !== null &&
    !(value instanceof ArrayBuffer) &&
    !ArrayBuffer.isView(value) &&
    "source" in value
  );
}

/** The length a body declares, or that its bytes or Blob have. */
export function bodyLength(body: RequestBody): number | undefined {
  if (body.length !== undefined) return body.length;
  if (body.source instanceof Uint8Array) return body.source.byteLength;
  if (typeof Blob !== "undefined" && body.source instanceof Blob) return body.source.size;
  return undefined;
}

function safeProgress(body: RequestBody, sent: number, total: number | undefined): void {
  try {
    body.onProgress?.(sent, total);
  } catch {
    // A progress callback never fails the upload.
  }
}

/**
 * Opens a body for one send. A stream source is opened lazily, on the
 * platform's first pull, so a request built and never sent (an app executor's
 * case) never opens it; each chunk pulled is reported to `onProgress`.
 */
export function openBody(body: RequestBody): { init: Uint8Array | Blob | ReadableStream<Uint8Array>; stream: boolean } {
  const source = body.source;
  if (typeof source !== "function") return { init: source, stream: false };
  const total = bodyLength(body);
  let reader: ReadableStreamDefaultReader<Uint8Array> | undefined;
  let sent = 0;
  const stream = new ReadableStream<Uint8Array>({
    async pull(controller) {
      reader ??= source().getReader();
      const { done, value } = await reader.read();
      if (done) {
        controller.close();
        return;
      }
      sent += value.byteLength;
      controller.enqueue(value);
      safeProgress(body, sent, total);
    },
    async cancel(reason) {
      await reader?.cancel(reason);
    },
  }, { highWaterMark: 0 }); // Demand-driven: nothing is pulled (or opened) until a consumer reads.
  return { init: stream, stream: true };
}

/** Stream factories that can open their stream only once (a caller's bare `ReadableStream`). */
const sentOnce = new WeakSet<object>();

/**
 * Marks `open` as a factory that can open its stream only once. A body over
 * it is sent once: never retried, never resent across a 307 or 308, so the
 * answer to that one send reaches the caller as §6 maps it (SPEC §18).
 */
export function markSentOnce(open: () => ReadableStream<Uint8Array>): void {
  sentOnce.add(open);
}

/** True for a body whose stream can be opened only once. */
export function sendsOnce(body: RequestBody | null | undefined): boolean {
  return body != null && typeof body.source === "function" && sentOnce.has(body.source);
}

/** Reports a bytes or Blob body as sent, once its response has arrived. */
export function reportWholeBodySent(body: RequestBody | undefined): void {
  if (!body || typeof body.source === "function") return;
  const length = bodyLength(body);
  if (length !== undefined) safeProgress(body, length, length);
}

/** Caller-built bodies, bound to the Request that carries them. */
const requestBodies = new WeakMap<Request, RequestBody>();

/** Binds a caller-built body to the request that carries it. */
export function bindRequestBody(request: Request, body: RequestBody): void {
  requestBodies.set(request, body);
}

/** The caller-built body bound to `request`, if any. */
export function requestBodyFor(request: Request): RequestBody | undefined {
  return requestBodies.get(request);
}

/** Raw openapi-fetch clients built with an app executor. */
const executorClients = new WeakSet<object>();

/** Marks a raw client as built with an app executor. */
export function markExecutorClient(client: object): void {
  executorClients.add(client);
}

/** True when `client` was built with an app executor. */
export function usesExecutor(client: object): boolean {
  return executorClients.has(client);
}

/** The base URL each raw client was configured with. */
const configuredBases = new WeakMap<object, string>();

/** Records the base URL `client` was configured with (the walk rule's origin). */
export function markClientBase(client: object, baseUrl: string): void {
  configuredBases.set(client, baseUrl);
}

/** The base URL `client` was configured with, when the SDK built it. */
export function clientBase(client: object): string | undefined {
  return configuredBases.get(client);
}

// =============================================================================
// Mapping an executor's outcome
// =============================================================================

/**
 * Maps a throw from an app executor to what the caller sees (SPEC §13 table).
 * Only the outcomes §13 defines are translated: {@link CacheMissError} becomes
 * `cache_miss`, a {@link TimeoutError} (or a `DOMException` named
 * `TimeoutError`) a retryable `network` error. An abort of the call's signal
 * (the platform's cancellation, or a `DOMException` named `AbortError`)
 * propagates unwrapped, as does a BasecampError the executor chose to throw.
 * Anything else is the app's own error (SPEC §13 "The executor's own errors
 * are the app's") and reaches the caller as it was thrown: the same instance,
 * a thrown non-Error value included, never wrapped as `network`.
 */
export function mapExecutorError(error: unknown, signal: AbortSignal | undefined): unknown {
  if (signal?.aborted) return error;
  if (error instanceof BasecampError) return error;
  if (error instanceof CacheMissError) {
    return new BasecampError("cache_miss", error.message, {
      retryable: false,
      hint: "Nothing is cached for this request; read it with the default cache policy to fetch it.",
      cause: error,
    });
  }
  if (error instanceof TimeoutError || (error instanceof DOMException && error.name === "TimeoutError")) {
    return Errors.network("The request executor timed out", error);
  }
  return error;
}

/**
 * The error a request hook's `error` field carries for a failed attempt: the
 * thrown value itself when it is an Error (the same instance the caller gets,
 * SPEC §13), else an Error naming it, with the value as its `cause`.
 */
export function hookError(error: unknown): Error {
  return isError(error) ? error : new Error(renderThrown(error), { cause: error });
}

/** An Error from any realm (an iframe's, a `node:vm` context's), which `instanceof` misses. */
function isError(value: unknown): value is Error {
  if (value instanceof Error) return true;
  try {
    return Object.prototype.toString.call(value) === "[object Error]";
  } catch {
    return false; // a Proxy or a throwing toStringTag getter: not an Error we can vouch for
  }
}


// =============================================================================
// The default executor
// =============================================================================

/** Options for {@link defaultExecutor}: the client's own stack, as an executor. */
export interface DefaultExecutorOptions {
  /** OAuth access token or async function that returns one. */
  accessToken?: TokenProvider;
  /** Authentication strategy (alternative to accessToken). */
  auth?: AuthStrategy;
  /** Retry 429 and 503 (and network errors) on idempotent requests (defaults to true). */
  enableRetry?: boolean;
  /** Each request's time budget across its attempts, in milliseconds (defaults to 30000). */
  requestTimeoutMs?: number;
  /**
   * The transport beneath it. Defaults to the platform `fetch` under the
   * SDK's redirect policy (SPEC §13 "Never across an origin").
   */
  fetch?: (request: Request) => Promise<Response>;
  /**
   * The API base URL the client is configured with (defaults to
   * `https://3.basecampapi.com`). A request to another origin is refused,
   * with `usage`, before it is authenticated or sent; localhost is allowed
   * for development, as for the client.
   */
  baseUrl?: string;
  /**
   * Hosts whose `baseUrl` may use plain `http://`, as for the client's
   * `developmentHttpHosts`: exact, case-insensitive bare hosts, any port.
   * Set it only in debug builds. It exempts them from HTTPS only: a request
   * off `baseUrl`'s origin is still refused, to a listed host too.
   */
  developmentHttpHosts?: readonly string[];
}

/** The operation a download's hop 1 is sent as, which no executor follows. */
const DOWNLOAD_HOP_1 = "DownloadURL";

/** The API origin {@link defaultExecutor} serves when given no `baseUrl`. */
const DEFAULT_BASE_URL = "https://3.basecampapi.com";

/** A URL's origin, for an error message: never its path or query. */
function originOf(url: string): string {
  try {
    return new URL(url).origin;
  } catch {
    return "an unparseable URL";
  }
}

function retryConfigFor(request: ExecutorRequest): RetryConfig {
  if (!request.idempotent) return NO_RETRY_CONFIG;
  // A hand-built request may lack the policy; fall back to the metadata.
  const policy = request.retryPolicy ?? retryPolicyFor(request.operation.operation, true);
  return { ...policy, retryOn: [...policy.retryOn] };
}

/**
 * The SDK's own stack as a {@link RequestExecutor}: authenticates every
 * attempt, retries an idempotent request on 429 and 503 (honouring
 * `Retry-After`) and on network errors, never retries an `only-if-cached`
 * 504, applies the call's `configure`, opens a stream body once per attempt,
 * and sends through the default transport and its redirect policy. It sends
 * the request's headers as given: they already carry the call's headers, and
 * a wrapper's change to them stands. A request off `baseUrl`'s origin is
 * refused with `usage` before any credential is applied. A request
 * that outlives `requestTimeoutMs` rejects with {@link TimeoutError}, and a
 * failure to send with the SDK's `network` error, its cause kept. A write's
 * redirect, refused on any origin, rejects with a non-retryable `api_error`
 * carrying the 3xx's status and request id where the response is readable;
 * it never resolves. In a browser a read's refused redirect (a customized
 * read sent with `redirect: "error"`) rejects as `network`. What the
 * auth strategy or `configure` throws is the app's own and rejects as thrown;
 * a client reads it as any executor's throw, so one shaped like a §13 outcome
 * reads as that outcome.
 *
 * Use it to wrap the SDK's behavior (to log, or to route some operations to
 * your own runtime). It holds no ETag cache, so it never marks a response
 * with {@link markNotModified}, and fires no hooks of its own: a client built
 * on any executor fires request hooks once per execute.
 *
 * @example
 * ```ts
 * const sdk = defaultExecutor({ accessToken });
 * const client = createBasecampClient({
 *   accountId,
 *   executor: (request) => request.operation.service === "Campfires" ? myRuntime(request) : sdk(request),
 * });
 * ```
 */
export function defaultExecutor(options: DefaultExecutorOptions = {}): RequestExecutor {
  const { accessToken, auth, enableRetry = true, requestTimeoutMs = 30000 } = options;
  if (auth && accessToken) {
    throw new BasecampError("usage", "Provide either 'auth' or 'accessToken', not both");
  }
  if (!auth && !accessToken) {
    throw new BasecampError("usage", "Either 'auth' or 'accessToken' is required");
  }
  // Every header the strategy sets is recorded, so the default transport can
  // strip each one from a redirect that leaves the API origin (SPEC §13).
  const credentialHeaders = new Set<string>();
  // A header value the strategy sets that the transport cannot send is
  // refused without the value.
  const authStrategy: AuthStrategy = recordCredentialHeaders(
    refuseUnsendableCredentials(auth ?? bearerAuth(accessToken!)),
    credentialHeaders,
  );
  const transport = options.fetch ?? createDefaultTransport(undefined, undefined, credentialHeaders);
  const baseUrl = options.baseUrl ?? DEFAULT_BASE_URL;
  // The configuration a client refuses is refused here too, before any send:
  // this executor holds the credential.
  assertCredentialBaseUrl(baseUrl, normalizeDevelopmentHttpHosts(options.developmentHttpHosts));
  assertRequestTimeoutMs(requestTimeoutMs);

  const execute = async (request: ExecutorRequest): Promise<Response> => {
    if (!isSameOriginAllowingLocalhost(request.url, baseUrl)) {
      throw new BasecampError(
        "usage",
        `Refusing to send credentials to a different origin than the configured base URL: ${originOf(request.url)}`,
        { hint: "A request executor may not move a request off the API origin; pass defaultExecutor({ baseUrl }) to name it." },
      );
    }
    const declared = retryConfigFor(request);
    const body = request.body;
    // A body that can be opened once is sent once (SPEC §18).
    const config: RetryConfig = { ...declared, maxAttempts: enableRetry && !sendsOnce(body) ? declared.maxAttempts : 1 };
    const timeout = AbortSignal.timeout(requestTimeoutMs);
    const signal = request.signal ? AbortSignal.any([request.signal, timeout]) : timeout;

    // A keyed create (SPEC §13 "Idempotency Keys"): a POST built carrying a
    // key while its origin honours keys. The key that counts is the one each
    // attempt carries after configure; `sentKey` is the last one sent.
    const requestKey = request.method.toUpperCase() === "POST" ? request.headers.get("Idempotency-Key") : null;
    const keyed = request.method === "POST" && request.idempotent && requestKey !== null;
    let sentKey: string | null = null;

    const makeAttempt = async (attempt: number): Promise<Response> => {
      const headers = new Headers(request.headers);
      if (body && !headers.has("Content-Type")) headers.set("Content-Type", body.contentType);
      try {
        await authStrategy.authenticate(headers);
      } catch (error) {
        throw new TerminalRetryError(error);
      }
      const opened = body ? openBody(body) : undefined;
      let built = new Request(request.url, {
        method: request.method,
        headers,
        body: opened?.init ?? null,
        signal,
        // A download's hop 1 is never followed (SPEC §14): its redirect is
        // the dispatch to hop 2, which the SDK makes itself.
        ...(request.operation.operation === DOWNLOAD_HOP_1 ? { redirect: "manual" } : {}),
        ...(opened?.stream ? { duplex: "half" } : {}),
      } as RequestInit);
      bindRequestOptions(built, request.requestOptions);
      try {
        // The request's headers are the complete set (the call's included,
        // as the app may have changed them): only configure runs here.
        built = applyConfigure(built, request.requestOptions);
      } catch (error) {
        throw new TerminalRetryError(error);
      }
      // A resend of a keyed create under a key other than the one the attempt
      // before it sent (configure changed or removed it) is withheld before
      // the transport: the call ends with that attempt's outcome.
      const key = requestKey !== null ? built.headers.get("Idempotency-Key") : null;
      if (attempt > 1 && keyed && key !== sentKey) {
        void built.body?.cancel().catch(() => {});
        throw new WithheldRetry();
      }
      sentKey = key;
      const response = noteCacheDirective(built.headers, await transport(built));
      reportWholeBodySent(body ?? undefined);
      return response;
    };

    // A keyed create built while its origin honours keys (SPEC §13
    // "Idempotency Keys") also retries a 409 whose error body's code is
    // idempotency_in_progress: the first attempt is still running. Any other
    // 409 stays final. Its eligibility was decided when the request was
    // built, but only an attempt that sent the request's key, as configure
    // left it, is resent: one whose configure removed or replaced the key is
    // sent once.
    const inProgress: RetryGate | undefined = keyed
      ? { eligible: () => sentKey === requestKey, retryAlso: (response) => isInProgressRefusal(response) }
      : undefined;

    const noop = () => {};
    try {
      return await executeWithRetry(makeAttempt, config, { begin: noop, finalize: noop, retrying: noop }, signal, inProgress);
    } catch (error) {
      // What the app's own code threw while preparing an attempt (its auth
      // strategy, its `configure`) is the app's, not a failure to send, and
      // leaves as it was thrown, ahead of the deadline check: neither gets the
      // timeout's signal, so a rejection that lands after the deadline was not
      // caused by it. The client reads it by its shape like any executor's
      // throw (SPEC §13): one shaped like an outcome (a TimeoutError, a
      // CacheMissError, a DOMException named TimeoutError or AbortError) reads
      // as that outcome; anything else reaches the caller unchanged.
      // The one exception is the deadline's own abort, which `configure` can
      // raise from the Request's signal: that is this executor's timeout.
      if (error instanceof TerminalRetryError) {
        if (timeout.aborted && !request.signal?.aborted && error.reason === timeout.reason) throw new TimeoutError();
        throw error.reason;
      }
      if (timeout.aborted && !request.signal?.aborted) throw new TimeoutError();
      // This executor's verdict is the SDK's own (SPEC §13): a client on it
      // passes what an executor throws as it is, so the mapping a client once
      // applied to its failures is applied here, where they arise. The
      // caller's cancellation and a BasecampError pass as they are; a
      // transport failure is `network`,
      // its cause kept, so an app wrapping this executor sees what it always has.
      // So do the typed outcomes a custom `fetch` beneath may throw
      // (CacheMissError, TimeoutError): the client maps them as it always has.
      if (request.signal?.aborted || error instanceof BasecampError) throw error;
      if (error instanceof CacheMissError || error instanceof TimeoutError) throw error;
      // An abort- or timeout-shaped DOMException from beneath is the client's
      // to read as §13's outcome, as it always has been.
      if (error instanceof DOMException && (error.name === "AbortError" || error.name === "TimeoutError")) throw error;
      const cause = error instanceof Error ? error : new Error(renderThrown(error), { cause: error });
      const message = `The request executor failed to send the request: ${cause.message}`;
      // A keyed POST's failure to send is its lost response (SPEC §13 "The
      // key on an ambiguous failure"): it carries the key and is not
      // retryable, as on the client's own stack, since a blind resend
      // duplicates on an origin that does not honour keys. A create built
      // while the origin honours keys was already resent under its key above.
      // The key it carries is the one the request was sent under, after
      // configure, or none.
      const key = requestKey !== null ? sentKey : null;
      if (!key) throw Errors.network(message, cause);
      throw new BasecampError("network", message, {
        retryable: false,
        hint: "The create may or may not have happened: check, or resend it under the same Idempotency-Key",
        cause,
        idempotencyKey: key,
      });
    }
  };
  // It reports a stream body per chunk as the platform pulls it, and bytes or a
  // Blob once, whole, when the response arrives.
  return Object.assign(execute, { supportsUploadProgress: true });
}
