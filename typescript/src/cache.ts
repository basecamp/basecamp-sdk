/**
 * Cache policy and reactive reads (SPEC §13 "Cache Policy and Reactive Reads").
 *
 * The policy is a per-call request option under the SDK's own key; it and
 * the page-walk key (`PAGE_WALK`) and the freshness mode (`FRESHNESS_MODE`) are the
 * only keys in `values` the SDK reads.
 * Without its ETag cache (`enableCache`) this client has no response store, so it acts on the policy in HTTP's terms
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

import { snapshotRequestOptions, withCachePolicyValue, withPageWalkValue, type RequestOptions } from "./request-options.js";
import type { Page } from "./pagination.js";
import { DEFAULT_MAX_PAGES } from "./pagination-utils.js";
import { WalkSession, firstPageWalkId, type PageWalkStaging } from "./page-walk.js";

/**
 * The request-options key the SDK reads for the cache policy (with
 * `PAGE_WALK`, one of the two keys in `values` it reads).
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
const revalidations = new WeakMap<AbortSignal, Tally>();

/**
 * What one pass (or, in `observePages`' cache pass, one page read) recorded:
 * how many GET answers, whether every one was a revalidation, and the walk
 * tag of the last (SPEC §13 "Page walks"), which counts only when it is the
 * read's one answer.
 */
interface Tally {
  settled: number;
  allNotModified: boolean;
  walkTag: string | undefined;
}

const newTally = (): Tally => ({ settled: 0, allNotModified: true, walkTag: undefined });

/**
 * Records that the SDK's store settled one GET of a read, and whether it
 * answered a 304; or that an app executor answered one, and whether it marked
 * the answer revalidated. `walkTag` is a cache-only answer's stored walk tag,
 * when it has one.
 */
export function noteRevalidation(options: RequestOptions | undefined, notModified: boolean, walkTag?: string): void {
  const tally = options?.signal ? revalidations.get(options.signal) : undefined;
  if (!tally) return;
  tally.settled++;
  tally.allNotModified &&= notModified;
  tally.walkTag = walkTag || undefined;
}

/** The walk tag a read recorded: none when it recorded no GET answer, or more than one. */
const tagOf = (tally: Tally): string | undefined => (tally.settled === 1 ? tally.walkTag : undefined);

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
            const tally = newTally();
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
 * cache-only policy, then, when it carries the tag of a walk's first page,
 * each next page that carries the same walk's next tag (SPEC "Page walks"),
 * stopping before the first that misses, fails or carries another tag. A
 * first page with no tag is emitted alone: nothing proves a second page came
 * from the same read. `complete` says whether the last kept page has no
 * `next`. The network pass is a fresh walk: each page's request carries its
 * `PAGE_WALK`, and a staging store (`staging`) begins it before page 1 and
 * finishes it, committed, before the emission, or abandoned on an error or a
 * `return()`. Its error ends the stream after any cache emission. Each pass
 * reads at most `maxPages` pages, so a stored or served cycle of links cannot
 * run forever. Leaving a `for await` early (or calling `return()`) aborts the
 * read in flight.
 */
export function observePages<T>(
  readPage: (continuation: string | undefined, options: RequestOptions) => Promise<Page<T>>,
  options: RequestOptions | undefined,
  hasCache: boolean,
  maxPages: number = DEFAULT_MAX_PAGES,
  staging?: PageWalkStaging,
): AsyncIterable<ObservedPages<T>> {
  // One frozen snapshot of the caller's options, taken now (SPEC §13), as
  // observe takes: both passes read it. Options it refuses fail the stream's
  // first step, before anything is read.
  let refused: unknown;
  try {
    options = snapshotRequestOptions(options);
  } catch (error) {
    refused = error;
  }
  return {
    [Symbol.asyncIterator](): AsyncIterator<ObservedPages<T>> {
      const controller = new AbortController();
      const signal = options?.signal ? AbortSignal.any([options.signal, controller.signal]) : controller.signal;
      // Each pass, and each page of the cache pass, gets a signal of its own,
      // so a tally counts its own requests alone. No pass carries a walk but
      // the network pass's own.
      const withPolicy = (policy: CachePolicy, passSignal: AbortSignal): RequestOptions =>
        withPageWalkValue(withCachePolicyValue(options ?? {}, CACHE_POLICY, policy, passSignal), undefined)!;
      let phase: "cache" | "network" | "done" = hasCache ? "cache" : "network";
      const done = (): IteratorResult<ObservedPages<T>> => ({ done: true, value: undefined });
      let returned = false;
      // The cache emission's page count, for the network emission's notModified.
      let cachedPages = 0;
      // The network pass's walk, while it is open.
      let walk: WalkSession | undefined;

      /** One cache-only page read, and the walk tag its one answer carried. */
      const readCached = async (continuation: string | undefined): Promise<{ page: Page<T>; tag: string | undefined }> => {
        const readSignal = AbortSignal.any([signal]);
        const tally = newTally();
        revalidations.set(readSignal, tally);
        const page = await readPage(continuation, withPolicy("cache-only", readSignal));
        return { page, tag: tagOf(tally) };
      };

      return {
        async next(): Promise<IteratorResult<ObservedPages<T>>> {
          if (refused !== undefined && phase !== "done") {
            phase = "done";
            throw refused;
          }
          if (phase === "cache") {
            phase = "network";
            const hits: Page<T>[] = [];
            try {
              const first = await readCached(undefined);
              hits.push(first.page);
              // Only pages of the walk that stored page 1, in order.
              const id = firstPageWalkId(first.tag);
              let continuation = first.page.next ?? undefined;
              while (id !== undefined && continuation && hits.length < maxPages && !returned) {
                let read: { page: Page<T>; tag: string | undefined };
                try {
                  read = await readCached(continuation);
                } catch (error) {
                  if (!returned && options?.signal?.aborted) throw error;
                  break; // a miss or an unusable entry: the walk's prefix stands
                }
                if (read.tag !== `${id}/${hits.length + 1}`) break;
                hits.push(read.page);
                continuation = read.page.next ?? undefined;
              }
            } catch (error) {
              // The caller cancelled: the stream ends with the cancellation,
              // and no network pass starts.
              if (!returned && options?.signal?.aborted) {
                phase = "done";
                throw error;
              }
              // A miss or an unusable first page: no cache emission.
            }
            if (returned) return done();
            if (hits.length > 0) {
              cachedPages = hits.length;
              const last = hits[hits.length - 1]!;
              return { done: false, value: { pages: hits, source: "cache", complete: last.next === null, notModified: false } };
            }
          }
          if (phase === "network") {
            phase = "done";
            // A walk only where something stores pages: a client with a store or an app executor.
            const session = hasCache ? new WalkSession(staging) : undefined;
            walk = session;
            const pages: Page<T>[] = [];
            const passSignal = AbortSignal.any([signal]);
            const tally = newTally();
            revalidations.set(passSignal, tally);
            const networkOnly = withPolicy("network-only", passSignal);
            let continuation: string | undefined;
            try {
              await session?.begun();
              if (returned) {
                await session?.finish(false);
                return done();
              }
              do {
                const pageOptions = session ? withPageWalkValue(networkOnly, session.page(pages.length + 1))! : networkOnly;
                const page = await readPage(continuation, pageOptions);
                // An answer that lands after return() is not emitted, and its walk is abandoned.
                if (returned) {
                  await session?.finish(false);
                  return done();
                }
                pages.push(page);
                continuation = page.next ?? undefined;
              } while (continuation && pages.length < maxPages);
            } catch (error) {
              await session?.finish(false);
              if (returned) return done();
              throw error;
            }
            // The walk ended (no next, or maxPages): what it stored is the
            // list now, before anyone sees the emission.
            await session?.finish(true);
            walk = undefined;
            if (returned) return done();
            const notModified = tally.settled > 0 && tally.allNotModified && cachedPages === pages.length;
            return { done: false, value: { pages, source: "network", complete: continuation === undefined, notModified } };
          }
          return done();
        },
        async return(): Promise<IteratorResult<ObservedPages<T>>> {
          returned = true;
          phase = "done";
          controller.abort();
          // A walk still open is abandoned now, whatever its read in flight does.
          await walk?.finish(false);
          return done();
        },
      };
    },
  };
}
