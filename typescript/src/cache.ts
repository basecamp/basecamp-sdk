/**
 * Response cache and reactive reads (SPEC §17 "Response Cache and Reactive Reads").
 *
 * The cache holds WIRE responses — the bytes and the allowlisted headers the
 * server sent — never decoded models, so a cached body is decoded on every use
 * exactly as a fresh one is. It sits beneath the services, in the HTTP layer:
 * every GET a call makes (each page of a walk included) passes through
 * {@link CacheLayer.send}, steered per call by the {@link CACHE_POLICY} value in
 * the call's request options (SPEC §13).
 */

import { BasecampError } from "./errors.js";
import { callerSetsHeader, type RequestOptions } from "./request-options.js";

/** Bound on {@link InMemoryCache} entries, across partitions (FIFO eviction). */
export const MAX_CACHE_ENTRIES = 1000;

/** Bound on memoized credential hashes (one per Authorization value seen). */
export const MAX_TOKEN_HASH_ENTRIES = 100;

/**
 * The request-options key the SDK reads (the only one in `values` it reads).
 *
 * @example
 * ```ts
 * await client.projects.list(undefined, { values: { [CACHE_POLICY]: "cache-only" } });
 * ```
 */
export const CACHE_POLICY: unique symbol = Symbol.for("@37signals/basecamp.cachePolicy");

/**
 * Per-call cache policy, with the meaning of the matching RFC 9111 request
 * directive: `"default"` revalidates (no directive), `"cache-only"` is
 * `only-if-cached`, `"network-only"` is `no-cache`. Anything else under the
 * key is treated as `"default"`.
 */
export type CachePolicy = "default" | "cache-only" | "network-only";

/** One stored wire response. */
export interface CachedResponse {
  /** The ETag the response carried. */
  etag?: string;
  /** The Last-Modified the response carried. */
  lastModified?: string;
  /** The body as received. */
  body: Uint8Array;
  /** The {@link STORED_HEADERS} the response carried. */
  headers: Record<string, string[]>;
}

type MaybePromise<T> = T | Promise<T>;

/**
 * A store for wire responses, keyed by (partition, url). Methods may be async
 * and may throw: a throwing or validator-less `get` is a miss, a throwing
 * `set`/`remove` is ignored. A store never fails a call.
 */
export interface ResponseCache {
  get(partition: string, url: string): MaybePromise<CachedResponse | undefined | null>;
  set(partition: string, url: string, response: CachedResponse): MaybePromise<void>;
  remove(partition: string, url: string): MaybePromise<void>;
  /** Forgets one partition's entries, and no other's. */
  clear(partition: string): MaybePromise<void>;
  clearAll(): MaybePromise<void>;
  /** True when entries outlive the process (requires a `cacheIdentity`). */
  readonly persistent: boolean;
}

/** The headers a stored response keeps (an allowlist; case-insensitive). */
export const STORED_HEADERS: readonly string[] = [
  "Content-Type",
  "ETag",
  "Last-Modified",
  "Link",
  "X-Total-Count",
  "Cache-Control",
  "Date",
];
const STORED_LOWER = new Map(STORED_HEADERS.map((h) => [h.toLowerCase(), h]));

/**
 * The in-process store `enableCache: true` turns on. Bounded to
 * `maxEntries` across all partitions, evicting the oldest-inserted entry
 * (FIFO, not LRU). Not persistent.
 */
export class InMemoryCache implements ResponseCache {
  readonly persistent = false;
  readonly #entries = new Map<string, { partition: string; response: CachedResponse }>();
  readonly #maxEntries: number;

  constructor(maxEntries: number = MAX_CACHE_ENTRIES) {
    if (!Number.isInteger(maxEntries) || maxEntries < 1) {
      throw new BasecampError("usage", `InMemoryCache maxEntries must be a positive integer, got ${maxEntries}`);
    }
    this.#maxEntries = maxEntries;
  }

  get(partition: string, url: string): CachedResponse | undefined {
    return this.#entries.get(key(partition, url))?.response;
  }

  set(partition: string, url: string, response: CachedResponse): void {
    const k = key(partition, url);
    // A re-set is a new insertion: it moves to the back of the FIFO.
    if (!this.#entries.delete(k)) {
      while (this.#entries.size >= this.#maxEntries) {
        const oldest = this.#entries.keys().next();
        if (oldest.done) break;
        this.#entries.delete(oldest.value);
      }
    }
    this.#entries.set(k, { partition, response });
  }

  remove(partition: string, url: string): void {
    this.#entries.delete(key(partition, url));
  }

  clear(partition: string): void {
    for (const [k, v] of this.#entries) {
      if (v.partition === partition) this.#entries.delete(k);
    }
  }

  clearAll(): void {
    this.#entries.clear();
  }

  /** Number of stored entries, across partitions. */
  get size(): number {
    return this.#entries.size;
  }
}

function key(partition: string, url: string): string {
  // JSON keeps the pair unambiguous whatever characters either half holds.
  return JSON.stringify([partition, url]);
}

/** One emission of {@link CacheLayer.observe}. */
export interface Observed<T> {
  value: T;
  source: "cache" | "network";
  /**
   * Network emissions only: every request of the read was answered 304 from
   * the store, so `value` equals the cached emission's.
   */
  notModified: boolean;
}

// =============================================================================
// Internals shared with the client
// =============================================================================

/** Responses the store answered (a cacheOnly hit, or a 304 replayed as 200). */
const servedFromStore = new WeakSet<Response>();

/** True when the store answered this response rather than the server. */
export function isFromCache(response: Response): boolean {
  return servedFromStore.has(response);
}

/**
 * Per-call recorders for `notModified`, keyed by the options object identity
 * observe created for its network pass. Never a caller-visible values key.
 */
interface Recorder {
  requests: number;
  notModified: number;
}
const recorders = new WeakMap<RequestOptions, Recorder>();

function policyOf(options: RequestOptions | undefined): CachePolicy {
  const value = options?.values?.[CACHE_POLICY];
  return value === "cache-only" || value === "network-only" ? value : "default";
}

function directive(policy: CachePolicy): string | undefined {
  return policy === "cache-only" ? "only-if-cached" : policy === "network-only" ? "no-cache" : undefined;
}

/** The STORED_HEADERS of a header set, canonically named. */
function storedHeaders(headers: Headers): Record<string, string[]> {
  const out: Record<string, string[]> = {};
  headers.forEach((value, name) => {
    const canonical = STORED_LOWER.get(name.toLowerCase());
    if (canonical) out[canonical] = [value];
  });
  return out;
}

function toHeaders(stored: Record<string, string[]> | undefined): Headers {
  const headers = new Headers();
  for (const [name, values] of Object.entries(stored ?? {})) {
    // Re-filtered: a store an app wrote may hold more than the SDK stored.
    if (!STORED_LOWER.has(name.toLowerCase()) || !Array.isArray(values)) continue;
    for (const value of values) {
      try { headers.append(name, String(value)); } catch { /* unsendable value: drop it */ }
    }
  }
  return headers;
}

/**
 * Whether a stored body would decode. The SDK's decode is JSON, so a JSON body
 * (by its stored Content-Type, or with none) must parse; an empty body is a
 * valid no-content answer.
 */
function decodes(entry: CachedResponse): boolean {
  const body = entry.body;
  if (!(body instanceof Uint8Array)) return false;
  if (body.byteLength === 0) return true;
  const contentType = toHeaders(entry.headers).get("Content-Type");
  if (contentType && !/json/i.test(contentType)) return true;
  try {
    JSON.parse(new TextDecoder("utf-8", { fatal: true }).decode(body));
    return true;
  } catch {
    return false;
  }
}

/** A 200 built from a stored entry, carrying the URL it answers for. */
function answer(entry: CachedResponse, headers: Headers, url: string): Response {
  const response = new Response(entry.body.byteLength > 0 ? entry.body.slice() : null, { status: 200, headers });
  // A constructed Response has url ""; pagination resolves Link against it.
  Object.defineProperty(response, "url", { value: url });
  servedFromStore.add(response);
  return response;
}

function hexPrefix(buffer: ArrayBuffer): string {
  return Array.from(new Uint8Array(buffer).slice(0, 8))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

/** The headers a cached GET is planned on: its credential and its validators. */
const PLANNED_HEADERS = ["Authorization", "If-None-Match", "If-Modified-Since"] as const;

export interface CacheLayerOptions {
  store?: ResponseCache;
  cacheIdentity?: string;
}

/** What a transmit beneath the cache reports about each attempt it sends. */
export interface AttemptHooks {
  /** A later attempt, re-signed: re-key it to its credential's partition. */
  rekey?: (attempt: Request) => Promise<void>;
  /**
   * An attempt as it will be sent, after caller headers and configure, with
   * a copy of the headers the SDK gave it before either ran.
   */
  prepared?: (attempt: Request, planned: Headers) => void;
}

/**
 * The client's cache step (SPEC §17 "Cache Algorithm"), one per client.
 * {@link send} wraps every GET the client makes.
 */
/** Vary fields the key already separates: the SDK's fixed Accept, the transport's Accept-Encoding, the partition's credential. */
const KEYED_VARY = new Set(["accept", "accept-encoding", "authorization"]);

/**
 * SPEC §17 step 8: whether a response may be stored. Not when it says
 * `no-store`, nor when it varies on a request header the (partition, url)
 * key cannot tell apart.
 */
function storable(headers: Headers): boolean {
  const directives = (headers.get("Cache-Control") ?? "").split(",").map((d) => d.split("=")[0]!.trim().toLowerCase());
  if (directives.includes("no-store")) return false;
  const vary = (headers.get("Vary") ?? "").split(",").map((v) => v.trim().toLowerCase()).filter((v) => v !== "");
  return vary.every((field) => KEYED_VARY.has(field));
}

export class CacheLayer {
  readonly store: ResponseCache | undefined;
  readonly cacheIdentity: string | undefined;
  readonly #hashes = new Map<string, string>();
  readonly #pending = new Map<string, Promise<string>>();
  // SPEC §17 "Clearing": how many clears this layer has run, and the count at
  // each partition's last one. A GET that began before its partition was
  // cleared stores nothing, even when its response lands after the clear.
  #clears = 0;
  readonly #clearedAt = new Map<string, number>();

  constructor({ store, cacheIdentity }: CacheLayerOptions) {
    if (cacheIdentity !== undefined) {
      if (typeof cacheIdentity !== "string" || cacheIdentity.length === 0) {
        throw new BasecampError("usage", "'cacheIdentity' must be a non-empty string");
      }
      if (cacheIdentity.startsWith("credential:")) {
        throw new BasecampError("usage", "'cacheIdentity' must not begin with \"credential:\", which names derived partitions");
      }
    }
    if (store?.persistent && cacheIdentity === undefined) {
      throw new BasecampError(
        "usage",
        "A persistent cache needs a 'cacheIdentity'",
        { hint: "Name the identity (a user id, an account-and-user pair) so the store survives token refresh and can be cleared per identity." },
      );
    }
    this.store = store;
    this.cacheIdentity = cacheIdentity;
  }

  /**
   * The partition for a request signed with `authorization`, or undefined
   * when there is no cacheIdentity and no Authorization header: no
   * credential, no partition (an auth strategy that signs some other way
   * must name a cacheIdentity to use the store).
   */
  async partitionFor(authorization: string | null): Promise<string | undefined> {
    if (this.cacheIdentity !== undefined) return this.cacheIdentity;
    if (!authorization) return undefined;
    const value = authorization;
    const memo = this.#hashes.get(value);
    if (memo) return memo;
    const pending = this.#pending.get(value);
    if (pending) return pending;
    const promise = (async () => {
      const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
      const partition = "credential:" + hexPrefix(digest);
      if (this.#hashes.size >= MAX_TOKEN_HASH_ENTRIES) {
        const oldest = this.#hashes.keys().next();
        if (!oldest.done) this.#hashes.delete(oldest.value);
      }
      this.#hashes.set(value, partition);
      return partition;
    })();
    this.#pending.set(value, promise);
    promise.finally(() => this.#pending.delete(value)).catch(() => {});
    return promise;
  }

  async #get(partition: string, url: string): Promise<CachedResponse | undefined> {
    const store = this.store!;
    let entry: CachedResponse | undefined | null;
    try {
      entry = await store.get(partition, url);
    } catch {
      await this.#remove(partition, url);
      return undefined;
    }
    if (!entry) return undefined;
    if (!entry.etag && !entry.lastModified) {
      await this.#remove(partition, url);
      return undefined;
    }
    return entry;
  }

  /**
   * Clears `partition` of the store. Counted first, so a GET already in
   * flight, whose response has yet to land, stores nothing there afterwards.
   */
  async clear(partition: string): Promise<void> {
    this.#clears += 1;
    this.#clearedAt.set(partition, this.#clears);
    await this.store!.clear(partition);
  }

  #clearedSince(partition: string, startedAt: number): boolean {
    return (this.#clearedAt.get(partition) ?? 0) > startedAt;
  }

  /** Stores an answer for a GET that began at `startedAt`, unless its partition was cleared since. */
  async #set(partition: string, url: string, entry: CachedResponse, startedAt: number): Promise<void> {
    if (this.#clearedSince(partition, startedAt)) return;
    try { await this.store!.set(partition, url, entry); } catch { /* a store never fails a call */ }
    // A clear that ran while the write was in flight: take the write back.
    if (this.#clearedSince(partition, startedAt)) await this.#remove(partition, url);
  }

  async #remove(partition: string, url: string): Promise<void> {
    try { await this.store!.remove(partition, url); } catch { /* ignored */ }
  }

  /**
   * Sends one request through the cache. `transmit` is everything beneath
   * (retry, auth refresh, caller headers, configure, transport); a retrying
   * transmit calls `hooks.rekey` with each later attempt after re-signing it,
   * so the attempt reads validators from, and its response is stored into, the
   * partition of the credential it was signed with; and every transmit calls
   * `hooks.prepared` with each attempt as it will be sent (after caller
   * headers and configure), so an attempt that configure sent as anything but
   * this GET, signed and validated this way (another URL, another method,
   * another Authorization, a validator of its own), carries none of the
   * store's validators and its response leaves the store alone. `abandon` is told about a
   * response the cache discards to resend (a 304 over a corrupt entry), so
   * request hooks can close that attempt. `authenticate` is given when the
   * caller deferred signing to this step (a cacheIdentity names the partition):
   * it runs only once the request is going to be sent, so a cache-only read
   * never touches the auth strategy.
   */
  async send(
    request: Request,
    options: RequestOptions | undefined,
    transmit: (request: Request, hooks?: AttemptHooks) => Promise<Response>,
    abandon?: (request: Request, response: Response) => void,
    authenticate?: (headers: Headers) => Promise<void>,
  ): Promise<Response> {
    const startedAt = this.#clears;
    const isGet = request.method.toUpperCase() === "GET";
    const policy = isGet ? policyOf(options) : "default";
    const sign = async () => { if (authenticate) await authenticate(request.headers); };

    // 1. No SDK store: the policy in HTTP's terms, before caller headers.
    if (!this.store) {
      const cacheControl = directive(policy);
      if (cacheControl) request.headers.set("Cache-Control", cacheControl);
      await sign();
      return transmit(request);
    }
    // 2. Not a GET.
    if (!isGet) {
      await sign();
      return transmit(request);
    }

    // Partition. No cacheIdentity and no Authorization: nothing to key on.
    // With a cacheIdentity this reads no header, so it needs no credential.
    let partition = await this.partitionFor(request.headers.get("Authorization"));
    const url = request.url;

    // 5 (first, since it never sends). cache-only answers from the store or
    // fails cache_miss, whatever the caller's headers, and never signs.
    if (policy === "cache-only") {
      // A configure may sign the call as someone else, and a cache-only read
      // runs none: only a named identity binds the partition without it.
      const unbound = options?.configure !== undefined && this.cacheIdentity === undefined;
      const stored = partition === undefined || unbound ? undefined : await this.#get(partition, url);
      if (stored && decodes(stored)) return answer(stored, toHeaders(stored.headers), url);
      if (stored) await this.#remove(partition!, url);
      throw new BasecampError("cache_miss", `Nothing stored for ${url}`, {
        hint: partition === undefined
          ? "No cacheIdentity and no Authorization header, so nothing is stored; name a cacheIdentity to use the store with this auth strategy."
          : unbound
            ? "A cache-only read runs no configure, so it cannot tell whose partition a configure would choose; name a cacheIdentity to read the store with configure set."
            : "A cache-only read sends no request; read with the default policy to fetch it.",
      });
    }

    await sign();
    if (authenticate) partition = await this.partitionFor(request.headers.get("Authorization"));

    // 3. The caller does its own conditional GET, or there is no partition:
    // the store neither reads nor writes.
    if (
      partition === undefined ||
      callerSetsHeader(options, "If-None-Match") ||
      callerSetsHeader(options, "If-Modified-Since")
    ) {
      return transmit(request);
    }
    // 4.
    let entry = await this.#get(partition, url);

    // 6. Validators.
    const validate = (target: Request) => {
      target.headers.delete("If-None-Match");
      target.headers.delete("If-Modified-Since");
      if (policy === "default" && entry) {
        if (entry.etag) target.headers.set("If-None-Match", entry.etag);
        if (entry.lastModified) target.headers.set("If-Modified-Since", entry.lastModified);
      }
    };
    validate(request);

    // A later attempt re-signed with another credential belongs to that
    // credential's partition (or to none). A named identity never re-keys.
    const rekey = this.cacheIdentity !== undefined ? undefined : async (attempt: Request) => {
      const next = await this.partitionFor(attempt.headers.get("Authorization"));
      if (next !== partition) {
        partition = next;
        entry = next === undefined ? undefined : await this.#get(next, url);
      }
      // Every attempt is rebuilt from attempt 1's headers, so its validators
      // are restated from the entry of its own partition each time.
      validate(attempt);
    };

    // 3 (per attempt). The plan was made for a GET of this URL, signed with
    // the SDK's credential and carrying the store's validators. configure may
    // send an attempt as something else: to another URL, with another method,
    // under another Authorization (one it swapped, added or removed), or with
    // a validator of its own. That attempt carries none of the store's
    // validators, and the response it gets is not this partition's answer for
    // this URL, so it is not stored, removes nothing and is not replayed.
    // Judged per attempt, since configure runs per attempt; the last
    // attempt's verdict governs.
    let diverted = false;
    const hooks: AttemptHooks = {
      ...(rekey ? { rekey } : {}),
      prepared: (attempt: Request, planned: Headers) => {
        diverted =
          attempt.url !== url ||
          attempt.method.toUpperCase() !== "GET" ||
          PLANNED_HEADERS.some((name) => attempt.headers.get(name) !== planned.get(name));
        // Only the store's validators: a header configure set itself is its own.
        if (diverted && entry && policy === "default") {
          if (entry.etag && attempt.headers.get("If-None-Match") === entry.etag) attempt.headers.delete("If-None-Match");
          if (entry.lastModified && attempt.headers.get("If-Modified-Since") === entry.lastModified) {
            attempt.headers.delete("If-Modified-Since");
          }
        }
      },
    };

    const recorder = options ? recorders.get(options) : undefined;
    if (recorder) recorder.requests++;
    // The SDK's request, before caller headers and configure edit it in place,
    // so a resend below starts from it and not from what configure made.
    const planned = new Headers(request.headers);
    // 7.
    let response = await transmit(request, hooks);
    if (partition === undefined || diverted) return response;

    // 8.
    if (response.status === 304 && entry) {
      if (decodes(entry)) {
        const headers = toHeaders(entry.headers);
        const fresh = storedHeaders(response.headers);
        for (const [name, values] of Object.entries(fresh)) headers.set(name, values[0]!);
        const updated: CachedResponse = {
          etag: response.headers.get("ETag") ?? entry.etag,
          lastModified: response.headers.get("Last-Modified") ?? entry.lastModified,
          body: entry.body,
          headers: storedHeaders(headers),
        };
        // A 304 that says no-store (or varies past the key) keeps nothing.
        if (storable(response.headers)) await this.#set(partition, url, updated, startedAt);
        else await this.#remove(partition, url);
        if (recorder) recorder.notModified++;
        response.body?.cancel().catch(() => {});
        return answer(entry, headers, url);
      }
      // A corrupt entry is a miss: drop it and resend unconditionally, once.
      await this.#remove(partition, url);
      entry = undefined;
      abandon?.(request, response);
      response.body?.cancel().catch(() => {});
      // Collected first: deleting while iterating Headers skips entries.
      const names: string[] = [];
      request.headers.forEach((_, name) => names.push(name));
      for (const name of names) request.headers.delete(name);
      planned.forEach((value, name) => request.headers.set(name, value));
      validate(request);
      // The resend starts over from `request`, signed with its own credential.
      if (rekey) {
        partition = await this.partitionFor(request.headers.get("Authorization"));
        entry = undefined;
      }
      if (recorder) recorder.requests++;
      response = await transmit(request, hooks);
      if (partition === undefined || diverted) return response;
    }

    const status = response.status;
    if (status >= 200 && status < 300) {
      const etag = response.headers.get("ETag") ?? undefined;
      const lastModified = response.headers.get("Last-Modified") ?? undefined;
      if ((etag || lastModified) && storable(response.headers)) {
        let body: Uint8Array | undefined;
        try {
          body = new Uint8Array(await response.clone().arrayBuffer());
        } catch {
          body = undefined; // an unreadable body is not stored; the caller still gets the response
        }
        if (body) {
          await this.#set(partition, url, {
            ...(etag ? { etag } : {}),
            ...(lastModified ? { lastModified } : {}),
            body,
            headers: storedHeaders(response.headers),
          }, startedAt);
        }
      } else {
        await this.#remove(partition, url); // its old validator is stale, or it may not be kept
      }
    } else if (status === 401 || status === 403 || status === 404 || status === 410) {
      await this.#remove(partition, url);
    }
    // 429, 5xx (and a thrown network error, above): the entry stays.
    return response;
  }

  /** SPEC §17 "Reactive Reads": cached (if stored) then fresh. */
  observe<T>(read: (options: RequestOptions) => Promise<T>, options?: RequestOptions): AsyncIterable<Observed<T>> {
    const hasStore = this.store !== undefined;
    return {
      [Symbol.asyncIterator](): AsyncIterator<Observed<T>> {
        const controller = new AbortController();
        const signal = options?.signal ? AbortSignal.any([options.signal, controller.signal]) : controller.signal;
        const withPolicy = (policy: CachePolicy): RequestOptions => ({
          ...options,
          values: { ...options?.values, [CACHE_POLICY]: policy },
          signal,
        });
        let phase: "cache" | "network" | "done" = hasStore ? "cache" : "network";
        const done = (): IteratorResult<Observed<T>> => ({ done: true, value: undefined });

        return {
          async next(): Promise<IteratorResult<Observed<T>>> {
            if (phase === "cache") {
              phase = "network";
              try {
                const value = await read(withPolicy("cache-only"));
                if ((phase as string) === "done") return done();
                return { done: false, value: { value, source: "cache", notModified: false } };
              } catch {
                // Nothing stored, or nothing usable: no cache emission.
                if ((phase as string) === "done") return done();
              }
            }
            if (phase === "network") {
              phase = "done";
              const networkOptions = withPolicy("default");
              const recorder: Recorder = { requests: 0, notModified: 0 };
              recorders.set(networkOptions, recorder);
              const value = await read(networkOptions);
              const notModified = recorder.requests > 0 && recorder.notModified === recorder.requests;
              return { done: false, value: { value, source: "network", notModified } };
            }
            return done();
          },
          async return(): Promise<IteratorResult<Observed<T>>> {
            phase = "done";
            controller.abort();
            return done();
          },
        };
      },
    };
  }
}
