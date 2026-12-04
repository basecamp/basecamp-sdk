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
 */

import { snapshotRequestOptions, withCachePolicyValue, type RequestOptions } from "./request-options.js";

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
   * was answered 304 and served from the SDK's ETag store (`enableCache`), so
   * `value` equals what is stored. Always false without that store, and on a
   * client built with an app executor, whose cache is its own.
   */
  notModified: boolean;
}

/**
 * Per pass of `observe`: how many GETs the SDK's store settled, and whether
 * every one was a 304 it answered. Keyed on the pass's own AbortSignal, which
 * every copy of the options a read makes (composites spread them) carries
 * unchanged, so nothing is added to the options a caller or executor sees.
 */
const revalidations = new WeakMap<AbortSignal, { settled: number; allNotModified: boolean }>();

/** Records that the SDK's store settled one GET of a read, and whether it answered a 304. */
export function noteRevalidation(options: RequestOptions | undefined, notModified: boolean): void {
  const tally = options?.signal ? revalidations.get(options.signal) : undefined;
  if (!tally) return;
  tally.settled++;
  tally.allNotModified &&= notModified;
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
