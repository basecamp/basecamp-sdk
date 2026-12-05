/**
 * Cache policy and reactive reads (SPEC §13 "Cache Policy and Reactive Reads").
 *
 * The policy is a per-call request option under the SDK's own key, the only
 * key in `values` the SDK reads. Without its ETag cache (`enableCache`) this
 * client has no response store, so it acts on the policy in HTTP's terms
 * only: on a GET whose policy is
 * cache-only or network-only it sets `Cache-Control: only-if-cached` or
 * `no-cache` before the caller's headers (so a caller `Cache-Control`
 * replaces it), and the key still reaches the transport or executor with the
 * rest of the options. With the ETag cache on, a cache-only GET is answered
 * from the store, or is `cache_miss`, with no send, and a network emission's
 * `notModified` reports whether the store answered every request with a 304.
 * Under an app executor the executor says so instead, with `markNotModified`
 * (SPEC §13 "Revalidated responses").
 */

import { snapshotRequestOptions, withCachePolicyValue, type RequestOptions } from "./request-options.js";
import type { Page } from "./pagination.js";
import { DEFAULT_MAX_PAGES } from "./pagination-utils.js";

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
 * `only-if-cached`, `"network-only"` is `no-cache` (go to the origin; validators
 * are allowed and a 304 confirms what is stored; store the answer). Anything
 * else under the key is treated as `"default"`. The policy applies to GETs
 * only: on any other method no directive is sent, and an executor receives
 * the policy as `"default"`.
 */
export type CachePolicy = "default" | "cache-only" | "network-only";

/** One emission of `client.observe`. */
export interface Observed<T> {
  value: T;
  source: "cache" | "network";
  /**
   * Network emissions only: every request of the read (each page of a walk)
   * was answered 304 and served from the SDK's ETag store (`enableCache`),
   * or, on a client built with an app executor, came back 2xx marked with
   * `markNotModified`, so `value` equals what is stored. False for a read
   * that sent nothing, and always false with neither a store nor an executor.
   */
  notModified: boolean;
}

/**
 * Per network pass of `observe` and `observePages`: how many GETs the SDK's
 * store settled (or an app executor answered), and whether every one was a
 * 304 the store answered (or a response the executor marked revalidated).
 * Keyed on the pass's own AbortSignal, which
 * every copy of the options a read makes (composites spread them) carries
 * unchanged, so nothing is added to the options a caller or executor sees.
 */
const revalidations = new WeakMap<AbortSignal, { settled: number; allNotModified: boolean }>();

/**
 * Records that the SDK's store settled one GET of a read, and whether it
 * answered a 304; or that an app executor answered one, and whether it marked
 * the answer revalidated.
 */
export function noteRevalidation(options: RequestOptions | undefined, notModified: boolean): void {
  const tally = options?.signal ? revalidations.get(options.signal) : undefined;
  if (!tally) return;
  tally.settled++;
  tally.allNotModified &&= notModified;
}

/**
 * The signal an app executor's `execute` is handed during a network pass: one
 * that aborts with the pass's own, but keys no tally. An executor that hands
 * it, or the options carrying it, to another SDK client would otherwise have
 * that client's GETs counted toward this pass; what the pass counts is the
 * response the executor returns. Outside a pass, the signal itself.
 */
export function untalliedSignal(signal: AbortSignal | undefined): AbortSignal | undefined {
  return signal && revalidations.has(signal) ? AbortSignal.any([signal]) : signal;
}

/** The policy a call's options carry; anything unrecognised is the default. */
export function policyOf(options: RequestOptions | undefined): CachePolicy {
  const value = options?.values?.[CACHE_POLICY];
  return value === "cache-only" || value === "network-only" ? value : "default";
}

/** The RFC 9111 request directive a policy stands for, if any. */
export function directive(policy: CachePolicy): string | undefined {
  return policy === "cache-only" ? "only-if-cached" : policy === "network-only" ? "no-cache" : undefined;
}

/**
 * Sets the policy's `Cache-Control` on a GET ("No SDK store"). Called before
 * the caller's headers are applied, so a caller `Cache-Control` wins.
 */
export function applyCachePolicyHeader(request: Request, options: RequestOptions | undefined): void {
  if (request.method.toUpperCase() !== "GET") return;
  const value = directive(policyOf(options));
  if (value) request.headers.set("Cache-Control", value);
}

/**
 * Cached-then-fresh over any read that passes the options it is handed to
 * every call it makes (SPEC "Reactive reads").
 *
 * The cache pass runs only when `hasCache` (a client built with an app
 * executor, whose cache is the executor's to say, or with the SDK's ETag
 * cache on): one read with the
 * cache-only policy, which emits on success and emits nothing on any error
 * (`cache_miss` included). The network pass always runs, with the network-only
 * policy; its error ends the stream after any cache emission. Leaving a
 * `for await` early (or calling `return()`) aborts the request in flight.
 */
export function observe<T>(
  read: (options: RequestOptions) => Promise<T>,
  options: RequestOptions | undefined,
  hasCache: boolean,
): AsyncIterable<Observed<T>> {
  // One frozen snapshot of the caller's options, taken now (SPEC §13): both
  // passes read it, never the caller's object. Options it refuses fail the
  // stream's first step, before anything is read.
  let refused: unknown;
  try {
    options = snapshotRequestOptions(options);
  } catch (error) {
    refused = error;
  }
  return {
    [Symbol.asyncIterator](): AsyncIterator<Observed<T>> {
      const controller = new AbortController();
      const signal = options?.signal ? AbortSignal.any([options.signal, controller.signal]) : controller.signal;
      // Each pass gets a signal of its own, so the store's revalidation
      // tally is per pass.
      const withPolicy = (policy: CachePolicy, passSignal: AbortSignal = signal): RequestOptions =>
        withCachePolicyValue(options ?? {}, CACHE_POLICY, policy, passSignal);
      let phase: "cache" | "network" | "done" = hasCache ? "cache" : "network";
      const done = (): IteratorResult<Observed<T>> => ({ done: true, value: undefined });
      let returned = false;

      return {
        async next(): Promise<IteratorResult<Observed<T>>> {
          if (refused !== undefined && phase !== "done") {
            phase = "done";
            throw refused;
          }
          if (phase === "cache") {
            phase = "network";
            try {
              const value = await read(withPolicy("cache-only"));
              if (returned) return done();
              return { done: false, value: { value, source: "cache", notModified: false } };
            } catch (error) {
              if (returned) return done();
              // The caller cancelled: the stream ends with the cancellation,
              // and no network pass starts.
              if (options?.signal?.aborted) {
                phase = "done";
                throw error;
              }
              // Nothing stored, or nothing usable: no cache emission.
            }
          }
          if (phase === "network") {
            phase = "done";
            const passSignal = AbortSignal.any([signal]);
            const tally = { settled: 0, allNotModified: true };
            revalidations.set(passSignal, tally);
            const value = await read(withPolicy("network-only", passSignal));
            // An answer that lands after return() is not emitted.
            if (returned) return done();
            const notModified = tally.settled > 0 && tally.allNotModified;
            return { done: false, value: { value, source: "network", notModified } };
          }
          return done();
        },
        async return(): Promise<IteratorResult<Observed<T>>> {
          returned = true;
          phase = "done";
          controller.abort();
          return done();
        },
      };
    },
  };
}


/** One emission of `client.observePages`. */
export interface ObservedPages<T> {
  /** The pages read, in order from the first. */
  pages: readonly Page<T>[];
  source: "cache" | "network";
  /**
   * Whether `pages` is the whole list: its last page has no `next`. Always
   * true on a network emission, unless the walk stopped at the client's page
   * cap with a next page still linked.
   */
  complete: boolean;
  /**
   * Network emissions only, by {@link Observed.notModified}'s rule: every
   * page's request was a revalidation, so `pages` equal what is stored.
   * Always false on a cache emission.
   */
  notModified: boolean;
}

/**
 * Cached-then-fresh over a whole paginated list, a page at a time (SPEC
 * "Reactive reads", observePages): `readPage` is a page sibling closure,
 * `(continuation, options) => client.projects.listPage({ continuation }, options)`.
 *
 * The cache pass runs only when `hasCache`: the first page with the
 * cache-only policy, then each next page from its continuation, stopping at the
 * first error (`cache_miss` included). If any page hit, it emits those pages
 * with `source: "cache"` and `complete` saying whether the last hit had no
 * `next`; so a miss on page 2 keeps page 1. The network pass walks from the
 * first page with the network-only policy and emits every page; its error ends
 * the stream after any cache emission. Each pass reads at most `maxPages`
 * pages, so a stored or served cycle of links cannot run forever. Leaving a
 * `for await` early (or calling `return()`) aborts the read in flight.
 */
export function observePages<T>(
  readPage: (continuation: string | undefined, options: RequestOptions) => Promise<Page<T>>,
  options: RequestOptions | undefined,
  hasCache: boolean,
  maxPages: number = DEFAULT_MAX_PAGES,
): AsyncIterable<ObservedPages<T>> {
  return {
    [Symbol.asyncIterator](): AsyncIterator<ObservedPages<T>> {
      const controller = new AbortController();
      const signal = options?.signal ? AbortSignal.any([options.signal, controller.signal]) : controller.signal;
      // The network pass gets a signal of its own, so the revalidation tally
      // counts its requests alone.
      const withPolicy = (policy: CachePolicy, passSignal: AbortSignal = signal): RequestOptions => ({
        ...options,
        values: { ...options?.values, [CACHE_POLICY]: policy },
        signal: passSignal,
      });
      let phase: "cache" | "network" | "done" = hasCache ? "cache" : "network";
      const done = (): IteratorResult<ObservedPages<T>> => ({ done: true, value: undefined });
      let returned = false;

      return {
        async next(): Promise<IteratorResult<ObservedPages<T>>> {
          if (phase === "cache") {
            phase = "network";
            const hits: Page<T>[] = [];
            const cacheOnly = withPolicy("cache-only");
            try {
              let continuation: string | undefined;
              do {
                const page = await readPage(continuation, cacheOnly);
                hits.push(page);
                continuation = page.next ?? undefined;
              } while (continuation && hits.length < maxPages && !returned);
            } catch (error) {
              // The caller cancelled: the stream ends with the cancellation,
              // and no network pass starts.
              if (!returned && options?.signal?.aborted) {
                phase = "done";
                throw error;
              }
              // A miss or an unusable entry: the cached prefix stands.
            }
            if (returned) return done();
            if (hits.length > 0) {
              const last = hits[hits.length - 1]!;
              return { done: false, value: { pages: hits, source: "cache", complete: last.next === null, notModified: false } };
            }
          }
          if (phase === "network") {
            phase = "done";
            const pages: Page<T>[] = [];
            const passSignal = AbortSignal.any([signal]);
            const tally = { settled: 0, allNotModified: true };
            revalidations.set(passSignal, tally);
            const networkOnly = withPolicy("network-only", passSignal);
            let continuation: string | undefined;
            do {
              const page = await readPage(continuation, networkOnly);
              if (returned) return done();
              pages.push(page);
              continuation = page.next ?? undefined;
            } while (continuation && pages.length < maxPages);
            const notModified = tally.settled > 0 && tally.allNotModified;
            return { done: false, value: { pages, source: "network", complete: continuation === undefined, notModified } };
          }
          return done();
        },
        async return(): Promise<IteratorResult<ObservedPages<T>>> {
          returned = true;
          phase = "done";
          controller.abort();
          return done();
        },
      };
    },
  };
}
