/**
 * The default transport's redirect policy (SPEC §13 "Never across an origin").
 *
 * A transport the app injects (the `fetch` client option) follows its own
 * redirect policy. The SDK's default transport, the platform `fetch`, does
 * not get to: left to itself it carries every header but `Authorization`
 * across an origin, so a caller header (an API key, a tenant tag) would follow
 * a redirect to wherever it points.
 *
 * - **Outside a browser** every request goes out with `redirect: "manual"`
 *   and the SDK follows at most {@link MAX_REDIRECTS} hops itself. A
 *   same-origin hop keeps every header. A hop that leaves the request's origin
 *   carries no credential (SPEC §13 "Redirect Handling"): it keeps only
 *   `User-Agent`, `Accept` and, with a body, `Content-Type`, and none of
 *   those the auth strategy set (see {@link recordCredentialHeaders}); it is
 *   not followed at all
 *   when the call set `configure` (as in Swift and Kotlin), since the SDK
 *   cannot tell what `configure` added. A 3xx the transport does not follow
 *   (that one, a missing or invalid Location, a hop past the limit, a
 *   non-HTTP scheme, a hop from https down to http, a status it does not
 *   follow) is never success: it is an
 *   `api_error` carrying the status, whose message names the Location's
 *   origin and never its path or query. A 304 is not a redirect and passes.
 * - **In a browser** a manual redirect is opaque (status 0, no Location), so
 *   its target cannot be checked. A request carrying caller headers or a
 *   `configure`, any header the SDK does not set itself, or a header the auth
 *   strategy set other than `Authorization`, is sent with `redirect: "error"`, failing closed as a network error; any
 *   other request follows the browser's own policy, which drops
 *   `Authorization` across origins (and a browser never lets script set
 *   `Cookie`).
 */

import type { AuthStrategy } from "./auth-strategy.js";
import { BasecampError } from "./errors.js";
import { ownCallerHeaderNames, requestOptionsFor, type RequestOptions } from "./request-options.js";

/** Most hops the default transport follows outside a browser (fetch's own limit is 20). */
export const MAX_REDIRECTS = 10;

const REDIRECT_STATUSES = new Set([301, 302, 303, 307, 308]);

/**
 * The only headers a hop that leaves the API origin carries (an allowlist, as
 * in Go and Swift): Content-Type only while a body goes with the hop, and none
 * of them when the auth strategy set or changed it. Everything else, whoever
 * set it (a caller header, configure, a raw-client header, a live map changed
 * after validation), stays behind.
 */
const CROSS_ORIGIN_HEADERS = ["user-agent", "accept", "content-type"];

/**
 * Headers the SDK itself sets on a request. In a browser, whose redirects the
 * SDK cannot see, a request carrying any other is customized and fails closed.
 */
const SDK_HEADERS = new Set(["authorization", "user-agent", "accept", "content-type", "if-none-match", "cache-control"]);

/** Headers that describe a request body, dropped when a redirect turns the request into a GET. */
const BODY_HEADERS = ["content-type", "content-encoding", "content-language", "content-location"];

type RequestBodyInit = RequestInit["body"];

type FetchLike = (request: Request, init?: RequestInit) => Promise<Response>;

/** The shape of `globalThis` the detector reads; every member optional. */
export interface RuntimeGlobals {
  process?: { versions?: { node?: string; electron?: string }; type?: string };
  Deno?: unknown;
  Bun?: unknown;
  window?: unknown;
  document?: unknown;
  WorkerGlobalScope?: unknown;
}

/**
 * True when fetch here is a browser's: one whose `redirect: "manual"` answer
 * is an opaque redirect the SDK cannot read.
 *
 * Decided from what the runtime declares, in this order:
 *
 * 1. A server runtime names itself: Node (`process.versions.node`, which a
 *    test DOM such as jsdom or happy-dom does not remove), Deno, Bun. Not a
 *    browser — except an Electron renderer (`process.type === "renderer"`),
 *    whose fetch is Chromium's.
 * 2. A window with a document is a browser's main thread.
 * 3. A global scope that is a `WorkerGlobalScope` is a dedicated, shared or
 *    service worker.
 * 4. Anything else (Cloudflare Workers and other server-side edge runtimes)
 *    is not a browser.
 *
 * Getting it wrong fails closed either way: a browser taken for a server gets
 * an opaque redirect back, which {@link createDefaultTransport} refuses as a
 * network error; a server taken for a browser sends customized requests with
 * `redirect: "error"`.
 */
export function isBrowserRuntime(g: RuntimeGlobals = globalThis as RuntimeGlobals): boolean {
  const proc = g.process;
  if (proc?.versions?.electron && proc.type === "renderer") return true;
  if (proc?.versions?.node || g.Deno !== undefined || g.Bun !== undefined) return false;
  if (g.window !== undefined && g.document !== undefined) return true;
  const scope = g.WorkerGlobalScope;
  if (typeof scope === "function" && (g as object) instanceof (scope as new () => object)) return true;
  return false;
}

/**
 * Whether a request is customized: its call set caller headers (other than
 * one the SDK set among them) or configure,
 * or it carries any header the SDK does not set itself, or one of the SDK's
 * that the auth strategy set (other than Authorization, which a browser drops
 * across origins itself).
 */
function customizes(request: Request, options: RequestOptions | undefined, credentialHeaders: ReadonlySet<string>): boolean {
  // A header the SDK set among the call's (a merge-safe read's Cache-Control)
  // is the SDK's: it customizes nothing.
  if (options && (options.configure !== undefined || ownCallerHeaderNames(options).length > 0)) return true;
  for (const [name] of request.headers) {
    if (!SDK_HEADERS.has(name)) return true;
  }
  return [...credentialHeaders].some((name) => name !== "authorization" && request.headers.has(name));
}

/**
 * The error for a 3xx the default transport does not follow (SPEC §13
 * "Redirect Handling"): never success, always `api_error` with the status.
 * The message names the Location's origin only; its path or query may be signed.
 */
function notFollowed(status: number, location: URL | null, why: string): BasecampError {
  const where = location ? ` to ${location.protocol === "http:" || location.protocol === "https:" ? location.origin : location.protocol}` : "";
  return new BasecampError("api_error", `A ${status} redirect${where} was not followed: ${why}`, {
    httpStatus: status,
    retryable: false,
  });
}

/**
 * Refuses a header value Headers cannot carry without the value. Headers
 * refuses CR, LF, NUL or a character above U+00FF with a TypeError that quotes
 * the whole value, and a credential is exactly what a strategy sets, so the
 * value is tried on a scratch Headers first and refused as an `auth_required`
 * error naming no value and keeping no cause (SPEC §12, "The secrets are a
 * closed set"). An invalid name is left to Headers' own error, which quotes
 * only the name.
 */
function assertSendable(name: string, value: string): void {
  const scratch = new Headers();
  scratch.set(name, "");
  try {
    scratch.set(name, value);
  } catch {
    throw new BasecampError("auth_required", "auth strategy set a header that is not a valid header value", {
      hint: "Check the access token or session value for a stray character",
    });
  }
}

/**
 * The Headers an auth strategy writes into. Its own `set` and `append` refuse a
 * value Headers cannot carry without the value, and since the strategy holds
 * this object and nothing else (a `forEach` callback's third argument and
 * `valueOf()` are this object too), every write the strategy makes is judged.
 */
class CredentialHeaders extends Headers {
  constructor(init: Headers) {
    super(init);
    const { set, append } = Headers.prototype;
    Object.defineProperties(this, {
      set: {
        value: (name: string, value: string) => {
          assertSendable(name, value);
          set.call(this, name, value);
        },
      },
      append: {
        value: (name: string, value: string) => {
          assertSendable(name, value);
          append.call(this, name, value);
        },
      },
    });
  }
}

/**
 * Wraps `strategy` so a header value it sets that the transport cannot send is
 * refused without the value. The strategy writes into a CredentialHeaders
 * copy of the request's headers, and what it leaves there is copied back.
 * Only its header writes are judged: anything else the strategy or its token
 * provider throws, a failed fetch of the token included, reaches the caller as
 * it was.
 */
export function refuseUnsendableCredentials(strategy: AuthStrategy): AuthStrategy {
  return {
    async authenticate(headers: Headers): Promise<void> {
      const written = new CredentialHeaders(headers);
      await strategy.authenticate(written);
      // Collected first: deleting while iterating a Headers skips entries.
      for (const name of Array.from(headers.keys())) {
        if (!written.has(name)) headers.delete(name);
      }
      for (const [name, value] of written) headers.set(name, value);
    },
  };
}

/**
 * Wraps `strategy` so every header name it adds or changes is recorded in
 * `names` (lower-cased). The strategy is caller code: a cookie or a signed
 * header it adds is as much a credential as a bearer token, and the transport
 * strips every name recorded here from a hop that leaves the API origin. The
 * set only grows, so it names at least what the strategy set on any request
 * before that request reaches the transport.
 */
export function recordCredentialHeaders(strategy: AuthStrategy, names: Set<string>): AuthStrategy {
  return {
    async authenticate(headers: Headers): Promise<void> {
      const before = new Map(headers);
      try {
        await strategy.authenticate(headers);
      } finally {
        for (const [name, value] of headers) {
          if (before.get(name) !== value) names.add(name.toLowerCase());
        }
      }
    },
  };
}

/**
 * Request bodies that can be opened again for a resend without buffering:
 * the bodies of `RequestBody` uploads, a stream from its factory and bytes or
 * a Blob as themselves (so a resend keeps its length, and a Blob is never
 * teed into memory). Anything else is replayed from a clone taken before the
 * first send.
 */
const reopeners = new WeakMap<Request, () => RequestBodyInit>();

/** Registers how to re-open `request`'s body for a redirect resend. */
export function setBodyReopener(request: Request, reopen: () => RequestBodyInit): void {
  reopeners.set(request, reopen);
}

/**
 * Requests whose body the transport neither clones nor resends, each with the
 * reason a 307 or 308 that would resend it is refused: a caller's upload
 * stream handed on by configure (see noteConfiguredBody), or one that can be
 * read only once (see noteSentOnce).
 */
const unreplayable = new WeakMap<Request, string>();

/**
 * Records that configure replaced a request whose body is the caller's
 * reopenable upload stream. A replacement can carry that stream on in more
 * ways than the transport can tell apart: built from the SDK's request, given
 * `request.body`, a `clone()` (a tee of it), or a body derived from it by a
 * `pipeThrough` or a reader. Reopening the SDK's stream could resend bytes
 * configure transformed, and cloning the replacement could hold the whole
 * upload in memory. So any replacement with a body is sent once, and a 307 or
 * 308 that would resend it is refused, even when its body is configure's own.
 */
export function noteConfiguredBody(original: Request, sent: Request): void {
  if (sent !== original && sent.body !== null) {
    unreplayable.set(
      sent,
      "it would resend an upload body that configure replaced, which the SDK can neither reopen as sent nor hold in memory",
    );
  }
}

/** Request bodies the SDK's own auth middleware passed on (see noteSdkBody). */
const sdkBodies = new WeakSet<ReadableStream<Uint8Array>>();

/**
 * Records `request`'s body as the one the SDK built. A later middleware that
 * sets a body of its own, or rebuilds the request, gives it another stream,
 * so carriesSdkBody tells whether the request still carries the SDK's.
 */
export function noteSdkBody(request: Request): void {
  if (request.body !== null) sdkBodies.add(request.body);
}

/** True when `request`'s body is the one noteSdkBody recorded. */
export function carriesSdkBody(request: Request): boolean {
  return request.body !== null && sdkBodies.has(request.body);
}

/**
 * Records that `request`'s body is a stream that can be read only once (a
 * caller's bare `ReadableStream`): it is sent once, and a 307 or 308 that
 * would resend it is refused rather than followed with nothing to send.
 */
export function noteSentOnce(request: Request): void {
  if (request.body !== null) unreplayable.set(request, "it would resend an upload stream that can be read only once");
}

/**
 * The SDK's default transport: the platform `fetch` (resolved per request, so
 * test interceptors that patch `globalThis.fetch` are honoured) under the
 * redirect policy above.
 */
export function createDefaultTransport(
  fetchImpl: FetchLike = (request, init) => globalThis.fetch(request, init),
  browser: () => boolean = () => isBrowserRuntime(),
  credentialHeaders: ReadonlySet<string> = new Set(),
): (request: Request) => Promise<Response> {
  return async (request) => {
    const options = requestOptionsFor(request);
    // A request built not to be followed (a download's hop 1) goes out as it
    // is, and its 3xx comes back to the caller.
    if (request.redirect === "manual") {
      const response = await fetchImpl(request, { redirect: "manual" });
      // A browser's answer to it is opaque: no status, no Location to dispatch on.
      if (response.type === "opaqueredirect") {
        throw new TypeError("redirect could not be read: the platform returned an opaque redirect");
      }
      return response;
    }
    if (browser()) {
      return customizes(request, options, credentialHeaders) ? fetchImpl(request, { redirect: "error" }) : fetchImpl(request);
    }
    return followManually(request, options, fetchImpl, credentialHeaders);
  };
}

async function followManually(
  request: Request,
  options: RequestOptions | undefined,
  fetchImpl: FetchLike,
  credentialHeaders: ReadonlySet<string>,
): Promise<Response> {
  const origin = new URL(request.url).origin;
  const reopen = reopeners.get(request);
  // A replay source for 307/308, which resend the body. A stream body the
  // caller can re-open is opened again instead; any other is cloned before the
  // first send consumes it.
  const once = unreplayable.get(request);
  const source = !reopen && once === undefined && request.body !== null ? request.clone() : undefined;

  let current = request;
  let left = false;
  // Once a hop turns the request into a GET its body is gone for the rest of
  // the chain: a later 307/308 resends the GET as it is, never the original body.
  let bodyGone = false;
  for (let hops = 0; ; hops++) {
    const response = await fetchImpl(current, { redirect: "manual" });
    if (response.type === "opaqueredirect") {
      // A runtime taken for a server whose fetch answers like a browser's.
      throw new TypeError("redirect could not be followed: the platform returned an opaque redirect");
    }
    const status = response.status;
    // A 304 is not a redirect: it answers a validator (the ETag cache's, or
    // the caller's). After a cross-origin hop dropped the validators it
    // answers none the request sent, so no store may answer it.
    if (status === 304 && left) {
      void response.body?.cancel().catch(() => {});
      throw new BasecampError("api_error", "A 304 answered a redirected request that carried no validator", {
        httpStatus: 304,
        retryable: false,
      });
    }
    if (status < 300 || status > 399 || status === 304) return response;
    // An empty Location is no Location: resolved, it would name this same URL.
    const location = response.headers.get("Location")?.trim() || null;
    void response.body?.cancel().catch(() => {});
    if (!REDIRECT_STATUSES.has(status) || location === null) {
      throw notFollowed(status, null, location === null ? "it carries no Location" : "the SDK follows only 301, 302, 303, 307 and 308");
    }

    let next: URL;
    try {
      next = new URL(location, current.url);
    } catch {
      throw notFollowed(status, null, "its Location is not a valid URL");
    }
    if (hops + 1 > MAX_REDIRECTS) {
      throw notFollowed(status, next, `the request was already redirected ${MAX_REDIRECTS} times`);
    }
    if (next.protocol !== "http:" && next.protocol !== "https:") {
      throw notFollowed(status, next, `the SDK does not follow a redirect to ${next.protocol}`);
    }
    // A hop from https down to http would send the request, and a 307/308's
    // body, in plaintext (SPEC §13 "Redirect Handling"), as Go and Ktor refuse.
    if (next.protocol === "http:" && new URL(current.url).protocol === "https:") {
      throw notFollowed(status, next, "it would downgrade the request from https to http");
    }

    const crossOrigin = next.origin !== origin;
    if (crossOrigin && options?.configure) {
      throw notFollowed(
        status,
        next,
        "it leaves the API origin and the call's request options set configure, which may have added a credential the SDK cannot see by name",
      );
    }

    const method = current.method.toUpperCase();
    const toGet = (status === 303 && method !== "HEAD") || ((status === 301 || status === 302) && method === "POST");
    let headers = new Headers(current.headers);
    let body: RequestBodyInit = null;
    if (toGet) {
      for (const name of BODY_HEADERS) headers.delete(name);
      bodyGone = true;
    } else if (!bodyGone && once !== undefined) {
      throw notFollowed(status, next, once);
    } else if (!bodyGone && (current.body !== null || source || reopen)) {
      body = reopen ? reopen() : source ? source.clone().body : null;
    }
    if (crossOrigin || left) {
      const kept = new Headers();
      for (const name of CROSS_ORIGIN_HEADERS) {
        const value = headers.get(name);
        if (value === null || credentialHeaders.has(name)) continue;
        if (name === "content-type" && body === null) continue;
        kept.set(name, value);
      }
      headers = kept;
      left = true;
    }

    current = new Request(next, {
      method: toGet ? "GET" : current.method,
      headers,
      body,
      signal: request.signal,
      ...(body !== null ? { duplex: "half" } : {}),
    } as RequestInit);
  }
}
