import type { AuthStrategy } from "./auth-strategy.js";
import type { BasecampHooks, OperationInfo, RequestInfo } from "./hooks.js";
import { BasecampError, Errors, errorFromResponse, noteCacheDirective, renderThrown } from "./errors.js";
import { safeInvoke } from "./hooks.js";
import { isNotModified } from "./executor.js";
import { requireFresh, type Consistency } from "./fresh-after.js";
import {
  applyRequestOptions,
  bindOperation,
  bindRequestOptions,
  refuseConfigureUnderExecutor,
  withoutPageWalk,
  type RequestOptions,
} from "./request-options.js";
import {
  DOWNLOAD_RETRY_CONFIG,
  TerminalRetryError,
  executeWithRetry,
  type RetryConfig,
  type RetryEmit,
} from "./retry.js";

/**
 * The fixed hop-1 retry policy (SPEC §14): three total attempts when retry is
 * enabled, retrying network errors plus {429, 502, 503, 504} — never 500 —
 * with exponential backoff, honoring Retry-After at every status in that set. DownloadURL is
 * deliberately absent from behavior-model.json, so the policy is passed to
 * the retry primitive directly rather than looked up by operation. There is
 * no public knob for the attempt count.
 */
const DOWNLOAD_MAX_ATTEMPTS = DOWNLOAD_RETRY_CONFIG.maxAttempts;
const DOWNLOAD_RETRY_ON = DOWNLOAD_RETRY_CONFIG.retryOn;
const DOWNLOAD_RETRY_BASE_DELAY_MS = DOWNLOAD_RETRY_CONFIG.baseDelayMs;

/** The redirects hop 1 dispatches on (SPEC §14 step 3d) and hop 2 refuses. */
const REDIRECT_STATUSES = [301, 302, 303, 307, 308];

/**
 * Result of downloading file content from a URL.
 */
export interface DownloadResult {
  /** File content stream — caller must consume or cancel */
  body: ReadableStream<Uint8Array>;
  /** MIME type of the file */
  contentType: string;
  /** Size in bytes, or -1 if unknown */
  contentLength: number;
  /** Filename extracted from the URL */
  filename: string;
}

/**
 * Extracts a filename from the last path segment of a URL.
 * Falls back to "download" if the URL is unparseable or has no path segments.
 */
export function filenameFromURL(rawURL: string): string {
  try {
    const u = new URL(rawURL);
    const segments = u.pathname.split("/").filter(Boolean);
    if (segments.length === 0) return "download";
    const last = segments[segments.length - 1]!;
    if (last === "" || last === "." || last === "/") return "download";
    try {
      return decodeURIComponent(last);
    } catch {
      return last;
    }
  } catch {
    return "download";
  }
}

/**
 * A fresh abort-shaped cause for a projected download error (SPEC §9): the
 * same DOMException name as the transport's rejection, fixed text, no URL —
 * or undefined when the rejection was not an abort.
 */
function abortSentinel(err: unknown): Error | undefined {
  if (err instanceof DOMException && (err.name === "AbortError" || err.name === "TimeoutError")) {
    return new DOMException("The operation was aborted", err.name);
  }
  return undefined;
}

/** Parse Content-Length header defensively, returning -1 for missing/invalid values. */
function parseContentLength(headers: Headers): number {
  const raw = headers.get("Content-Length");
  if (!raw) return -1;
  const parsed = parseInt(raw, 10);
  return Number.isFinite(parsed) && parsed >= 0 ? parsed : -1;
}

/** Dependencies for createDownloadURL factory */
interface DownloadDeps {
  authStrategy: AuthStrategy;
  userAgent: string;
  baseUrl: string;
  hooks?: BasecampHooks;
  requestTimeoutMs: number;
  /** false collapses hop 1 to exactly one attempt (SPEC §14). */
  enableRetry: boolean;
  /**
   * Test seam for the fixed policy's backoff base. Not wired to any client
   * option — production callers omit it and get the 1-second base.
   */
  retryBaseDelayMs?: number;
  /**
   * Under an app executor: sends hop 1 through it, exactly once (SPEC §13
   * "Downloads"). Hop 2 never goes through it.
   */
  execute?: (request: Request) => Promise<Response>;
  /**
   * The client's read-your-writes tokens (SPEC §13): hop 1 is a GET, so it
   * carries them and its answer's token is captured. Under an executor the
   * client's execute path does both.
   */
  consistency?: Consistency;
  /**
   * The caller's own `fetch` option, raw — never the client's middleware
   * pipeline, which would authenticate a second time. Every hop-1 attempt
   * without an executor is handed to it as a built `Request` with
   * `redirect: "manual"` (SPEC §14 "Hop Transports"). Absent, hop 1 goes on
   * `globalThis.fetch`, resolved per request. Hop 2 never sees it: a caller's
   * fetch is where an app adds its own credentials.
   */
  fetch?: (request: Request) => Promise<Response>;
  /**
   * Hop 2's transport: receives only the bare signed GET (no credential, no
   * caller headers, `redirect: "manual"`, the timeout and caller signal).
   * Absent, hop 2 goes on `globalThis.fetch`, resolved per request.
   */
  signedDownloadFetch?: (request: Request) => Promise<Response>;
}

/**
 * Creates a downloadURL function bound to the client's auth and configuration.
 *
 * Handles the full download flow: URL rewriting to the configured API host,
 * authenticated first hop (which typically 302s to a signed download URL),
 * and unauthenticated second hop to fetch the actual file content. Common
 * inputs include storage blob URLs from <bc-attachment> elements and any
 * other signed-download URL that routes through the API. Neither hop follows
 * a redirect on its own: hop 1's is the dispatch to hop 2, and a redirect on
 * hop 2 is an error (SPEC §14 "Hop-2 Redirect Policy").
 */
export function createDownloadURL(
  deps: DownloadDeps,
): (rawURL: string, requestOptions?: RequestOptions) => Promise<DownloadResult> {
  const {
    authStrategy, userAgent, baseUrl, hooks, requestTimeoutMs, enableRetry, retryBaseDelayMs, execute,
    fetch: callerFetch, signedDownloadFetch,
  } = deps;
  // Resolved per request, so test interceptors that patch it (MSW) apply.
  const hop1Fetch = (request: Request): Promise<Response> =>
    callerFetch ? callerFetch(request) : globalThis.fetch(request);

  return async (rawURL: string, requestOptions?: RequestOptions): Promise<DownloadResult> => {
    // Validation
    if (!rawURL) {
      throw new BasecampError("usage", "download URL is required");
    }
    let parsed: URL;
    try {
      parsed = new URL(rawURL);
    } catch {
      throw new BasecampError("usage", "download URL must be an absolute URL");
    }
    if (parsed.protocol !== "http:" && parsed.protocol !== "https:") {
      throw new BasecampError("usage", "download URL must be an absolute URL");
    }
    // The call's options are refused as usage before anything is sent, and
    // the call uses its own snapshot of them from here on.
    // A download is no walk's page (SPEC §13 "Page walks").
    requestOptions = withoutPageWalk(requestOptions);
    if (execute) refuseConfigureUnderExecutor(requestOptions);

    // Operation hooks
    const op: OperationInfo = {
      service: "Client",
      operation: "DownloadURL",
      resourceType: "download",
      isMutation: false,
    };

    const start = performance.now();
    safeInvoke(hooks, "onOperationStart", op);

    let operationError: Error | undefined;
    try {
      // URL rewriting: replace origin with baseUrl origin, preserve path+query
      const base = new URL(baseUrl);
      const rewrittenURL = `${base.origin}${parsed.pathname}${parsed.search}${parsed.hash}`;

      // Hop 1: Authenticated API request (capture redirect), under the fixed
      // hop-1 retry policy. Attempt 1's auth runs here, outside the loop, so
      // a failing strategy surfaces raw without request hooks — matching the
      // client path, where the middleware authenticates before the loop.
      const headers = new Headers({
        "User-Agent": userAgent,
      });
      if (!execute) await authStrategy.authenticate(headers);

      const downloadRetryConfig: RetryConfig = {
        maxAttempts: enableRetry ? DOWNLOAD_MAX_ATTEMPTS : 1,
        baseDelayMs: retryBaseDelayMs ?? DOWNLOAD_RETRY_BASE_DELAY_MS,
        backoff: "exponential",
        retryOn: DOWNLOAD_RETRY_ON,
      };

      // Hooks render this flow's URL as origin+path only (SPEC §9): the
      // caller's URL can smuggle a signed query through the rewrite into
      // hop 1. The wire request keeps the query; only the rendering is
      // projected.
      const hookURL = `${base.origin}${parsed.pathname}`;
      const requestInfoFor = (attempt: number): RequestInfo => ({
        method: "GET",
        url: hookURL,
        attempt,
      });

      // The download path has no lifecycle middleware, so the emit seams fire
      // the hooks directly. executeWithRetry finalizes only the attempts it
      // abandons; the terminal outcome is finalized after the loop below.
      //
      // A hop-1 transport failure reaches hooks projected too (SPEC §9): the
      // raw fetch error, like the URL, can render the signed query, so every
      // network-failed attempt (statusCode 0) hands hooks the fixed network
      // error. Status retries carry the loop's status error untouched, and the
      // auth-refresh terminal path below finalizes with the strategy's own
      // error, which is not a transport rendering.
      let currentAttempt = 1;
      let attemptStart = performance.now();
      let lastStatusCode = 0;
      // The attempt whose end has fired: a cancellation during a retry's
      // backoff reaches the terminal path after the loop already ended it.
      let endedAttempt = 0;
      const endAttempt = (statusCode: number, error?: Error, fromCache = false) => {
        if (endedAttempt === currentAttempt) return;
        endedAttempt = currentAttempt;
        const durationMs = Math.round(performance.now() - attemptStart);
        safeInvoke(hooks, "onRequestEnd", requestInfoFor(currentAttempt), {
          statusCode,
          durationMs,
          fromCache,
          ...(error ? { error } : {}),
        });
      };
      const projectedNetworkError = () => Errors.network("Network error");
      const emit: RetryEmit = {
        begin: (attempt) => {
          currentAttempt = attempt;
          attemptStart = performance.now();
          safeInvoke(hooks, "onRequestStart", requestInfoFor(attempt));
        },
        finalize: (outcome) => {
          lastStatusCode = outcome.statusCode;
          endAttempt(
            outcome.statusCode,
            outcome.error && outcome.statusCode === 0 ? projectedNetworkError() : outcome.error,
          );
        },
        retrying: (failedAttempt, error, delayMs) => {
          const projected = lastStatusCode === 0 ? projectedNetworkError() : error;
          safeInvoke(hooks, "onRetry", requestInfoFor(failedAttempt), failedAttempt + 1, projected, delayMs);
        },
      };

      const makeAttempt = async (attempt: number): Promise<Response> => {
        if (attempt > 1) {
          // Refresh auth (the token may have rotated since the last attempt),
          // so EVERY hop-1 attempt goes out authenticated. A throwing refresh
          // is terminal: the marker carries it raw past retry classification.
          try {
            await authStrategy.authenticate(headers);
          } catch (error) {
            throw new TerminalRetryError(error);
          }
        }
        // Per-attempt timeout: the controller aborts only its own fetch, and
        // an abort-shaped rejection is terminal in the loop — a request that
        // consumed its whole time budget is a slowness shape a retry tends to
        // repeat, not a transient blip.
        const controller = new AbortController();
        const timeoutId = setTimeout(() => controller.abort(), requestTimeoutMs);
        try {
          // The call's options: its headers, configure and cancellation.
          const signal = requestOptions?.signal
            ? AbortSignal.any([requestOptions.signal, controller.signal])
            : controller.signal;
          const attemptHeaders = new Headers(headers);
          // The tokens live now, before the caller's headers (SPEC §13 "Attach").
          const ticket = execute ? undefined : deps.consistency?.begin(attemptHeaders, "GET", requestOptions, rewrittenURL);
          const request = new Request(rewrittenURL, {
            method: "GET",
            headers: attemptHeaders,
            redirect: "manual",
            signal,
          });
          let prepared = request;
          if (requestOptions) {
            // Applying them is attempt preparation: a refusal (a configure that
            // leaves the origin) is terminal, surfaced as it is, never retried.
            try {
              prepared = applyRequestOptions(request, requestOptions);
            } catch (error) {
              throw new TerminalRetryError(error);
            }
            // A configure that returned a following Request is put back to
            // "manual": hop 1 never follows (SPEC §13 Redirect Handling), and a
            // followed redirect would carry the call's credentials to storage.
            if (prepared.redirect !== "manual") {
              prepared = new Request(prepared, { redirect: "manual" });
              bindRequestOptions(prepared, requestOptions);
            }
          }
          // Marks a 504 answering only-if-cached: a cache miss, never retried.
          const answered = noteCacheDirective(prepared.headers, await hop1Fetch(prepared));
          // Every hop-1 answer from the API origin, a retried one too, before
          // it is dispatched: its token is captured, and it says what the
          // origin does with keys (SPEC §13 "Capture", "Support, per origin").
          // Hop 2, storage's, is never read.
          deps.consistency?.end(ticket, answered, prepared.url);
          return answered;
        } finally {
          clearTimeout(timeoutId);
        }
      };

      let response: Response;
      if (execute) {
        // Hop 1 is one execute (SPEC §13 "Downloads"): no auth, no retry.
        // A classified refusal (configure, cache_miss) and a cancellation pass
        // as they are; any other failure is projected as above (SPEC §9) —
        // an app executor's own error too, which every other call passes
        // through as thrown (SPEC §13): its rendering may carry the signed URL.
        const request = new Request(rewrittenURL, {
          method: "GET",
          headers,
          redirect: "manual",
          ...(requestOptions?.signal ? { signal: requestOptions.signal } : {}),
        });
        if (requestOptions) bindRequestOptions(request, requestOptions);
        bindOperation(request, op);
        emit.begin(1);
        try {
          response = await execute(request);
        } catch (err) {
          const passes = requestOptions?.signal?.aborted || (err instanceof BasecampError && err.code !== "network");
          const surfaced = passes ? err : Errors.network("Network error", abortSentinel(err));
          endAttempt(0, surfaced instanceof Error ? surfaced : projectedNetworkError());
          throw surfaced;
        }
      } else try {
        response = await executeWithRetry(makeAttempt, downloadRetryConfig, emit, requestOptions?.signal);
      } catch (err) {
        if (err instanceof TerminalRetryError) {
          // A retry's auth refresh failed: finalize the live attempt, then
          // surface the strategy's own error raw — auth faults are neither
          // transport failures nor API errors.
          const reason = err.reason;
          endAttempt(0, reason instanceof Error ? reason : new Error(renderThrown(reason), { cause: reason }));
          throw reason;
        }
        // The caller's own cancellation (SPEC §13) surfaces as its abort, as
        // under an executor: never a retryable network error inviting a resend.
        // Its reason is the caller's value, which carries no URL.
        if (requestOptions?.signal?.aborted) {
          const reason: unknown = requestOptions.signal.reason;
          endAttempt(0, reason instanceof Error ? reason : new Error(renderThrown(reason), { cause: reason }));
          throw reason;
        }
        // SPEC §9: the transport's rendering carries the hop-1 URL (and any
        // signed query smuggled into it) — the fixed network error is what the
        // hook and the caller both get. An abort keeps its meaning as a FRESH
        // abort-shaped cause (fixed text, no URL), so a caller can still tell
        // a timeout or cancellation from a connection failure.
        const projected = Errors.network("Network error", abortSentinel(err));
        endAttempt(0, projected);
        throw projected;
      }

      // Terminal attempt's end — the loop deliberately leaves it to us. Hop 1
      // is a GET, so an app executor's revalidation (SPEC §13 "Revalidated
      // responses") reaches the hook as fromCache, as on any other GET; the
      // default stack never marks a response.
      endAttempt(response.status, undefined, response.ok && isNotModified(response));

      // Dispatch on response status
      const isRedirect = REDIRECT_STATUSES.includes(response.status);
      if (isRedirect) {
        // Redirect — extract Location, cancel body, proceed to hop 2
        const location = response.headers.get("Location");
        response.body?.cancel();
        if (!location) {
          throw new BasecampError(
            "api_error",
            `redirect ${response.status} with no Location header`,
          );
        }
        // Resolve relative Location against the rewritten API URL. A Location
        // that fails URL construction is the same credential the dial would
        // carry (SPEC §9), and Node's ERR_INVALID_URL retains its input — so
        // the failure is rendered as the fixed token, never the value.
        let resolvedLocation: string;
        try {
          const resolved = new URL(location, rewrittenURL);
          if (resolved.protocol !== "http:" && resolved.protocol !== "https:") {
            // Parses, but is not dialable: rendered as its origin, as Ruby does.
            throw new BasecampError(
              "api_error",
              `redirect to undialable download URL: ${resolved.protocol}//${resolved.host}`,
            );
          }
          resolvedLocation = resolved.href;
        } catch (err) {
          if (err instanceof BasecampError) throw err;
          throw new BasecampError("api_error", "redirect to undialable download URL: unparsable");
        }

        // Hop 2: fetch from signed URL (no auth, no request hooks, no retry).
        // `redirect: "manual"`, as on hop 1: the signed URL is the one
        // destination the API host named, and a redirect from it is refused below
        // rather than followed wherever the storage host points (#805). Node's
        // fetch hands the redirect back with its status; a browser's yields an
        // opaqueredirect (status 0), which the !ok branch refuses the same way.
        //
        // It is not an API request (SPEC §14 "Hop Transports"), so it goes on
        // signedDownloadFetch or the platform fetch — never the caller's
        // `fetch` or the executor, either of which may add a credential — as
        // a fresh Request carrying no header at all.
        // The platform fetch is called as a method, never detached from its global.
        const hop2Fetch = signedDownloadFetch
          ?? (typeof globalThis.fetch === "function" ? (r: Request) => globalThis.fetch(r) : undefined);
        if (!hop2Fetch) {
          throw new BasecampError("usage", "no transport for the signed download hop", {
            hint: "Pass signedDownloadFetch, or have your executor follow the redirect.",
          });
        }
        // The SDK's timeout bounds the wait for response headers, then stops,
        // so a long body is not cut short; the caller's signal stays on the
        // request and cancels the body too.
        const hop2Controller = new AbortController();
        const hop2Timeout = setTimeout(() => hop2Controller.abort(), requestTimeoutMs);
        const hop2Signal = requestOptions?.signal
          ? AbortSignal.any([requestOptions.signal, hop2Controller.signal])
          : hop2Controller.signal;
        let signedResponse: Response;
        try {
          signedResponse = await hop2Fetch(new Request(resolvedLocation, {
            method: "GET",
            redirect: "manual",
            // No ambient credential either: a browser would otherwise attach
            // its cookies to a same-origin signed URL.
            credentials: "omit",
            signal: hop2Signal,
          }));
        } catch (err) {
          // The caller's own cancellation surfaces as its abort, as on hop 1.
          if (requestOptions?.signal?.aborted) throw requestOptions.signal.reason;
          // SPEC §9: the transport error renders the signed URL — fixed
          // message, never chained. A timeout keeps its meaning as a fresh
          // abort-shaped cause (fixed text, no URL), as on hop 1.
          throw Errors.network("Download failed", abortSentinel(err));
        } finally {
          clearTimeout(hop2Timeout);
        }

        if (REDIRECT_STATUSES.includes(signedResponse.status)) {
          signedResponse.body?.cancel();
          throw new BasecampError(
            "api_error",
            `redirect ${signedResponse.status} on the signed download hop is not followed`,
            { httpStatus: signedResponse.status },
          );
        }

        if (!signedResponse.ok) {
          signedResponse.body?.cancel();
          throw new BasecampError(
            "api_error",
            `download failed with status ${signedResponse.status}`,
            { httpStatus: signedResponse.status },
          );
        }

        if (!signedResponse.body) {
          throw new BasecampError("api_error", "download response has no body");
        }

        return {
          body: signedResponse.body,
          contentType: signedResponse.headers.get("Content-Type") ?? "",
          contentLength: parseContentLength(signedResponse.headers),
          filename: filenameFromURL(rawURL),
        };
      }

      if (response.status >= 200 && response.status < 300) {
        // Direct download — no second hop. Hop 1 is a read of the API like any
        // other: under the require freshness mode its final answer, after
        // retries, must carry Freshness: fresh, on either transport (SPEC §13
        // "Freshness mode"). A 3xx is no success, so the dispatch to hop 2
        // is never judged.
        requireFresh("GET", requestOptions, response, baseUrl);
        if (!response.body) {
          throw new BasecampError("api_error", "download response has no body");
        }

        return {
          body: response.body,
          contentType: response.headers.get("Content-Type") ?? "",
          contentLength: parseContentLength(response.headers),
          filename: filenameFromURL(rawURL),
        };
      }

      // Error response
      throw await errorFromResponse(response);
    } catch (err) {
      if (err instanceof Error) operationError = err;
      throw err;
    } finally {
      safeInvoke(hooks, "onOperationEnd", op, {
        durationMs: Math.round(performance.now() - start),
        error: operationError,
      });
    }
  };
}
