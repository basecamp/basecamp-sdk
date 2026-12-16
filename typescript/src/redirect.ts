/**
 * The default transport's redirect policy (SPEC §13 "Never across an origin").
 *
 * A transport the app injects (the `fetch` client option) follows its own
 * redirect policy. The SDK's default transport, the platform `fetch`, does
 * not get to: left to itself it carries every header but `Authorization`
 * across an origin, so a caller header (an API key, a tenant tag) would follow
 * a redirect to wherever it points.
 *
 * Only a read (GET or HEAD) is ever followed. A write's 3xx is its answer,
 * on any origin: bc3 302s a recurring schedule entry's PUT to its occurrence,
 * which takes a PUT as a one-off edit of that occurrence.
 *
 * - **Outside a browser** every request goes out with `redirect: "manual"`
 *   and the SDK follows a read at most {@link MAX_REDIRECTS} hops itself. A
 *   same-origin hop keeps every header. A hop that leaves the request's origin
 *   carries no credential (SPEC §13 "Redirect Handling"): it keeps only
 *   `User-Agent` and `Accept`, and neither when the auth strategy set it
 *   (see {@link recordCredentialHeaders}); it is not followed at all
 *   when the call set `configure` (as in Swift and Kotlin), since the SDK
 *   cannot tell what `configure` added. A 3xx the transport does not follow
 *   (a write's, that one, a missing or invalid Location, a hop past the
 *   limit, a non-HTTP scheme, a hop from https down to http, a Location
 *   carrying a username or password, a status it does not follow) is never
 *   success: it is an `api_error` carrying the status and the response's
 *   request id, whose message names the Location's origin and never its
 *   userinfo, path or query. A 304 is not a redirect and passes.
 * - **In a browser** a manual redirect is opaque (status 0, no Location), so
 *   its target cannot be checked. A write is sent with `redirect: "manual"`,
 *   and its opaque redirect is a non-retryable `api_error`, never resent. A
 *   read carrying caller headers or a `configure`, any header the SDK does
 *   not set itself, or a header the auth strategy set other than
 *   `Authorization`, is sent with `redirect: "error"`, failing closed as a
 *   network error; any other read
 *   follows the browser's own policy, which drops `Authorization` across
 *   origins (and a browser never lets script set `Cookie`).
 */

import type { AuthStrategy } from "./auth-strategy.js";
import { BasecampError } from "./errors.js";
import { ownCallerHeaderNames, requestOptionsFor, type RequestOptions } from "./request-options.js";

/** Most hops the default transport follows outside a browser (fetch's own limit is 20). */
export const MAX_REDIRECTS = 10;

const REDIRECT_STATUSES = new Set([301, 302, 303, 307, 308]);

/**
 * The only headers a hop that leaves the API origin carries (an allowlist, as
 * in Go and Swift), and neither when the auth strategy set or changed it. Only
 * a read is followed, so no body, and no Content-Type, goes with a hop.
 * Everything else, whoever set it (a caller header, configure, a raw-client
 * header, a live map changed after validation), stays behind.
 */
const CROSS_ORIGIN_HEADERS = ["user-agent", "accept"];

/** Whether a request is a read: the only kind the default transport follows. */
function isRead(method: string): boolean {
  const upper = method.toUpperCase();
  return upper === "GET" || upper === "HEAD";
}

/**
 * Whether the parser took userinfo out of a Location, empty or not. The WHATWG
 * parser drops an empty one ("https://:@host") and accepts many spellings of
 * an authority (extra slashes, backslashes, a bare "http:@host"), so the raw
 * text is not judged by its shape here. An "@" can only end userinfo: a host
 * may not hold one, and a path, query or fragment keeps it as data, whatever
 * dot segments the parser removes around it. So the Location is parsed again
 * with every "@" written as "%40", and it carried userinfo exactly when that
 * parse fails or lands on another host.
 */
function hadUserinfo(location: string, base: string, parsed: URL): boolean {
  try {
    return new URL(location.replaceAll("@", "%40"), base).host !== parsed.host;
  } catch {
    return true;
  }
}

function requestIdOf(response: Response): string | undefined {
  return response.headers.get("X-Request-Id") ?? undefined;
}

/**
 * Headers the SDK itself sets on a request. In a browser, whose redirects the
 * SDK cannot see, a request carrying any other is customized and fails closed.
 */
const SDK_HEADERS = new Set(["authorization", "user-agent", "accept", "content-type", "if-none-match", "cache-control"]);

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
 * an opaque redirect back, which {@link createDefaultTransport} refuses (a
 * read's as a network error, a write's as a terminal `api_error`); a server
 * taken for a browser sends customized reads with `redirect: "error"` and
 * writes with `redirect: "manual"`.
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
 * "Redirect Handling"): never success, always `api_error` with the status and
 * the response's request id. The message names the Location's origin only; its
 * path or query may be signed.
 */
function notFollowed(response: Response, location: URL | null, why: string): BasecampError {
  const status = response.status;
  const where = location ? ` to ${location.protocol === "http:" || location.protocol === "https:" ? location.origin : location.protocol}` : "";
  return new BasecampError("api_error", `A ${status} redirect${where} was not followed: ${why}`, {
    httpStatus: status,
    retryable: false,
    requestId: requestIdOf(response),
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
 * The SDK's default transport: the platform `fetch` (resolved per request, so
 * test interceptors that patch `globalThis.fetch` are honoured) under the
 * redirect policy above.
 */
export function createDefaultTransport(
  fetchImpl: FetchLike = (request, init) => globalThis.fetch(request, init),
  browser: () => boolean = () => isBrowserRuntime(),
  credentialHeaders: ReadonlySet<string> = new Set(),
): (request: Request) => Promise<Response> {
  // A write's redirect is its answer, never a network failure, whatever path
  // sent it unfollowed (a browser, `configure` asking for manual, a runtime
  // whose fetch answers like a browser's): refused as terminal, so the retry
  // loop never resends the write.
  const send: FetchLike = async (request, init) => {
    const response = await fetchImpl(request, init);
    if (isRead(request.method)) return response;
    // A readable 3xx (any path: manual through `configure`, a browser's
    // readable 300) is refused with its status and request id kept.
    if (response.status >= 300 && response.status <= 399 && response.status !== 304) {
      void response.body?.cancel().catch(() => {});
      const raw = response.headers.get("Location")?.trim() || null;
      let location: URL | null = null;
      try {
        location = raw === null ? null : new URL(raw, request.url);
      } catch {
        location = null;
      }
      throw notFollowed(response, location, `the SDK does not follow a redirect of a ${request.method.toUpperCase()} request`);
    }
    if (response.type === "opaqueredirect") {
      void response.body?.cancel().catch(() => {});
      throw new BasecampError(
        "api_error",
        `A redirect answering a ${request.method.toUpperCase()} request was not followed: the SDK does not follow a redirect of a write (the platform hides its status)`,
        { retryable: false },
      );
    }
    return response;
  };
  return async (request) => {
    const options = requestOptionsFor(request);
    // A request built not to be followed (a download's hop 1) goes out as it
    // is, and its 3xx comes back to the caller.
    if (request.redirect === "manual") {
      // A write's 3xx, readable or opaque, is refused in `send`; only a
      // read's (a download's hop 1) comes back to dispatch on.
      const response = await send(request, { redirect: "manual" });
      // A browser's answer to it is opaque: no status, no Location to dispatch on.
      if (response.type === "opaqueredirect") {
        throw new TypeError("redirect could not be read: the platform returned an opaque redirect");
      }
      return response;
    }
    if (browser()) {
      // A browser follows a write's 302 as the write (a PUT stays a PUT), so
      // a write goes out unfollowed; its opaque redirect is refused in `send`.
      if (!isRead(request.method)) return send(request, { redirect: "manual" });
      // A customized read fails closed on any redirect.
      return customizes(request, options, credentialHeaders)
        ? fetchImpl(request, { redirect: "error" })
        : fetchImpl(request);
    }
    return followManually(request, options, send, credentialHeaders);
  };
}

async function followManually(
  request: Request,
  options: RequestOptions | undefined,
  fetchImpl: FetchLike,
  credentialHeaders: ReadonlySet<string>,
): Promise<Response> {
  const origin = new URL(request.url).origin;
  // Only a read is ever followed, so no hop carries a body.
  const reads = isRead(request.method);

  let current = request;
  let left = false;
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
        requestId: requestIdOf(response),
      });
    }
    if (status < 300 || status > 399 || status === 304) return response;
    // An empty Location is no Location: resolved, it would name this same URL.
    const location = response.headers.get("Location")?.trim() || null;
    void response.body?.cancel().catch(() => {});
    if (!REDIRECT_STATUSES.has(status) || location === null) {
      throw notFollowed(response, null, location === null ? "it carries no Location" : "the SDK follows only 301, 302, 303, 307 and 308");
    }

    let next: URL;
    try {
      next = new URL(location, current.url);
    } catch {
      throw notFollowed(response, null, "its Location is not a valid URL");
    }
    // A write is never followed, on any origin: its 3xx is its answer. bc3
    // 302s a recurring schedule entry's PUT to its occurrence, which takes a
    // PUT as a one-off edit of that occurrence; a followed write would make
    // that edit, or, turned into a GET, read the occurrence back as the
    // write's answer though nothing was written.
    if (!reads) {
      throw notFollowed(response, next, `the SDK does not follow a redirect of a ${request.method.toUpperCase()} request`);
    }
    if (hops + 1 > MAX_REDIRECTS) {
      throw notFollowed(response, next, `the request was already redirected ${MAX_REDIRECTS} times`);
    }
    if (next.protocol !== "http:" && next.protocol !== "https:") {
      throw notFollowed(response, next, `the SDK does not follow a redirect to ${next.protocol}`);
    }
    // A hop from https down to http would send the request in plaintext
    // (SPEC §13 "Redirect Handling"), as Go and Ktor refuse.
    if (next.protocol === "http:" && new URL(current.url).protocol === "https:") {
      throw notFollowed(response, next, "it would downgrade the request from https to http");
    }
    // A Location carrying userinfo, on any origin, as Go refuses: Fetch would
    // refuse the hop itself with a TypeError quoting the whole Location, which
    // the retry loop takes for a network failure. `next.origin`, which the
    // message names, carries no userinfo. The parser drops an empty one
    // ("https://:@host"), so the "@" it consumed is counted too.
    if (next.username || next.password || hadUserinfo(location, current.url, next)) {
      throw notFollowed(response, next, "its Location carries a username or password");
    }

    const crossOrigin = next.origin !== origin;
    if (crossOrigin && options?.configure) {
      throw notFollowed(
        response,
        next,
        "it leaves the API origin and the call's request options set configure, which may have added a credential the SDK cannot see by name",
      );
    }

    let headers = new Headers(current.headers);
    if (crossOrigin || left) {
      const kept = new Headers();
      for (const name of CROSS_ORIGIN_HEADERS) {
        const value = headers.get(name);
        if (value === null || credentialHeaders.has(name)) continue;
        kept.set(name, value);
      }
      headers = kept;
      left = true;
    }

    current = new Request(next, { method: current.method, headers, signal: request.signal });
  }
}
