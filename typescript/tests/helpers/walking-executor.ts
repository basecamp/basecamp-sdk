/**
 * A small app executor with a store that keeps page-walk tags and, unless told
 * otherwise, stages walks (SPEC §13 "Page walks"), over an origin the test
 * supplies. Its knobs turn off tags or staging, or break one staging rule, so
 * tests can show what each kind of store gives and what the conformance suite
 * catches.
 */
import {
  CACHE_POLICY,
  CacheMissError,
  PAGE_WALK,
  markWalkTag,
  type ExecutorRequest,
  type PageWalk,
  type RequestExecutor,
} from "../../src/index.js";

export type Origin = (request: ExecutorRequest) => Response | Promise<Response>;

export interface WalkingStoreOptions {
  /** Keep and return walk tags (default true). */
  tags?: boolean;
  /** Implement PageWalkStaging (default true). */
  stages?: boolean;
  /** Broken: commit over whatever is stored, so the last walk to finish wins. */
  commitInFinishOrder?: boolean;
  /** Broken: a removal leaves held writes alone, so a commit brings the entry back. */
  commitResurrects?: boolean;
  /** Broken: a staged walk's writes are stored at once, seen before the commit. */
  writesThrough?: boolean;
  /** Broken: return this tag for every cache-only answer. */
  fixedTag?: string;
  /** Send the stored entry's ETag as If-None-Match, and answer a 304 with the stored 200. */
  validates?: boolean;
  /** Broken (with `validates`): a 304 under a walk keeps the entry's old tag. */
  retagKeepsOld?: boolean;
  /**
   * Broken (with `validates`): a 304 stores, or a held walk holds, the entry its
   * request validated even when a newer one was stored since the request went out.
   */
  late304Unconditional?: boolean;
  /**
   * Answer a GET under the default policy from a stored entry, as a store
   * answers a copy still fresh, keyed on the policy option alone and blind to
   * request headers: `"conforming"` sends one carrying `Fresh-After` to the
   * origin (SPEC §13 "Reads that carry `Fresh-After`"); `"ignoresFreshAfter"`
   * (broken) answers it from storage too.
   */
  answersFresh?: "conforming" | "ignoresFreshAfter";
  /**
   * Broken: step aside for a GET carrying `Fresh-After` (send no validator,
   * store nothing), as bc3-ios's allowlisting store did.
   */
  skipsFreshAfter?: boolean;
  /**
   * Broken: store a response's headers whole, `Freshness` and `Fresh-After`
   * among them, and answer a 304 with the stored ones.
   */
  keepsFreshnessClaims?: boolean;
  /**
   * Broken: strip `Freshness` and `Fresh-After` from the 2xx it returns, not
   * only from what it stores.
   */
  stripsClaimsFromAnswer?: boolean;
}

interface Entry {
  status: number;
  headers: [string, string][];
  body: string;
  tag?: string;
  stamp?: number;
}

const REMOVING = new Set([401, 403, 404, 410]);

const etagOf = (entry: Entry) => entry.headers.find(([name]) => name.toLowerCase() === "etag")?.[1];

/** The response headers that describe one exchange, never stored (SPEC §13 "Reads that carry `Fresh-After`"). */
const CLAIMS = new Set(["freshness", "fresh-after"]);

export function walkingStore(origin: Origin, options: WalkingStoreOptions = {}) {
  const { tags = true, stages = true } = options;
  const store = new Map<string, Entry>();
  const held = new Map<string, { stamp: number; writes: Map<string, Entry> }>();
  const closed = new Set<string>();
  const calls: string[] = [];
  /** How many 304s the origin answered. */
  const revalidated = { count: 0 };
  let stamps = 0;

  const execute = async (r: ExecutorRequest): Promise<Response> => {
    const policy = r.requestOptions.values?.[CACHE_POLICY];
    const walk = r.requestOptions.values?.[PAGE_WALK] as PageWalk | undefined;
    if (r.method === "GET" && policy === "cache-only") {
      const hit = store.get(r.url);
      if (!hit) throw new CacheMissError();
      const response = new Response(hit.body, { status: hit.status, headers: hit.headers });
      return tags ? markWalkTag(response, options.fixedTag ?? hit.tag) : response;
    }
    const carriesToken = r.headers.has("Fresh-After");
    if (r.method === "GET" && carriesToken && options.skipsFreshAfter) return origin(r);
    if (r.method === "GET" && options.answersFresh && (policy === undefined || policy === "default")
      && (options.answersFresh === "ignoresFreshAfter" || !carriesToken)) {
      const hit = store.get(r.url);
      if (hit) return new Response(hit.body, { status: hit.status, headers: hit.headers });
    }
    const prior = r.method === "GET" && options.validates ? store.get(r.url) : undefined;
    const etag = prior ? etagOf(prior) : undefined;
    if (etag) r.headers.set("If-None-Match", etag);
    const response = await origin(r);
    if (r.method !== "GET") return response;
    if (response.status === 304 && prior) {
      revalidated.count++;
      // A bare 304 refreshes the entry it validated, and only while that entry
      // is still the one stored (SPEC §17 step 2): under a walk, retagged with it.
      const live = store.get(r.url);
      const current = options.late304Unconditional || (live !== undefined && etagOf(live) === etag);
      const tag = tags && walk && !options.retagKeepsOld ? walk.tag : prior.tag;
      const refreshed: Entry = { ...prior, ...(tag ? { tag } : {}) };
      const holding = walk && stages ? held.get(walk.id) : undefined;
      // Otherwise it answers from the entry it validated, and stores or holds nothing.
      if (current && holding) holding.writes.set(r.url, { ...refreshed, stamp: holding.stamp });
      else if (current && !(walk && closed.has(walk.id))) store.set(r.url, refreshed);
      // The stored headers, with the 304's own claims where it carries any.
      const headers = new Headers(prior.headers);
      if (!options.keepsFreshnessClaims) {
        for (const name of CLAIMS) {
          const own = response.headers.get(name);
          if (own === null) headers.delete(name);
          else headers.set(name, own);
        }
      }
      return new Response(prior.body, { status: prior.status, headers });
    }
    if (REMOVING.has(response.status)) {
      store.delete(r.url);
      if (!options.commitResurrects) for (const holding of held.values()) holding.writes.delete(r.url);
      return response;
    }
    if (!response.ok) return response;
    const entry: Entry = {
      status: response.status,
      headers: [...response.headers].filter(([name]) => options.keepsFreshnessClaims || !CLAIMS.has(name.toLowerCase())),
      body: await response.clone().text(),
      ...(tags && walk ? { tag: walk.tag } : {}),
    };
    const holding = walk && stages ? held.get(walk.id) : undefined;
    if (holding) {
      holding.writes.set(r.url, { ...entry, stamp: holding.stamp });
      if (options.writesThrough) store.set(r.url, { ...entry, stamp: holding.stamp });
    } else if (!(walk && closed.has(walk.id))) {
      store.set(r.url, entry);
    }
    if (options.stripsClaimsFromAnswer) return new Response(entry.body, { status: entry.status, headers: entry.headers });
    return response;
  };

  const staging = {
    beginWalk(id: string) {
      calls.push(`begin ${id}`);
      held.set(id, { stamp: ++stamps, writes: new Map() });
    },
    finishWalk(id: string, commit: boolean) {
      calls.push(`finish ${id} ${commit}`);
      const holding = held.get(id);
      held.delete(id);
      closed.add(id);
      if (!holding || !commit) return;
      for (const [url, entry] of holding.writes) {
        const live = store.get(url);
        if (!options.commitInFinishOrder && live?.stamp !== undefined && live.stamp > holding.stamp) continue;
        store.set(url, entry);
      }
    },
  };

  const executor: RequestExecutor = stages ? Object.assign(execute, staging) : execute;
  return { executor, store, calls, revalidated };
}
