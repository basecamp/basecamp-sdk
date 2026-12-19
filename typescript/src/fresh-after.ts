/**
 * Read-your-writes tokens and idempotency keys (SPEC §13 "Read-Your-Writes
 * Tokens", "Idempotency Keys").
 *
 * Each client holds one {@link Consistency}: the jar of `Fresh-After` tokens
 * its writes earned, and what its API origin has said about honouring
 * `Idempotency-Key`. Both live in memory for the client's lifetime and are
 * never persisted or shared between clients.
 *
 * The jar sits above the executor seam: tokens go out as request headers and
 * come back as response headers, so an app executor needs nothing new. Against
 * a server that sends no tokens nothing here changes a read, and the only
 * change on the wire is one `Idempotency-Key` header on each POST of an
 * operation that is not idempotent, which such a server ignores, and one
 * `GetMyProfile` after a create's ambiguous failure on a client that has
 * seen no 2xx yet.
 */

import { BasecampError } from "./errors.js";
import { policyOf } from "./cache.js";
import metadata from "./generated/metadata.js";
import type { RequestOptions } from "./request-options.js";

// =============================================================================
// Constants (SPEC Appendix A)
// =============================================================================

/** How long a captured token stays live, in milliseconds (`FRESH_AFTER_TTL`, 15 s). */
export const FRESH_AFTER_TTL_MS = 15_000;
/** The jar's capacity, and the most a read's `Fresh-After` carries. */
export const FRESH_AFTER_MAX_TOKENS = 4;
/** The longest token the SDK captures or absorbs, in characters. */
export const FRESH_AFTER_MAX_TOKEN_LENGTH = 512;
/** The longest request `Fresh-After` the SDK sends, in bytes; the oldest tokens are left off until it fits. */
export const FRESH_AFTER_MAX_HEADER_BYTES = 2048;

/** One token: 1 to 512 characters of `[A-Za-z0-9._-]`, the whole value. */
const TOKEN = new RegExp(`^[A-Za-z0-9._-]{1,${FRESH_AFTER_MAX_TOKEN_LENGTH}}$`);

/** What joins the tokens a read carries. */
const SEPARATOR = ", ";

// =============================================================================
// Freshness mode
// =============================================================================

/**
 * The request-options key the SDK reads for the freshness mode (with
 * `CACHE_POLICY` and `PAGE_WALK`, one of the keys in `values` it reads).
 *
 * @example
 * ```ts
 * // Confirm a write: fails with NotConfirmedError unless the server says the read is fresh.
 * await client.todos.get(id, { values: { [FRESHNESS_MODE]: "require" } });
 * ```
 */
export const FRESHNESS_MODE: unique symbol = Symbol.for("@37signals/basecamp.freshnessMode");

/**
 * Per-call freshness mode (SPEC §13 "Freshness mode"):
 *
 * - `"automatic"`, the default: the jar's live tokens ride on every GET and
 *   HEAD, and the response's `Freshness` changes nothing about the call.
 * - `"require"`: as automatic, and a GET or HEAD that maps to success fails
 *   with {@link NotConfirmedError} unless its response carries
 *   `Freshness: fresh`. Never resent. Every page of a walk must be fresh; a
 *   cache-only read always fails (a store cannot confirm anything).
 * - `"omit"`: no tokens are sent; capture still runs. For a background poller.
 *
 * Anything else under the key is treated as `"automatic"`.
 */
export type FreshnessMode = "automatic" | "require" | "omit";

/** The mode a call's options carry; anything unrecognised is automatic. */
export function freshnessModeOf(options: RequestOptions | undefined): FreshnessMode {
  const value = options?.values?.[FRESHNESS_MODE];
  return value === "require" || value === "omit" ? value : "automatic";
}

/** What a response's `Freshness` says, compared case-sensitively; anything else is unknown. */
export type Freshness = "fresh" | "stale" | "invalid" | "unknown";

/** The response's `Freshness`: `fresh`, `stale` or `invalid` exactly, else `unknown`. */
export function freshnessOf(headers: Headers): Freshness {
  const value = headers.get("Freshness");
  return value === "fresh" || value === "stale" || value === "invalid" ? value : "unknown";
}

/**
 * A read under the `require` freshness mode that the server did not confirm
 * fresh: its response said `stale` or `invalid`, or said nothing (a server
 * from before read-your-writes tokens, an error while it checked, a jar with
 * no live token, or a cache-only read). Keep the pending state and read again
 * later, or fall back to what the app did before: once no token is live (15 s
 * after the write, or after `invalid`), nothing can confirm the write.
 *
 * Not one of the status-mapped errors (it is not a `BasecampError`), and never
 * retryable.
 */
export class NotConfirmedError extends Error {
  /** What the response said: `stale`, `invalid`, or `unknown` when it said nothing usable. */
  readonly freshness: Exclude<Freshness, "fresh">;
  /** The response's HTTP status (a 304 the store resolved reads as its 200). */
  readonly httpStatus: number;
  /** Always false: the SDK never resends it, and a resend has no new token to confirm with. */
  readonly retryable = false;

  constructor(freshness: Exclude<Freshness, "fresh">, httpStatus: number) {
    super(
      freshness === "unknown"
        ? `The read was not confirmed fresh: the response carried no Freshness (HTTP ${httpStatus})`
        : `The read was not confirmed fresh: the server answered Freshness: ${freshness} (HTTP ${httpStatus})`,
    );
    this.name = "NotConfirmedError";
    this.freshness = freshness;
    this.httpStatus = httpStatus;
  }
}

function originOf(url: string): string | undefined {
  try {
    return new URL(url).origin;
  } catch {
    return undefined;
  }
}

function isRead(method: string): boolean {
  const upper = method.toUpperCase();
  return upper === "GET" || upper === "HEAD";
}

/**
 * Fails a read under `require` that maps to success but is not confirmed
 * fresh. A response that maps to an error is left to surface as itself, and
 * any other method or mode is untouched. Called where the response is final:
 * above the store's 304 resolution, on every page of a walk, and on the
 * store's own cache-only answer.
 */
export function requireFresh(method: string, options: RequestOptions | undefined, response: Response, baseUrl?: string): void {
  if (freshnessModeOf(options) !== "require" || !isRead(method) || !response.ok) return;
  // A cache-only answer came from a store, which cannot confirm anything,
  // whatever headers it kept; and an answer from off the API origin (a read
  // redirected elsewhere) is never judged, so its Freshness counts as
  // unknown. A response with no URL (built by hand, or the store's) answered
  // the request where it was sent.
  const origin = baseUrl ? originOf(baseUrl) : undefined;
  const offOrigin = origin !== undefined && response.url !== "" && originOf(response.url) !== origin;
  const freshness = policyOf(options) === "cache-only" || offOrigin ? "unknown" : freshnessOf(response.headers);
  if (freshness === "fresh") return;
  void response.body?.cancel().catch(() => {});
  throw new NotConfirmedError(freshness, response.status);
}

// =============================================================================
// The jar
// =============================================================================

/**
 * A client's read-your-writes tokens (`client.freshAfter`), for traffic the
 * SDK does not send: an app's own networking for some screens, a WebView it
 * hands a token to, a CLI that carries one across processes.
 */
export interface FreshAfterJar {
  /** The live tokens, oldest first. */
  tokens(): string[];
  /**
   * Adds a token received elsewhere, as if it arrived now. It supersedes
   * nothing. A value outside the token grammar (1 to 512 characters of
   * `[A-Za-z0-9._-]`) is refused with a `usage` error.
   */
  absorb(token: string): void;
  /** Drops every token. */
  clear(): void;
}

interface Entry {
  token: string;
  /** Read from the monotonic clock when the token arrived. */
  receivedAt: number;
  /** How many tokens the jar had received before this one. */
  index: number;
}

/**
 * The tokens one request carried, and how many tokens the jar had received
 * when it was built: what its answer is judged against.
 */
export interface FreshTicket {
  readonly started: number;
  readonly carried: ReadonlySet<number>;
}

/** The jar's state. In memory only; JavaScript runs one call's step at a time, so no lock. */
export class TokenJar implements FreshAfterJar {
  #entries: Entry[] = [];
  #received = 0;
  readonly #now: () => number;

  /** `now` is a monotonic clock in milliseconds (`performance.now` unless a test injects one). */
  constructor(now: () => number = () => performance.now()) {
    this.#now = now;
  }

  /** How many tokens the jar has ever received: a request's `started`. */
  get received(): number {
    return this.#received;
  }

  /** The live entries, oldest first; expired ones are dropped. */
  #live(): Entry[] {
    const now = this.#now();
    this.#entries = this.#entries.filter((entry) => now - entry.receivedAt < FRESH_AFTER_TTL_MS);
    return this.#entries;
  }

  tokens(): string[] {
    return this.#live().map((entry) => entry.token);
  }

  absorb(token: string): void {
    if (typeof token !== "string" || !TOKEN.test(token)) {
      throw new BasecampError(
        "usage",
        `A Fresh-After token is 1 to ${FRESH_AFTER_MAX_TOKEN_LENGTH} characters of [A-Za-z0-9._-]`,
        { hint: "Absorb the whole value of a response's Fresh-After header, unchanged." },
      );
    }
    // Supersedes nothing: nothing says what an absorbed token covers.
    this.#add(token, 0);
  }

  clear(): void {
    this.#entries = [];
  }

  /**
   * A response's token `token`, answering a request built when the jar had
   * received `started` tokens (SPEC §13 "Capture"): drops every entry the
   * request's own token covers and any equal one, then adds it.
   */
  capture(token: string, started: number): void {
    this.#add(token, started);
  }

  #add(token: string, started: number): void {
    this.#entries = this.#live().filter((entry) => entry.index >= started && entry.token !== token);
    this.#entries.push({ token, receivedAt: this.#now(), index: this.#received++ });
    while (this.#entries.length > FRESH_AFTER_MAX_TOKENS) this.#entries.shift();
  }

  /**
   * The live entries a read carries: oldest first, joined by ", ", the oldest
   * left off until the value fits in {@link FRESH_AFTER_MAX_HEADER_BYTES}.
   */
  outgoing(): { value: string; carried: Set<number> } | undefined {
    let selected = this.#live();
    // Tokens are ASCII, so a character is a byte.
    while (selected.length > 0 && selected.map((e) => e.token).join(SEPARATOR).length > FRESH_AFTER_MAX_HEADER_BYTES) {
      selected = selected.slice(1);
    }
    if (selected.length === 0) return undefined;
    return { value: selected.map((e) => e.token).join(SEPARATOR), carried: new Set(selected.map((e) => e.index)) };
  }

  /** Drops the entries a request carried that the server could use none of (`Freshness: invalid`). */
  drop(carried: ReadonlySet<number>): void {
    this.#entries = this.#entries.filter((entry) => !carried.has(entry.index));
  }
}

// =============================================================================
// Idempotency keys
// =============================================================================

/**
 * What a header can carry as a key: 1 to 257 characters (255 between a pair
 * of quotes), each in 0x20–0x7E. A caller's key is sent exactly as given,
 * bare or quoted; only a value outside this is refused.
 */
const CARRIABLE_KEY = /^[\x20-\x7E]{1,257}$/;

/** Whether a caller's `Idempotency-Key` can be sent as given (SPEC §13 "The key."). */
export function isCarriableIdempotencyKey(value: string): boolean {
  return CARRIABLE_KEY.test(value);
}

/**
 * A new key (SPEC §13 "The key."): a lowercase version 7 UUID (RFC 9562)
 * between double quotes. Its first 48 bits are `now` in Unix milliseconds,
 * then the version (7), 12 random bits, the variant (10) and 62 more random
 * bits. `now` and `random` are injectable for tests.
 */
export function mintIdempotencyKey(
  now: number = Date.now(),
  random: (bytes: Uint8Array<ArrayBuffer>) => void = (bytes) => { crypto.getRandomValues(bytes); },
): string {
  const bytes = new Uint8Array(16);
  random(bytes.subarray(6));
  let ms = Math.max(0, Math.floor(now));
  for (let i = 5; i >= 0; i--) {
    bytes[i] = ms % 256;
    ms = Math.floor(ms / 256);
  }
  bytes[6] = (bytes[6]! & 0x0f) | 0x70;
  bytes[8] = (bytes[8]! & 0x3f) | 0x80;
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
  return `"${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}"`;
}

/** Whether a POST's operation declares itself idempotent (SPEC §7 Gate 2). */
export function isNaturallyIdempotentPost(operation: string | undefined): boolean {
  if (!operation) return false;
  const meta = (metadata.operations as Record<string, { idempotent?: { natural?: boolean } } | undefined>)[operation];
  return meta?.idempotent?.natural === true;
}

/** Whether a request carries a minted key: a POST of a generated operation that is not idempotent. */
export function needsIdempotencyKey(method: string, operation: string | undefined): boolean {
  return method.toUpperCase() === "POST" && !!operation && !isNaturallyIdempotentPost(operation);
}

/** Whether `headers` carry `Idempotency-Key-Honored: ?1`, the structured-field true, once. */
export function advertisesKeys(headers: Headers): boolean {
  return headers.get("Idempotency-Key-Honored")?.trim() === "?1";
}

/** Refusal codes a server that honours keys answers with (SPEC §13 "Refusals"). */
export const REFUSAL_IN_PROGRESS = "idempotency_in_progress";
export const REFUSAL_UNSUPPORTED = "idempotency_unsupported";

/**
 * The top-level `code` string of a response's error body (SPEC §6), read from
 * a clone so the body stays for its reader; undefined when there is none.
 */
export async function errorBodyCode(response: Response): Promise<string | undefined> {
  if (response.body === null) return undefined;
  try {
    const parsed: unknown = JSON.parse(await response.clone().text());
    const code = typeof parsed === "object" && parsed !== null ? (parsed as { code?: unknown }).code : undefined;
    return typeof code === "string" ? code : undefined;
  } catch {
    return undefined;
  }
}

/**
 * Whether `response` is the 409 a server answers a keyed POST with while the
 * key's first attempt is still running: retried like a 503, its `Retry-After`
 * honoured. Any other 409 is final.
 */
export async function isInProgressRefusal(response: Response): Promise<boolean> {
  return response.status === 409 && (await errorBodyCode(response)) === REFUSAL_IN_PROGRESS;
}

/** Whether `response` refuses a key because its operation takes none: a 400 `idempotency_unsupported`. */
export async function isUnsupportedRefusal(response: Response): Promise<boolean> {
  return response.status === 400 && (await errorBodyCode(response)) === REFUSAL_UNSUPPORTED;
}

/**
 * Whether an attempt's failure leaves unknown whether the server committed
 * it (SPEC §13 "Probe on ambiguity"): a 500, 502 or 504. A 429, a 503 and
 * every other status are answers the server gave on purpose.
 */
export function isAmbiguousStatus(status: number): boolean {
  return status === 500 || status === 502 || status === 504;
}

/** Codes Node's fetch gives a failure to connect: the request was never sent. */
const NOT_SENT = new Set(["ECONNREFUSED", "ENOTFOUND", "EAI_AGAIN", "EAI_NONAME", "ENETUNREACH", "EHOSTUNREACH", "UND_ERR_CONNECT_TIMEOUT"]);

/**
 * Whether a transport failure happened once the request may have been sent:
 * anything but a failure to connect (a refused connection or a failed
 * lookup, which Node's fetch names in its cause's `code`). A platform that
 * names neither (a browser's "Failed to fetch") counts as sent.
 */
export function mayHaveBeenSent(error: unknown): boolean {
  let current: unknown = error;
  for (let depth = 0; depth < 4 && current instanceof Error; depth++) {
    const code = (current as { code?: unknown }).code;
    if (typeof code === "string" && NOT_SENT.has(code)) return false;
    current = current.cause;
  }
  return true;
}

// =============================================================================
// Per client
// =============================================================================

/** What a client knows about its API origin's handling of `Idempotency-Key`. */
export type IdempotencySupport = "unknown" | "honoured" | "not-honoured";

/** A client's jar and its API origin's key support, shared by every path that sends. */
export class Consistency {
  readonly jar: TokenJar;
  #support: IdempotencySupport = "unknown";
  /** The API origin: the only one tokens go to, and the only one whose answers are read. */
  readonly #origin: string | undefined;

  /** `baseUrl` names the API origin; `now` is the jar's clock. */
  constructor(baseUrl?: string, now?: () => number) {
    this.jar = new TokenJar(now);
    this.#origin = baseUrl ? originOf(baseUrl) : undefined;
  }

  /** Whether `url` is on the API origin (any URL when no base URL was given). */
  #onOrigin(url: string): boolean {
    return this.#origin === undefined || originOf(url) === this.#origin;
  }

  /**
   * What the client knows about its API origin's key support (SPEC §13
   * "Support, per origin"): unknown until a response says, for the client's
   * lifetime, never persisted.
   */
  get support(): IdempotencySupport {
    return this.#support;
  }

  /** Whether the API origin honours keys: a keyed POST is retry-eligible (SPEC §7 Gate 2). Read at each decision. */
  get honoured(): boolean {
    return this.#support === "honoured";
  }

  /**
   * Reads one response from the wire for key support: on the API origin,
   * judged by the URL of the hop that answered (`response.url`, or
   * `requestUrl` for a response built by hand), `Idempotency-Key-Honored: ?1`
   * at any status makes it honoured, and a 2xx without it makes it not
   * honoured. Nothing else changes it: a 304 replays an old response's
   * headers, so only its `?1` counts. Called on every attempt, beneath any
   * store.
   */
  observe(response: Response, requestUrl: string): void {
    if (!this.#onOrigin(response.url || requestUrl)) return;
    if (advertisesKeys(response.headers)) this.#support = "honoured";
    else if (response.status >= 200 && response.status < 300) this.#support = "not-honoured";
  }

  /**
   * Prepares one request before the caller's headers are applied: on a GET or
   * HEAD with a live token and a mode other than omit, sets `Fresh-After` and,
   * unless the SDK already set its own, `Cache-Control: no-cache`. Returns the
   * ticket its answer is captured against, or undefined for a cache-only read,
   * which neither sends nor captures a token.
   */
  begin(headers: Headers, method: string, options: RequestOptions | undefined, url: string): FreshTicket | undefined {
    const read = isRead(method);
    if (read && policyOf(options) === "cache-only") return undefined;
    const started = this.jar.received;
    const outgoing = read && freshnessModeOf(options) !== "omit" && this.#onOrigin(url) ? this.jar.outgoing() : undefined;
    if (!outgoing) return { started, carried: new Set() };
    headers.set("Fresh-After", outgoing.value);
    if (!headers.has("Cache-Control")) headers.set("Cache-Control", "no-cache");
    return { started, carried: outgoing.carried };
  }

  /**
   * Reads one response that came back through the executor seam, whatever its
   * method and status, before anything decodes it: reads it for key support,
   * drops the tokens the request carried on `Freshness: invalid`, and
   * captures a `Fresh-After` in the token grammar.
   *
   * Only a response on the API origin is read (SPEC §13 "Capture"), judged
   * by the URL of the hop that answered (`response.url`, or `requestUrl` for
   * a response built by hand): a redirect followed off the origin answers
   * from elsewhere, and is neither captured nor judged.
   */
  end(ticket: FreshTicket | undefined, response: Response, requestUrl: string): void {
    if (!ticket || !this.#onOrigin(response.url || requestUrl)) return;
    this.observe(response, requestUrl);
    if (ticket.carried.size > 0 && response.headers.get("Freshness") === "invalid") this.jar.drop(ticket.carried);
    const token = response.headers.get("Fresh-After");
    if (token !== null && TOKEN.test(token)) this.jar.capture(token, ticket.started);
  }
}
