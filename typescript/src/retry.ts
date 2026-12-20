/**
 * The SDK's retry primitive: the attempt loop extracted from the client's
 * retrying fetch so that both the middleware-chained JSON path (client.ts)
 * and the raw-fetch download hop 1 (download.ts) share one budget/backoff/
 * abort policy. The loop is transport-agnostic — callers own attempt
 * preparation (auth, request construction) via `makeAttempt` and hook
 * emission via `RetryEmit`.
 */

// errors.ts imports nothing, so this edge introduces no cycle.
import { BasecampError, errorFromParsedBody, isOnlyIfCachedMiss, parseRetryAfter, renderThrown, retainResponse } from "./errors.js";

/**
 * Retry configuration matching x-basecamp-retry extension schema.
 */
export interface RetryConfig {
  maxAttempts: number;
  baseDelayMs: number;
  backoff: "exponential" | "linear" | "constant";
  retryOn: number[];
}

/** Default retry config used when no operation-specific config is available */
export const DEFAULT_RETRY_CONFIG: RetryConfig = {
  maxAttempts: 3,
  baseDelayMs: 1000,
  backoff: "exponential",
  retryOn: [429, 503],
};

/**
 * A download's hop 1 (SPEC §14): network errors plus {429, 502, 503, 504},
 * never 500, with exponential backoff. DownloadURL is deliberately absent
 * from behavior-model.json, so this is its policy wherever one is asked for:
 * the default stack's download loop, and the `retryPolicy` an executor is
 * handed for hop 1 (which the default executor obeys when wrapped).
 */
export const DOWNLOAD_RETRY_CONFIG: RetryConfig = {
  maxAttempts: 3,
  baseDelayMs: 1000,
  backoff: "exponential",
  retryOn: [429, 502, 503, 504],
};

/** No-retry config for non-idempotent POST operations */
export const NO_RETRY_CONFIG: RetryConfig = {
  maxAttempts: 1,
  baseDelayMs: 0,
  backoff: "constant",
  retryOn: [],
};

const MAX_JITTER_MS = 100;

/**
 * Ceiling on the backoff term (SPEC §7, "Backoff Ceiling"). Jitter is added
 * after the clamp, so the longest single backoff sleep is this plus
 * `MAX_JITTER_MS`.
 */
export const MAX_BACKOFF_DELAY_MS = 30_000;

/**
 * Largest delay `setTimeout` schedules faithfully: Node's timers are backed by
 * a signed 32-bit int, and anything above this is CLAMPED TO 1ms rather than
 * honoured. `client.ts` states the same bound for `AbortSignal.timeout` and
 * `oauth/device.ts` states it in seconds.
 */
const MAX_TIMEOUT_MS = 2_147_483_647;

/**
 * Converts server-directed `Retry-After` seconds into a delay a timer will
 * actually serve.
 *
 * `Retry-After` is exempt from the backoff ceiling above (SPEC §7) — it is the
 * server's instruction, not our computation — but it is not exempt from the
 * platform. Above the 32-bit bound `setTimeout` does not sleep longer, it
 * sleeps 1ms, so an unclamped `Retry-After: 2147484` (a hair over 24.85 days)
 * or any HTTP-date more than that far out becomes a tight retry loop against a
 * server that asked for a month — the exact failure the ceiling exists to
 * prevent, arriving through the one value exempt from it.
 *
 * Clamping rather than falling back to backoff follows `oauth/device.ts`:
 * waiting the longest the platform can schedule honours the throttle, where a
 * ~1s backoff would defeat it.
 *
 * This lives HERE, at the scheduling boundary, and not in the parser. The
 * parser's result is also the public `BasecampError.retryAfter`, and clamping
 * there reported a server's 3000000 to callers as 2147483 — the SDK
 * understating what it was told. Parsing and scheduling are different questions
 * and only one of them has a timer.
 */
export function timerSafeDelayMs(retryAfterSeconds: number): number {
  return Math.min(retryAfterSeconds * 1000, MAX_TIMEOUT_MS);
}

/**
 * Lifecycle seams the retry loop emits through. The loop begins EVERY attempt
 * and finalizes the attempts it abandons (before the backoff sleep); the
 * terminal outcome — the response it returns, or the error it throws — is
 * deliberately NOT finalized here. The caller owns the terminal attempt's end
 * so it can record post-transform results (the client's cache middleware may
 * rewrite a 304 into a cached 200 before its lifecycle middleware finalizes).
 */
export interface RetryEmit {
  /** An attempt is beginning (fired for attempt 1 and every retry). */
  begin(attempt: number): void;
  /** An attempt was abandoned in favor of a retry (never the terminal one). */
  finalize(outcome: { statusCode: number; error?: Error }): void;
  /** A retry is coming: `failedAttempt` just ended, `failedAttempt + 1` is next. */
  retrying(failedAttempt: number, error: Error, delayMs: number): void;
}

/**
 * Marks an error thrown during attempt PREPARATION (e.g. a retry's auth
 * refresh) rather than by the transport. The retry loop rethrows it as-is —
 * no retry classification, no budget spent — and the caller unwraps `reason`
 * so the original error's identity survives to its error path.
 */
export class TerminalRetryError extends Error {
  constructor(readonly reason: unknown) {
    super("attempt preparation failed terminally");
    this.name = "TerminalRetryError";
  }
}

/**
 * Thrown by `makeAttempt` for a resend it prepared but may not send: a keyed
 * create whose `configure` changed or removed the key on this attempt (SPEC
 * §13 "Idempotency Keys"). Nothing was sent; the loop ends the call with the
 * previous attempt's outcome, as it would have surfaced without a retry.
 * Only a loop given a {@link RetryGate} keeps that outcome to return.
 */
export class WithheldRetry extends Error {
  constructor() {
    super("a resend whose idempotency key changed is not sent");
    this.name = "WithheldRetry";
  }
}

/**
 * What makes a keyed create's attempts retry-eligible (SPEC §13 "Idempotency
 * Keys", §7 Gate 2), consulted only once a failure would otherwise be retried
 * under `config` (or is a probe's occasion).
 */
export interface RetryGate {
  /** Whether a resend is safe now: the origin honours keys. Read at each retry decision. */
  eligible(): boolean;
  /**
   * A response retried though `retryOn` does not list it, under the same
   * budget and `Retry-After` honouring: the 409 `idempotency_in_progress`.
   */
  retryAlso?(response: Response): Promise<boolean>;
  /**
   * Called when an attempt failed with no resend allowed: the response it
   * failed with, or undefined for a transport failure (with `error`). May
   * send the call's one probe, which can make {@link eligible} true; the
   * loop reads it again after.
   */
  probe?(response: Response | undefined, error: unknown): Promise<void>;
}

/**
 * Runs `makeAttempt` under the retry policy in `config`.
 *
 * `config.maxAttempts` is a total attempt count — the caller passes the
 * effective budget (e.g. 1 when retry is disabled). Status retry is gated on
 * the declared `retryOn` set, honoring Retry-After at every status in it.
 * Transport errors retry
 * on the same budget, except aborts, which are terminal no matter what the
 * budget says: a caller cancellation must not re-send, and a request-timeout
 * budget is shared by every attempt and backoff — once it fires, a retry
 * would instantly re-reject. Terminal errors are rethrown as-is so their
 * identity survives to the caller.
 *
 * `signal`, when given, is the authoritative abort test: a caller can abort
 * with a CUSTOM reason — AbortController.abort(reason) — and fetch then
 * rejects with that reason, not a DOMException named AbortError. The
 * DOMException check remains for abort-shaped rejections that arrive without
 * an aborted signal (e.g. a per-attempt timeout controller).
 *
 * `gate`, when given, governs a keyed create (SPEC §13 "Idempotency Keys",
 * §7 Gate 2): see {@link RetryGate}.
 */
export async function executeWithRetry(
  makeAttempt: (attempt: number) => Promise<Response>,
  config: RetryConfig,
  emit: RetryEmit,
  signal?: AbortSignal | null,
  gate?: RetryGate,
): Promise<Response> {
  let attempt = 1;
  emit.begin(attempt);
  // A gated (keyed) loop's last failed attempt, kept for a resend the
  // attempt withholds (WithheldRetry): its error, or its response retained.
  let previous: { error: unknown } | { response: Response } | undefined;

  for (;;) {
    let response: Response;
    try {
      response = await makeAttempt(attempt);
    } catch (error) {
      // Attempt preparation failed — the caller marked it terminal. Rethrow
      // the marker itself; the caller unwraps it at its own boundary.
      if (error instanceof TerminalRetryError) {
        throw error;
      }
      // A resend withheld before it was sent ends the call with the attempt
      // before it.
      if (error instanceof WithheldRetry && previous) {
        if ("error" in previous) throw previous.error;
        return previous.response;
      }

      const isAbort =
        signal?.aborted === true ||
        (error instanceof DOMException &&
          (error.name === "AbortError" || error.name === "TimeoutError"));
      // A classified, non-retryable refusal from beneath (the default
      // transport refusing a cross-origin redirect under configure, a
      // cache_miss) is an answer, not a blip.
      const refused = error instanceof BasecampError && !error.retryable;
      if (isAbort || refused || attempt >= config.maxAttempts) {
        throw error;
      }
      if (gate && !gate.eligible()) {
        await gate.probe?.(undefined, error);
        if (!gate.eligible()) throw error;
      }

      // Network-error retry rides the same budget as status retry: a caller
      // that resolves a no-retry policy (maxAttempts 1) is rethrown above
      // after its single attempt.
      const cause = error instanceof Error ? error : new Error(renderThrown(error), { cause: error });
      const delay = calculateBackoffDelay(config, attempt - 1);

      if (gate) previous = { error };
      emit.finalize({ statusCode: 0, error: cause });
      emit.retrying(attempt, cause, delay);

      await sleep(delay, signal ?? undefined);

      // Same placement rationale as the status path below.
      attempt += 1;
      emit.begin(attempt);
      continue;
    }

    // Terminal: a status outside the declared retryOn set, or a spent
    // budget — maxAttempts is a total attempt count, so attempt N is
    // terminal when it equals the cap.
    // An only-if-cached 504 is a cache miss (SPEC §6 step 10): terminal
    // whatever the declared set says — the download hop's set holds 504.
    if (attempt >= config.maxAttempts || isOnlyIfCachedMiss(response)) {
      return response;
    }
    const listed = config.retryOn.includes(response.status) || (await gate?.retryAlso?.(response)) === true;
    if (gate && !gate.eligible()) {
      await gate.probe?.(response, undefined);
      if (!gate.eligible()) return response;
    }
    if (!listed) return response;

    // A Retry-After the origin sent replaces the backoff at EVERY status this
    // branch reaches — the status already passed the declared retryOn gate,
    // and SPEC §6 "Retry-After Honouring" derives honouring from retry
    // eligibility rather than from a status list (a 429-only gate here left a
    // 503 carrying `Retry-After: 120` backing off ~1s). The header goes
    // through errors.ts's parseRetryAfter — the single SPEC §6 implementation
    // — rather than a local parseInt: 0, a negative value and an unparseable
    // one all come back undefined and fall through to backoff, where the local
    // copy this replaced turned them into a zero or negative sleep.
    const retryAfterSeconds = parseRetryAfter(response.headers.get("Retry-After"));
    const delay =
      retryAfterSeconds !== undefined
        ? timerSafeDelayMs(retryAfterSeconds)
        : calculateBackoffDelay(config, attempt - 1);

    // SPEC §7 step 3i: the error handed to onRetry is the status-mapped
    // BasecampError, so a hook sees the same httpStatus and retryAfter the
    // terminal error would carry — the parsed value that governs this very
    // sleep, handed over rather than parsed again, so an HTTP-date crossing
    // a second boundary between the two cannot make the hook's number
    // differ from the wait. Built from the status and headers alone: the
    // body is being discarded below, and the mapper needs none of it.
    const statusError = errorFromParsedBody(
      response,
      null,
      response.headers.get("X-Request-Id") ?? undefined,
      retryAfterSeconds,
    );

    // End the failed attempt before sleeping, so a slow backoff cannot leave
    // an attempt open, then announce the upcoming one.
    emit.finalize({ statusCode: response.status });
    emit.retrying(attempt, statusError, delay);

    // This response is being discarded, so release its stream before we sleep
    // rather than leaving it open across the backoff — otherwise a throttled
    // client holds a connection per in-flight retry and cannot reuse any of
    // them. The multipart transport in services/base.ts already does this.
    // Errors are ignored: the body may already be consumed or closed. A
    // gated loop reads it into memory instead, which releases the stream as
    // surely, so a withheld resend can return this response.
    if (gate) previous = { response: await retainResponse(response) };
    else void response.body?.cancel().catch(() => {});

    await sleep(delay, signal ?? undefined);

    // Begun after the backoff but before any work that can throw. After, so
    // the attempt's duration measures the request rather than the sleep;
    // before, so that if the caller's attempt preparation or the fetch
    // throws, its error path still finds a live attempt to finalize.
    // Starting it later would let onRetry announce an attempt and then never
    // account for it.
    attempt += 1;
    emit.begin(attempt);
  }
}

/**
 * `base * 2**exponent`, computed without ever forming `2**exponent`.
 *
 * JS has no `ldexp`, and `Math.pow(2, e)` is `Infinity` for `e > 1023` — so for
 * a denormal-small base the *product* is still an ordinary number long after the
 * multiplier has overflowed. Scaling in bounded steps keeps every intermediate
 * finite, which is what lets the exponent bound come from the base alone.
 */
function scaleByPowerOfTwo(base: number, exponent: number): number {
  let result = base;
  for (let remaining = exponent; remaining > 0; ) {
    const step = Math.min(remaining, 1000);
    result *= Math.pow(2, step);
    if (!Number.isFinite(result)) return Infinity;
    remaining -= step;
  }
  return result;
}

/**
 * Smallest exponent `e` with `base * 2**e >= MAX_BACKOFF_DELAY_MS`.
 *
 * Computed in the LOG domain rather than as `MAX_BACKOFF_DELAY_MS / base`. That
 * ratio is `Infinity` for any base below ~1.67e-304 ms, and falling back to a
 * fixed 1023 then saturates *early*: such a base reaches only a fraction of the
 * ceiling at exponent 1023, so returning the ceiling there overstates the
 * specified term instead of tracking it. The log form has no such cliff, so the
 * numeric backstop is gone entirely rather than merely made rarer.
 */
function saturatingExponent(base: number): number {
  // log2 is not correctly rounded here, so the estimate can land one either side
  // of the true boundary. Both corrections are bounded.
  let exponent = Math.max(Math.ceil(Math.log2(MAX_BACKOFF_DELAY_MS) - Math.log2(base)), 0);
  while (exponent > 0 && scaleByPowerOfTwo(base, exponent - 1) >= MAX_BACKOFF_DELAY_MS) exponent--;
  while (scaleByPowerOfTwo(base, exponent) < MAX_BACKOFF_DELAY_MS) exponent++;
  return exponent;
}

/**
 * The backoff term, saturating at {@link MAX_BACKOFF_DELAY_MS} (SPEC §7).
 *
 * Shared by both of the SDK's retry loops — this one and the raw multipart
 * loop in `services/base.ts` — so the ceiling cannot be honored on one path
 * and not the other.
 *
 * The clamp is load-bearing rather than defensive. `Math.pow(2, attempt)`
 * reaches `Infinity` at attempt 1024, and `setTimeout` clamps an out-of-range
 * delay to **1ms**: the failure mode of an unbounded backoff in JS is not a
 * long sleep, it is a tight retry loop against a server that is already
 * answering 429/503. Well before that, the computed delays run to millennia.
 *
 * The exponent is compared against the point where the term reaches the ceiling
 * *before* `Math.pow` is evaluated, and that point is derived from the
 * CONFIGURED base — the same contract Go, Kotlin and Swift get from comparing
 * their multiplier against `MAX_BACKOFF_DELAY_MS / base` before multiplying. A
 * fixed exponent cap plus a trailing `Math.min` looks equivalent and is not:
 * for a small enough base the capped product never reaches the ceiling, so the
 * delay plateaus below it forever instead of saturating at it.
 *
 * `attempt` is the 0-indexed retry count (first retry = 0), matching the SPEC
 * §7 `retry_index`.
 */
export function saturatingBackoff(
  baseDelayMs: number,
  backoff: RetryConfig["backoff"],
  attempt: number,
): number {
  const base = baseDelayMs > 0 ? baseDelayMs : 0;
  const index = attempt > 0 ? attempt : 0;
  if (base === 0) return 0;

  let delay: number;
  switch (backoff) {
    case "exponential":
      if (index >= saturatingExponent(base)) return MAX_BACKOFF_DELAY_MS;
      delay = scaleByPowerOfTwo(base, index);
      break;
    case "linear": {
      // Compared before multiplying, so `Infinity * 0`-shaped intermediates
      // never arise. `index + 1` is finite for any finite index.
      const multiplier = index + 1;
      if (multiplier >= MAX_BACKOFF_DELAY_MS / base) return MAX_BACKOFF_DELAY_MS;
      delay = base * multiplier;
      break;
    }
    case "constant":
    default:
      delay = base;
  }

  return Math.min(delay, MAX_BACKOFF_DELAY_MS);
}

export function calculateBackoffDelay(config: RetryConfig, attempt: number): number {
  const delay = saturatingBackoff(config.baseDelayMs, config.backoff, attempt);

  // Add jitter (0-100ms)
  const jitter = Math.random() * MAX_JITTER_MS;
  return delay + jitter;
}

/**
 * Signal-aware sleep for backoff waits: resolves after `ms`, or rejects with
 * the signal's abort reason the moment it fires. Without this, a caller abort
 * or the request-timeout budget expiring during a backoff would leave the
 * request pending for the full delay and then start another attempt — begin,
 * auth refresh, fetch — against an already-aborted signal.
 */
export function sleep(ms: number, signal?: AbortSignal): Promise<void> {
  return new Promise((resolve, reject) => {
    if (signal?.aborted) {
      reject(signal.reason as Error);
      return;
    }
    const onAbort = () => {
      clearTimeout(timer);
      reject(signal!.reason as Error);
    };
    const timer = setTimeout(() => {
      signal?.removeEventListener("abort", onAbort);
      resolve();
    }, ms);
    signal?.addEventListener("abort", onAbort, { once: true });
  });
}
