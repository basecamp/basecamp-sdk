/**
 * SPEC §17 "Response Cache and Reactive Reads": the store, the cache policy,
 * conditional revalidation and observe, driven through a scripted transport so
 * every request the SDK sends (and every one it does not) is observed directly.
 */
import { describe, it, expect } from "vitest";
import {
  createBasecampClient,
  requestOptionsFor,
  BasecampError,
  CACHE_POLICY,
  InMemoryCache,
  type BasecampClientOptions,
  type BasecampHooks,
  type CachedResponse,
  type Observed,
  type RequestOptions,
  type ResponseCache,
} from "../src/index.js";

const BASE = "https://3.basecampapi.com/999";

interface Seen {
  request: Request;
  options: RequestOptions | undefined;
  headers: Record<string, string>;
}

const project = (id: number, name = `Project ${id}`) => ({
  id,
  status: "active",
  created_at: "2025-01-01T00:00:00Z",
  updated_at: "2025-01-01T00:00:00Z",
  name,
  url: `${BASE}/projects/${id}.json`,
  app_url: `https://3.basecamp.com/999/projects/${id}`,
});

function json(body: unknown, headers: Record<string, string> = {}, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...headers },
  });
}

const notModified = (headers: Record<string, string> = {}) => new Response(null, { status: 304, headers });

function scripted(responses: Array<Response | (() => Response)>) {
  const seen: Seen[] = [];
  let i = 0;
  const fetch = async (request: Request): Promise<Response> => {
    const headers: Record<string, string> = {};
    request.headers.forEach((v, k) => { headers[k] = v; });
    seen.push({ request, options: requestOptionsFor(request), headers });
    const next = responses[i++];
    if (!next) throw new Error(`unscripted request ${i}: ${request.method} ${request.url}`);
    const response = typeof next === "function" ? next() : next;
    Object.defineProperty(response, "url", { value: request.url });
    return response;
  };
  return { seen, fetch };
}

function client(fetch: (r: Request) => Promise<Response>, extra: Partial<BasecampClientOptions> = {}) {
  return createBasecampClient({
    accountId: "999", accessToken: "tok", baseUrl: BASE, fetch, enableRetry: false, enableCache: true, ...extra,
  });
}

async function collect<T>(iterable: AsyncIterable<Observed<T>>): Promise<{ emissions: Observed<T>[]; error?: unknown }> {
  const emissions: Observed<T>[] = [];
  try {
    for await (const e of iterable) emissions.push(e);
  } catch (error) {
    return { emissions, error };
  }
  return { emissions };
}

const cacheOnly: RequestOptions = { values: { [CACHE_POLICY]: "cache-only" } };
const networkOnly: RequestOptions = { values: { [CACHE_POLICY]: "network-only" } };

describe("response cache (SPEC §17)", () => {
  describe("observe", () => {
    it("emits cache then network when an entry exists, one network emission when not", async () => {
      const t = scripted([
        json(project(1, "first"), { ETag: '"v1"' }),
        json(project(1, "second"), { ETag: '"v2"' }),
      ]);
      const c = client(t.fetch);

      const first = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(first.error).toBeUndefined();
      expect(first.emissions.map((e) => [e.source, e.value.name, e.notModified])).toEqual([
        ["network", "first", false],
      ]);

      const second = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(second.emissions.map((e) => [e.source, e.value.name, e.notModified])).toEqual([
        ["cache", "first", false],
        ["network", "second", false],
      ]);
      // The cache pass sent nothing: two observes, two requests.
      expect(t.seen).toHaveLength(2);
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"v1"');
    });

    it("reports notModified when every request of the network pass was a 304 from the store", async () => {
      const t = scripted([json(project(1), { ETag: '"v1"' }), notModified({ ETag: '"v1"' })]);
      const c = client(t.fetch);
      await c.projects.get(1);

      const { emissions } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions.map((e) => [e.source, e.notModified])).toEqual([["cache", false], ["network", true]]);
      expect(emissions[1]!.value).toEqual(emissions[0]!.value);
    });

    it("emits only the network value when the client has no store", async () => {
      const t = scripted([json(project(1), { ETag: '"v1"' }), json(project(1), { ETag: '"v1"' })]);
      const c = client(t.fetch, { enableCache: false });
      await c.projects.get(1);
      const { emissions } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions.map((e) => e.source)).toEqual(["network"]);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
    });

    it("passes the caller's options through with the policy replaced", async () => {
      const t = scripted([json(project(1), { ETag: '"v1"' }), notModified()]);
      const c = client(t.fetch);
      await c.projects.get(1);
      const mine = Symbol("mine");
      const seenPolicies: unknown[] = [];
      await collect(c.observe((o) => {
        seenPolicies.push(o.values?.[CACHE_POLICY]);
        expect(o.values?.[mine]).toBe("kept");
        expect(o.headers).toEqual({ "X-Tag": "t" });
        return c.projects.get(1, o);
      }, { values: { [mine]: "kept", [CACHE_POLICY]: "network-only" }, headers: { "X-Tag": "t" } }));
      expect(seenPolicies).toEqual(["cache-only", "default"]);
      expect(t.seen[1]!.headers["x-tag"]).toBe("t");
      // default, not the caller's network-only: validators went out.
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"v1"');
    });

    it("breaking out of the loop cancels the request in flight", async () => {
      let aborted = false;
      const c = client(async (request) => {
        if (request.headers.get("If-None-Match")) {
          return await new Promise<Response>((_, reject) => {
            request.signal.addEventListener("abort", () => { aborted = true; reject(request.signal.reason); });
          });
        }
        const r = json(project(1), { ETag: '"v1"' });
        Object.defineProperty(r, "url", { value: request.url });
        return r;
      });
      await c.projects.get(1);
      const iterator = c.observe((o) => c.projects.get(1, o))[Symbol.asyncIterator]();
      const cached = await iterator.next();
      expect(cached.value?.source).toBe("cache");
      const pending = iterator.next();
      await new Promise((r) => setTimeout(r, 0));
      await iterator.return!();
      await expect(pending).rejects.toBeDefined();
      expect(aborted).toBe(true);
    });

    const hangingRevalidation = (onAbort: () => void) => async (request: Request) => {
      if (request.headers.get("If-None-Match")) {
        return await new Promise<Response>((_, reject) => {
          request.signal.addEventListener("abort", () => { onAbort(); reject(request.signal.reason); });
        });
      }
      const r = json(project(1), { ETag: '"v1"' });
      Object.defineProperty(r, "url", { value: request.url });
      return r;
    };

    it("a for-await loop that exits early sends nothing further", async () => {
      let aborted = false;
      const c = client(hangingRevalidation(() => { aborted = true; }));
      await c.projects.get(1);
      const sources: string[] = [];
      const loop = (async () => {
        for await (const e of c.observe((o) => c.projects.get(1, o))) {
          sources.push(e.source);
          break;
        }
      })();
      await loop;
      expect(sources).toEqual(["cache"]);
      // break ran return() before the network pass began, so nothing was sent to hang.
      expect(aborted).toBe(false);
    });

    it("an AbortSignal in the request options cancels the request in flight", async () => {
      let aborted = false;
      const c = client(hangingRevalidation(() => { aborted = true; }));
      await c.projects.get(1);
      const controller = new AbortController();
      const result = collect(c.observe((o) => c.projects.get(1, o), { signal: controller.signal }));
      await new Promise((r) => setTimeout(r, 10));
      controller.abort();
      const { emissions, error } = await result;
      expect(emissions.map((e) => e.source)).toEqual(["cache"]);
      expect(error).toBeDefined();
      expect(aborted).toBe(true);
    });
  });

  describe("304 reuse", () => {
    it("sends If-None-Match, answers the 304 from the store, and reports fromCache", async () => {
      const ends: Array<{ statusCode: number; fromCache: boolean }> = [];
      const hooks: BasecampHooks = { onRequestEnd: (_i, r) => { ends.push({ statusCode: r.statusCode, fromCache: r.fromCache }); } };
      const t = scripted([json(project(1, "stored"), { ETag: '"v1"' }), notModified()]);
      const c = client(t.fetch, { hooks });

      await c.projects.get(1);
      const again = await c.projects.get(1);

      expect(t.seen[0]!.headers["if-none-match"]).toBeUndefined();
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"v1"');
      expect(again.name).toBe("stored");
      expect(ends).toEqual([
        { statusCode: 200, fromCache: false },
        { statusCode: 200, fromCache: true },
      ]);
    });

    it("sends If-Modified-Since for a Last-Modified validator", async () => {
      const lm = "Wed, 01 Jan 2025 00:00:00 GMT";
      const t = scripted([json(project(1), { "Last-Modified": lm }), notModified()]);
      const c = client(t.fetch);
      await c.projects.get(1);
      const again = await c.projects.get(1);
      expect(t.seen[1]!.headers["if-modified-since"]).toBe(lm);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(again.id).toBe(1);
    });

    it("a two-page walk whose pages both 304 still returns both pages, with Link and X-Total-Count restored", async () => {
      const t = scripted([
        json([project(1)], { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"`, "X-Total-Count": "2" }),
        json([project(2)], { ETag: '"p2"', "X-Total-Count": "2" }),
        notModified(),
        notModified(),
      ]);
      const c = client(t.fetch);

      const first = await c.projects.list();
      const second = await c.projects.list();

      expect(first.map((p) => p.id)).toEqual([1, 2]);
      expect(second.map((p) => p.id)).toEqual([1, 2]);
      expect(second.meta.totalCount).toBe(2);
      expect(t.seen).toHaveLength(4);
      expect(t.seen[2]!.headers["if-none-match"]).toBe('"p1"');
      expect(t.seen[3]!.request.url).toBe(`${BASE}/projects.json?page=2`);
      expect(t.seen[3]!.headers["if-none-match"]).toBe('"p2"');
    });

    it("a fully revalidated walk observes as notModified", async () => {
      const t = scripted([
        json([project(1)], { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"` }),
        json([project(2)], { ETag: '"p2"' }),
        notModified(),
        notModified(),
      ]);
      const c = client(t.fetch);
      await c.projects.list();
      const { emissions } = await collect(c.observe((o) => c.projects.list(undefined, o)));
      expect(emissions.map((e) => [e.source, e.value.map((p) => p.id), e.notModified])).toEqual([
        ["cache", [1, 2], false],
        ["network", [1, 2], true],
      ]);
      expect(t.seen).toHaveLength(4);
    });

    it("a walk whose second page changed is not notModified", async () => {
      const t = scripted([
        json([project(1)], { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"` }),
        json([project(2)], { ETag: '"p2"' }),
        notModified(),
        json([project(3)], { ETag: '"p2b"' }),
      ]);
      const c = client(t.fetch);
      await c.projects.list();
      const { emissions } = await collect(c.observe((o) => c.projects.list(undefined, o)));
      expect(emissions.map((e) => [e.source, e.value.map((p) => p.id), e.notModified])).toEqual([
        ["cache", [1, 2], false],
        ["network", [1, 3], false],
      ]);
    });

    it("a 304's own validators and stored headers replace the entry's", async () => {
      const t = scripted([
        json([project(1)], { ETag: '"v1"', "X-Total-Count": "1" }),
        notModified({ ETag: '"v2"', "X-Total-Count": "5" }),
        notModified(),
      ]);
      const c = client(t.fetch);
      await c.projects.list();
      const second = await c.projects.list();
      expect(second.meta.totalCount).toBe(5);
      const third = await c.projects.list();
      expect(t.seen[2]!.headers["if-none-match"]).toBe('"v2"');
      expect(third.meta.totalCount).toBe(5);
    });

    it("a caller If-None-Match makes the cache step aside: no read, no write", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1), { ETag: '"theirs"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1, { headers: { "If-None-Match": '"mine"' } });
      expect(store.size).toBe(0);
    });

    it("cache-only ignores a caller If-None-Match: a stored entry answers, nothing is sent", async () => {
      const t = scripted([json(project(1, "stored"), { ETag: '"v1"' })]);
      const c = client(t.fetch);
      await c.projects.get(1);
      const options: RequestOptions = { ...cacheOnly, headers: { "If-None-Match": '"mine"' } };
      expect((await c.projects.get(1, options)).name).toBe("stored");
      expect(t.seen).toHaveLength(1);
    });

    it("cache-only with a caller If-None-Match and nothing stored fails cache_miss, sending nothing", async () => {
      const t = scripted([]);
      const c = client(t.fetch);
      const options: RequestOptions = { ...cacheOnly, headers: { "If-None-Match": '"mine"' } };
      await expect(c.projects.get(1, options)).rejects.toMatchObject({ code: "cache_miss" });
      expect(t.seen).toHaveLength(0);
    });

    it("a caller If-Modified-Since makes the cache step aside too: no validators from the store, no write", async () => {
      const store = new InMemoryCache();
      const t = scripted([
        json(project(1, "stored"), { "Last-Modified": "Mon, 01 Jan 2024 00:00:00 GMT" }),
        json(project(1, "theirs"), { "Last-Modified": "Tue, 02 Jan 2024 00:00:00 GMT", ETag: '"theirs"' }),
      ]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      const before = store.get(await partitionOf(store, `${BASE}/projects/1`), `${BASE}/projects/1`);
      await c.projects.get(1, { headers: { "If-Modified-Since": "Sun, 31 Dec 2023 00:00:00 GMT" } });
      expect(t.seen[1]!.headers["if-modified-since"]).toBe("Sun, 31 Dec 2023 00:00:00 GMT");
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(store.get(await partitionOf(store, `${BASE}/projects/1`), `${BASE}/projects/1`)).toEqual(before);
    });

    it("cache-only ignores a caller If-Modified-Since: a stored entry answers, nothing is sent", async () => {
      const t = scripted([json(project(1, "stored"), { ETag: '"v1"' })]);
      const c = client(t.fetch);
      await c.projects.get(1);
      const options: RequestOptions = { ...cacheOnly, headers: { "If-Modified-Since": "Sun, 31 Dec 2023 00:00:00 GMT" } };
      expect((await c.projects.get(1, options)).name).toBe("stored");
      expect(t.seen).toHaveLength(1);
    });
  });

  describe("offline reads (a cacheIdentity names the partition)", () => {
    function offlineClient(fetch: (r: Request) => Promise<Response>, store: ResponseCache) {
      const state = { offline: false, calls: 0 };
      const c = createBasecampClient({
        accountId: "999", baseUrl: BASE, fetch, enableRetry: false, cache: store, cacheIdentity: "user-1",
        auth: {
          authenticate: async (headers: Headers) => {
            state.calls++;
            if (state.offline) throw new Error("token refresh needs the network");
            headers.set("Authorization", "Bearer tok");
          },
        },
      });
      return { c, state };
    }

    it("a cache-only read serves the entry without running the auth strategy", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "stored"), { ETag: '"v1"' })]);
      const { c, state } = offlineClient(t.fetch, store);
      await c.projects.get(1);
      expect(t.seen[0]!.headers["authorization"]).toBe("Bearer tok");
      state.offline = true;
      state.calls = 0;
      expect((await c.projects.get(1, cacheOnly)).name).toBe("stored");
      expect(state.calls).toBe(0);
      expect(t.seen).toHaveLength(1);
    });

    it("a cache-only walk serves every page without running the auth strategy", async () => {
      const store = new InMemoryCache();
      const t = scripted([
        json([project(1)], { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"`, "X-Total-Count": "2" }),
        json([project(2)], { ETag: '"p2"', "X-Total-Count": "2" }),
      ]);
      const { c, state } = offlineClient(t.fetch, store);
      await c.projects.list();
      expect(t.seen[1]!.headers["authorization"]).toBe("Bearer tok");
      state.offline = true;
      state.calls = 0;
      const pages = await c.projects.list(undefined, cacheOnly);
      expect(pages.map((p) => p.id)).toEqual([1, 2]);
      expect(state.calls).toBe(0);
      expect(t.seen).toHaveLength(2);
    });

    it("observe still emits the stored value when signing fails offline", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "stored"), { ETag: '"v1"' })]);
      const { c, state } = offlineClient(t.fetch, store);
      await c.projects.get(1);
      state.offline = true;
      const { emissions, error } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions.map((e) => [e.source, e.value.name])).toEqual([["cache", "stored"]]);
      expect((error as Error).message).toBe("token refresh needs the network");
      expect(t.seen).toHaveLength(1);
    });
  });

  describe("retries re-key", () => {
    it("an attempt re-signed with a rotated token reads from and stores into that token's partition", async () => {
      const store = new InMemoryCache();
      const tokens = ["token-a", "token-a", "token-b"];
      let n = 0;
      const t = scripted([
        json(project(1, "a"), { ETag: '"a"' }),
        json({}, { "Retry-After": "0" }, 503),
        json(project(1, "b"), { ETag: '"b"' }),
      ]);
      const c = createBasecampClient({
        accountId: "999", baseUrl: BASE, fetch: t.fetch, enableRetry: true, cache: store,
        accessToken: async () => tokens[Math.min(n++, tokens.length - 1)]!,
      });
      const url = `${BASE}/projects/1`;
      await c.projects.get(1);
      expect((await c.projects.get(1)).name).toBe("b");

      expect(t.seen[1]!.headers["authorization"]).toBe("Bearer token-a");
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"a"');
      expect(t.seen[2]!.headers["authorization"]).toBe("Bearer token-b");
      expect(t.seen[2]!.headers["if-none-match"]).toBeUndefined();
      expect(store.get(await credentialPartition("Bearer token-a"), url)?.etag).toBe('"a"');
      expect(store.get(await credentialPartition("Bearer token-b"), url)?.etag).toBe('"b"');
    });

    it("a third attempt on the rotated token still sends no stale validator", async () => {
      const store = new InMemoryCache();
      const tokens = ["token-a", "token-a", "token-b"];
      let n = 0;
      const t = scripted([
        json(project(1, "a"), { ETag: '"a"' }),
        json({}, { "Retry-After": "0" }, 503),
        json({}, { "Retry-After": "0" }, 503),
        json(project(1, "b"), { ETag: '"b"' }),
      ]);
      const c = createBasecampClient({
        accountId: "999", baseUrl: BASE, fetch: t.fetch, enableRetry: true, cache: store,
        accessToken: async () => tokens[Math.min(n++, tokens.length - 1)]!,
      });
      await c.projects.get(1);
      expect((await c.projects.get(1)).name).toBe("b");
      expect(t.seen[3]!.headers["authorization"]).toBe("Bearer token-b");
      expect(t.seen[3]!.headers["if-none-match"]).toBeUndefined();
    });

    it("a later attempt with the same token keeps that partition's validators", async () => {
      const store = new InMemoryCache();
      const t = scripted([
        json(project(1, "a"), { ETag: '"a"' }),
        json({}, { "Retry-After": "0" }, 503),
        notModified(),
      ]);
      const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: t.fetch, enableRetry: true, cache: store });
      await c.projects.get(1);
      expect((await c.projects.get(1)).name).toBe("a");
      expect(t.seen[2]!.headers["if-none-match"]).toBe('"a"');
    });
  });

  describe("configure that changes the URL", () => {
    const to2 = (r: Request) => new Request(r.url.replace("/projects/1", "/projects/2"), r);

    it("the diverted request carries no validator from the read's entry and is not stored under it", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "one"), { ETag: '"one"' }), json(project(2, "two"), { ETag: '"two"' })]);
      // A named identity: without one, a cache-only read with configure set misses.
      const c = client(t.fetch, { cache: store, cacheIdentity: "me" });
      await c.projects.get(1);
      expect((await c.projects.get(1, { configure: to2 })).name).toBe("two");
      expect(t.seen[1]!.request.url).toBe(`${BASE}/projects/2`);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(store.size).toBe(1);
      let configured = 0;
      const read = await c.projects.get(1, { ...cacheOnly, configure: (r) => { configured++; return to2(r); } });
      expect(read.name).toBe("one");
      expect(configured).toBe(0);
      expect(t.seen).toHaveLength(2);
    });

    it("with nothing stored, a diverted read stores nothing: cache-only then misses", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(2, "two"), { ETag: '"two"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1, { configure: to2 });
      expect(store.size).toBe(0);
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
    });

    it("a diverted 304 is not answered from the read's entry, and the entry stays", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "one"), { ETag: '"one"' }), notModified({ ETag: '"x"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      await c.projects.get(1, { configure: to2 }).catch(() => undefined);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect((await c.projects.get(1, cacheOnly)).name).toBe("one");
      expect(store.get(await partitionOf(store, `${BASE}/projects/1`), `${BASE}/projects/1`)?.etag).toBe('"one"');
    });

    it("a configure that leaves the URL alone still caches and revalidates", async () => {
      const t = scripted([json(project(1, "one"), { ETag: '"one"' }), notModified()]);
      const c = client(t.fetch);
      const tag = (r: Request) => { r.headers.set("X-Tag", "t"); };
      await c.projects.get(1, { configure: tag });
      expect((await c.projects.get(1, { configure: tag })).name).toBe("one");
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"one"');
      expect(t.seen[1]!.headers["x-tag"]).toBe("t");
    });

    it("is judged per attempt: a diverted attempt carries no validator, a later undiverted one does and is stored", async () => {
      const store = new InMemoryCache();
      const t = scripted([
        json(project(1, "one"), { ETag: '"one"' }),
        json({}, { "Retry-After": "0" }, 503),
        json(project(1, "fresh"), { ETag: '"fresh"' }),
      ]);
      const c = client(t.fetch, { cache: store, enableRetry: true });
      await c.projects.get(1);
      let attempt = 0;
      const once = (r: Request) => (attempt++ === 0 ? to2(r) : undefined);
      expect((await c.projects.get(1, { configure: once })).name).toBe("fresh");
      expect(t.seen[1]!.request.url).toBe(`${BASE}/projects/2`);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(t.seen[2]!.request.url).toBe(`${BASE}/projects/1`);
      expect(t.seen[2]!.headers["if-none-match"]).toBe('"one"');
      expect((await c.projects.get(1, cacheOnly)).name).toBe("fresh");
    });

    it("on a walk's later page: the diverted page is not stored, the first page is", async () => {
      const store = new InMemoryCache();
      const t = scripted([
        json([project(1)], { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"` }),
        json([project(3)], { ETag: '"p3"' }),
      ]);
      const c = client(t.fetch, { cache: store });
      const page3 = (r: Request) => (r.url.includes("page=2") ? new Request(r.url.replace("page=2", "page=3"), r) : undefined);
      await c.projects.list(undefined, { configure: page3 });
      expect(t.seen[1]!.request.url).toBe(`${BASE}/projects.json?page=3`);
      expect(store.size).toBe(1);
      await expect(c.projects.list(undefined, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
    });
  });

  describe("configure that changes the credential or the method", () => {
    const asOther = (r: Request) => { r.headers.set("Authorization", "Bearer other"); };

    it("a swapped Authorization carries no validator from the plan's partition and is not stored in it", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "mine"), { ETag: '"mine"' }), json(project(1, "theirs"), { ETag: '"theirs"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      expect((await c.projects.get(1, { configure: asOther })).name).toBe("theirs");
      expect(t.seen[1]!.headers["authorization"]).toBe("Bearer other");
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(store.size).toBe(1);
      expect((await c.projects.get(1, cacheOnly)).name).toBe("mine");
    });

    it("under a cacheIdentity, another credential's answer is not stored under the identity", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "mine"), { ETag: '"mine"' }), json(project(1, "theirs"), { ETag: '"theirs"' })]);
      const c = client(t.fetch, { cache: store, cacheIdentity: "user-a" });
      await c.projects.get(1);
      await c.projects.get(1, { configure: asOther });
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect((await c.projects.get(1, cacheOnly)).name).toBe("mine");
      expect(store.get("user-a", `${BASE}/projects/1`)?.etag).toBe('"mine"');
    });

    it("a 304 to a swapped credential is not answered from the plan's entry", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "mine"), { ETag: '"mine"' }), notModified({ ETag: '"mine"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      await expect(c.projects.get(1, { configure: asOther })).rejects.toBeDefined();
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
    });

    it("a removed Authorization under a cacheIdentity is not stored under the identity", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "anon"), { ETag: '"anon"' })]);
      const c = client(t.fetch, { cache: store, cacheIdentity: "user-a" });
      await c.projects.get(1, { configure: (r) => { r.headers.delete("Authorization"); } });
      expect(store.size).toBe(0);
    });

    it("a changed method is not stored as the GET", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "one"), { ETag: '"one"' }), json(project(1, "other"), { ETag: '"other"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      await c.projects.get(1, { configure: (r) => new Request(r, { method: "PUT", body: "{}" }) });
      expect(t.seen[1]!.request.method).toBe("PUT");
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect((await c.projects.get(1, cacheOnly)).name).toBe("one");
    });

    it("a validator of configure's own is not answered from the store, and the entry stays", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "one"), { ETag: '"v1"' }), notModified({ ETag: '"v2"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      await expect(c.projects.get(1, { configure: (r) => { r.headers.set("If-None-Match", '"v2"'); } })).rejects.toBeDefined();
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"v2"');
      expect(store.get(await partitionOf(store, `${BASE}/projects/1`), `${BASE}/projects/1`)?.etag).toBe('"v1"');
    });

    it("a configure that keeps the credential still caches and revalidates", async () => {
      const t = scripted([json(project(1, "one"), { ETag: '"one"' }), notModified()]);
      const c = client(t.fetch);
      const same = (r: Request) => { r.headers.set("Authorization", r.headers.get("Authorization")!); };
      await c.projects.get(1, { configure: same });
      expect((await c.projects.get(1, { configure: same })).name).toBe("one");
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"one"');
    });
  });

  describe("no credential, no partition", () => {
    const cookie = (value: string) => ({
      auth: { authenticate: async (headers: Headers) => { headers.set("Cookie", value); } },
      accessToken: undefined,
    });

    it("without cacheIdentity or Authorization the store is neither read nor written", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "a"), { ETag: '"a"' }), json(project(1, "b"), { ETag: '"b"' })]);
      const a = client(t.fetch, { cache: store, ...cookie("session=a") });
      const b = client(t.fetch, { cache: store, ...cookie("session=b") });
      await a.projects.get(1);
      expect(store.size).toBe(0);
      expect((await b.projects.get(1)).name).toBe("b");
      expect(t.seen[1]!.headers["cookie"]).toBe("session=b");
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(store.size).toBe(0);
    });

    it("cache-only fails cache_miss without sending; clearCache is a no-op", async () => {
      const store = new InMemoryCache();
      await store.set("credential:0000000000000000", `${BASE}/projects/1`, { etag: '"x"', body: new Uint8Array(), headers: {} });
      const t = scripted([]);
      const c = client(t.fetch, { cache: store, ...cookie("session=a") });
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      expect(t.seen).toHaveLength(0);
      await c.clearCache();
      expect(store.size).toBe(1);
    });

    it("a cacheIdentity gives such a client a partition", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1), { ETag: '"a"' })]);
      const c = client(t.fetch, { cache: store, ...cookie("session=a"), cacheIdentity: "user-1" });
      await c.projects.get(1);
      expect(store.size).toBe(1);
      await c.projects.get(1, cacheOnly);
      expect(t.seen).toHaveLength(1);
    });
  });

  describe("identity isolation", () => {
    it("two credentials over one shared store never read each other's entry", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "a"), { ETag: '"a"' }), json(project(1, "b"), { ETag: '"b"' })]);
      const a = client(t.fetch, { cache: store, accessToken: "token-a" });
      const b = client(t.fetch, { cache: store, accessToken: "token-b" });

      await a.projects.get(1);
      await expect(b.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      const fromB = await b.projects.get(1);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(fromB.name).toBe("b");
      expect((await a.projects.get(1, cacheOnly)).name).toBe("a");
      expect(store.size).toBe(2);
    });

    it("clearCache with a cacheIdentity clears it without authenticating", async () => {
      const store = new InMemoryCache();
      await store.set("A", `${BASE}/projects/1`, { etag: '"a"', body: new Uint8Array(), headers: {} });
      let authCalls = 0;
      const c = createBasecampClient({
        accountId: "999", baseUrl: BASE, fetch: scripted([]).fetch, cache: store, cacheIdentity: "A",
        auth: { authenticate: async () => { authCalls++; throw new Error("no credential right now"); } },
      });
      await c.clearCache();
      expect(store.size).toBe(0);
      expect(authCalls).toBe(0);
    });

    it("clear(identity) leaves another identity's entries; clearCache clears only this client's", async () => {
      const store = new InMemoryCache();
      const t = scripted([
        json(project(1, "A"), { ETag: '"a"' }),
        json(project(1, "B"), { ETag: '"b"' }),
        json(project(1, "B"), { ETag: '"b"' }),
      ]);
      const a = client(t.fetch, { cache: store, cacheIdentity: "A" });
      const b = client(t.fetch, { cache: store, cacheIdentity: "B" });
      await a.projects.get(1);
      await b.projects.get(1);

      store.clear("A");
      await expect(a.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      expect((await b.projects.get(1, cacheOnly)).name).toBe("B");

      await b.clearCache();
      await expect(b.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
    });

    it.each([undefined, "me"])("a GET in flight when clearCache runs stores nothing afterwards (identity %s)", async (identity) => {
      let started!: () => void;
      const sent = new Promise<void>((resolve) => { started = resolve; });
      let release!: () => void;
      const held = new Promise<void>((resolve) => { release = resolve; });
      let n = 0;
      const fetch = async (request: Request): Promise<Response> => {
        n++;
        if (n === 1) { started(); await held; }
        const response = json(project(1, n === 1 ? "Before" : "After"), { ETag: `"v${n}"` });
        Object.defineProperty(response, "url", { value: request.url });
        return response;
      };
      const c = client(fetch, identity ? { cacheIdentity: identity } : {});
      const read = c.projects.get(1);
      await sent;
      await c.clearCache();
      release();
      expect((await read).name).toBe("Before");
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      // A GET that begins after the clear stores as usual.
      await c.projects.get(1);
      expect((await c.projects.get(1, cacheOnly)).name).toBe("After");
    });

    it("clearCache with no identity clears the credential's partition", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1), { ETag: '"a"' }), json(project(1), { ETag: '"b"' })]);
      const a = client(t.fetch, { cache: store, accessToken: "token-a" });
      const b = client(t.fetch, { cache: store, accessToken: "token-b" });
      await a.projects.get(1);
      await b.projects.get(1);
      await a.clearCache();
      expect(store.size).toBe(1);
      await expect(a.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      await b.projects.get(1, cacheOnly);
    });
  });

  describe("responses the store may not keep", () => {
    it("a 200 that says no-store is not stored and evicts what was", async () => {
      const t = scripted([
        json(project(1, "Old"), { ETag: '"v1"' }),
        json(project(1, "New"), { ETag: '"v2"', "Cache-Control": "private, no-store" }),
      ]);
      const c = client(t.fetch);
      await c.projects.get(1);
      expect((await c.projects.get(1)).name).toBe("New");
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
    });

    it("a 304 that says no-store answers from the entry, then evicts it", async () => {
      const t = scripted([json(project(1, "Old"), { ETag: '"v1"' }), notModified({ "Cache-Control": "no-store" })]);
      const c = client(t.fetch);
      await c.projects.get(1);
      expect((await c.projects.get(1)).name).toBe("Old");
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
    });

    it("a response varying on a header the key cannot tell apart is not stored", async () => {
      const t = scripted([
        json(project(1, "Tagged"), { ETag: '"v1"', Vary: "Accept, X-Request-Tag" }),
        json(project(1, "Plain"), { ETag: '"v2"', Vary: "Accept, Accept-Encoding, Authorization" }),
      ]);
      const c = client(t.fetch);
      await c.projects.get(1);
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      await c.projects.get(1);
      expect((await c.projects.get(1, cacheOnly)).name).toBe("Plain");
    });
  });

  describe("cache-only with configure", () => {
    it("misses without a cacheIdentity, since configure could sign as someone else", async () => {
      const t = scripted([json(project(1, "Mine"), { ETag: '"v1"' })]);
      const c = client(t.fetch);
      await c.projects.get(1);
      await expect(c.projects.get(1, { ...cacheOnly, configure: () => {} })).rejects.toMatchObject({ code: "cache_miss" });
      expect(t.seen).toHaveLength(1);
    });

    it("answers under a cacheIdentity, which binds the partition", async () => {
      const t = scripted([json(project(1, "Mine"), { ETag: '"v1"' })]);
      const c = client(t.fetch, { cacheIdentity: "me" });
      await c.projects.get(1);
      expect((await c.projects.get(1, { ...cacheOnly, configure: () => {} })).name).toBe("Mine");
    });
  });

  describe("errors", () => {
    it("stale on error: a 503 revalidation ends observe with the retryable error after the cached emission, and the entry stays", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1, "stored"), { ETag: '"v1"' }), json({ error: "down" }, {}, 503)]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);

      const { emissions, error } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions.map((e) => [e.source, e.value.name])).toEqual([["cache", "stored"]]);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).retryable).toBe(true);
      expect((await c.projects.get(1, cacheOnly)).name).toBe("stored");
    });

    it("a network error leaves the entry", async () => {
      const t = scripted([json(project(1), { ETag: '"v1"' }), () => { throw new TypeError("fetch failed"); }]);
      const c = client(t.fetch);
      await c.projects.get(1);
      await expect(c.projects.get(1)).rejects.toThrow("fetch failed");
      await c.projects.get(1, cacheOnly);
    });

    for (const status of [401, 403, 404, 410]) {
      it(`a ${status} removes the entry`, async () => {
        const t = scripted([json(project(1), { ETag: '"v1"' }), json({ error: "no" }, {}, status)]);
        const c = client(t.fetch);
        await c.projects.get(1);
        const { emissions, error } = await collect(c.observe((o) => c.projects.get(1, o)));
        expect(emissions.map((e) => e.source)).toEqual(["cache"]);
        expect(error).toBeInstanceOf(BasecampError);
        await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      });
    }

    it("a 2xx without validators removes the entry", async () => {
      const t = scripted([json(project(1), { ETag: '"v1"' }), json(project(1, "fresh"))]);
      const c = client(t.fetch);
      await c.projects.get(1);
      expect((await c.projects.get(1)).name).toBe("fresh");
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
    });
  });

  describe("policies", () => {
    it("cacheOnly answers a hit without a request and fires no request hook", async () => {
      const events: string[] = [];
      const hooks: BasecampHooks = {
        onOperationStart: () => events.push("op-start"),
        onOperationEnd: (_i, r) => events.push(r.error ? `op-end:${(r.error as BasecampError).code}` : "op-end"),
        onRequestStart: () => events.push("req-start"),
        onRequestEnd: () => events.push("req-end"),
      };
      const t = scripted([json(project(1, "stored"), { ETag: '"v1"' })]);
      const c = client(t.fetch, { hooks });
      await c.projects.get(1);
      events.length = 0;

      expect((await c.projects.get(1, cacheOnly)).name).toBe("stored");
      expect(t.seen).toHaveLength(1);
      expect(events).toEqual(["op-start", "op-end"]);
    });

    it("cacheOnly with nothing stored throws cache_miss (exit 11, not retryable) and sends nothing", async () => {
      const events: string[] = [];
      const hooks: BasecampHooks = {
        onOperationEnd: (_i, r) => events.push(`op-end:${(r.error as BasecampError | undefined)?.code}`),
        onRequestStart: () => events.push("req-start"),
      };
      const t = scripted([]);
      const c = client(t.fetch, { hooks });
      const err = await c.projects.get(1, cacheOnly).catch((e) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect(err.code).toBe("cache_miss");
      expect(err.exitCode).toBe(11);
      expect(err.retryable).toBe(false);
      expect(t.seen).toHaveLength(0);
      expect(events).toEqual(["op-end:cache_miss"]);
    });

    it("cacheOnly on a walk misses on a page that is not stored", async () => {
      const store = new InMemoryCache();
      const t = scripted([
        json([project(1)], { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"` }),
        json([project(2)], { ETag: '"p2"' }),
      ]);
      const c = client(t.fetch, { cache: store });
      await c.projects.list();
      expect((await c.projects.list(undefined, cacheOnly)).map((p) => p.id)).toEqual([1, 2]);
      await store.remove(await partitionOf(store, `${BASE}/projects.json?page=2`), `${BASE}/projects.json?page=2`);
      await expect(c.projects.list(undefined, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      expect(t.seen).toHaveLength(2);
    });

    it("networkOnly sends no validators and stores the result", async () => {
      const t = scripted([json(project(1, "old"), { ETag: '"v1"' }), json(project(1, "new"), { ETag: '"v2"' }), notModified()]);
      const c = client(t.fetch);
      await c.projects.get(1);
      expect((await c.projects.get(1, networkOnly)).name).toBe("new");
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      expect(t.seen[1]!.headers["cache-control"]).toBeUndefined();
      expect((await c.projects.get(1, cacheOnly)).name).toBe("new");
      await c.projects.get(1);
      expect(t.seen[2]!.headers["if-none-match"]).toBe('"v2"');
    });

    it("a value that is not a policy is treated as default", async () => {
      const t = scripted([json(project(1), { ETag: '"v1"' }), notModified()]);
      const c = client(t.fetch);
      await c.projects.get(1);
      await c.projects.get(1, { values: { [CACHE_POLICY]: "sometimes" } });
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"v1"');
    });

    it("the policy has no effect on a request that is not a GET", async () => {
      const t = scripted([json(project(1))]);
      const c = client(t.fetch);
      await c.projects.update(1, { name: "x" }, cacheOnly);
      expect(t.seen).toHaveLength(1);
      expect(t.seen[0]!.headers["cache-control"]).toBeUndefined();
    });
  });

  describe("corrupt entries", () => {
    function corruptStore(): InMemoryCache {
      const store = new InMemoryCache();
      return store;
    }

    it("a stored body that does not decode is a miss on 304: removed, refetched unconditionally, no decode error", async () => {
      const store = corruptStore();
      const t = scripted([json(project(1), { ETag: '"v1"' }), notModified(), json(project(1, "refetched"), { ETag: '"v2"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      await corrupt(store);

      const fresh = await c.projects.get(1);
      expect(fresh.name).toBe("refetched");
      expect(t.seen).toHaveLength(3);
      expect(t.seen[1]!.headers["if-none-match"]).toBe('"v1"');
      expect(t.seen[2]!.headers["if-none-match"]).toBeUndefined();
      // The refetched response replaced the corrupt entry.
      expect((await c.projects.get(1, cacheOnly)).name).toBe("refetched");
    });

    it("the resend after a corrupt entry starts from the SDK's request, not from what configure made of it", async () => {
      const store = corruptStore();
      const t = scripted([json(project(1), { ETag: '"v1"' }), notModified(), json(project(1, "refetched"), { ETag: '"v2"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      await corrupt(store);
      const trace = (r: Request) => { r.headers.append("X-Trace", "x"); };

      expect((await c.projects.get(1, { configure: trace })).name).toBe("refetched");
      expect(t.seen[1]!.headers["x-trace"]).toBe("x");
      expect(t.seen[2]!.headers["x-trace"]).toBe("x");
      expect(t.seen[2]!.headers["if-none-match"]).toBeUndefined();
      expect((await c.projects.get(1, cacheOnly)).name).toBe("refetched");
    });

    it("a corrupt entry under cacheOnly is cache_miss and is removed", async () => {
      const store = corruptStore();
      const t = scripted([json(project(1), { ETag: '"v1"' })]);
      const c = client(t.fetch, { cache: store });
      await c.projects.get(1);
      await corrupt(store);
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      expect(store.size).toBe(0);
    });

    it("a stored entry with neither validator is a miss and is removed", async () => {
      const store = new InMemoryCache();
      store.set("u", `${BASE}/projects/1`, { body: new TextEncoder().encode("{}"), headers: {} });
      const t = scripted([json(project(1))]);
      const c = client(t.fetch, { cache: store, cacheIdentity: "u" });
      await expect(c.projects.get(1, cacheOnly)).rejects.toMatchObject({ code: "cache_miss" });
      expect(store.size).toBe(0);
      expect(t.seen).toHaveLength(0);
    });

    it("a store that throws is a miss, and a throwing set never fails the call", async () => {
      const throwing: ResponseCache = {
        persistent: false,
        get: () => { throw new Error("disk"); },
        set: () => { throw new Error("disk"); },
        remove: () => { throw new Error("disk"); },
        clear: () => {},
        clearAll: () => {},
      };
      const t = scripted([json(project(1), { ETag: '"v1"' }), json(project(1), { ETag: '"v1"' })]);
      const c = client(t.fetch, { cache: throwing });
      await c.projects.get(1);
      await c.projects.get(1);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
    });
  });

  describe("no SDK store", () => {
    it("cacheOnly sets Cache-Control: only-if-cached and the transport sees the key", async () => {
      const t = scripted([json(project(1))]);
      const c = client(t.fetch, { enableCache: false });
      await c.projects.get(1, cacheOnly);
      expect(t.seen[0]!.headers["cache-control"]).toBe("only-if-cached");
      expect(t.seen[0]!.options?.values?.[CACHE_POLICY]).toBe("cache-only");
    });

    it("networkOnly sets Cache-Control: no-cache, on every page of a walk", async () => {
      const t = scripted([
        json([project(1)], { Link: `<${BASE}/projects.json?page=2>; rel="next"` }),
        json([project(2)]),
      ]);
      const c = client(t.fetch, { enableCache: false });
      await c.projects.list(undefined, networkOnly);
      expect(t.seen.map((s) => s.headers["cache-control"])).toEqual(["no-cache", "no-cache"]);
    });

    it("a caller Cache-Control header wins", async () => {
      const t = scripted([json(project(1))]);
      const c = client(t.fetch, { enableCache: false });
      await c.projects.get(1, { ...cacheOnly, headers: { "Cache-Control": "max-age=60" } });
      expect(t.seen[0]!.headers["cache-control"]).toBe("max-age=60");
    });

    it("default sets no Cache-Control", async () => {
      const t = scripted([json(project(1))]);
      await client(t.fetch, { enableCache: false }).projects.get(1);
      expect(t.seen[0]!.headers["cache-control"]).toBeUndefined();
    });
  });

  describe("configuration", () => {
    const persistent: ResponseCache = Object.assign(new InMemoryCache(), { persistent: true }) as unknown as ResponseCache;

    it("a persistent store without cacheIdentity is a usage error at construction", () => {
      expect(() => client(async () => json({}), { cache: persistent })).toThrow(
        expect.objectContaining({ code: "usage" }),
      );
      expect(() => client(async () => json({}), { cache: persistent, cacheIdentity: "user-1" })).not.toThrow();
    });

    it("cacheIdentity must be non-empty and must not begin with credential:", () => {
      expect(() => client(async () => json({}), { cacheIdentity: "" })).toThrow(expect.objectContaining({ code: "usage" }));
      expect(() => client(async () => json({}), { cacheIdentity: "credential:abc" })).toThrow(
        expect.objectContaining({ code: "usage" }),
      );
    });

    it("cache wins over enableCache, and the derived partition is credential: + 16 hex", async () => {
      const seen: string[] = [];
      const store = new InMemoryCache();
      const spy: ResponseCache = {
        persistent: false,
        get: (p, u) => { seen.push(p); return store.get(p, u); },
        set: (p, u, r) => store.set(p, u, r),
        remove: (p, u) => store.remove(p, u),
        clear: (p) => store.clear(p),
        clearAll: () => store.clearAll(),
      };
      const t = scripted([json(project(1), { ETag: '"v1"' })]);
      await client(t.fetch, { cache: spy, enableCache: true }).projects.get(1);
      expect(seen).toHaveLength(1);
      expect(seen[0]).toMatch(/^credential:[0-9a-f]{16}$/);
    });

    it("stores only the STORED_HEADERS", async () => {
      const store = new InMemoryCache();
      const t = scripted([json(project(1), { ETag: '"v1"', "Set-Cookie": "s=1", "X-Total-Count": "1" })]);
      const c = client(t.fetch, { cache: store, cacheIdentity: "u" });
      await c.projects.get(1);
      const entry = store.get("u", `${BASE}/projects/1`)!;
      expect(Object.keys(entry.headers).sort()).toEqual(["Content-Type", "ETag", "X-Total-Count"]);
    });
  });

  describe("InMemoryCache", () => {
    const entry = (n: number): CachedResponse => ({ etag: `"${n}"`, body: new Uint8Array(), headers: {} });

    it("refuses a maxEntries that is not a positive integer", () => {
      for (const bad of [0, -1, 1.5, Number.NaN, Number.POSITIVE_INFINITY]) {
        expect(() => new InMemoryCache(bad)).toThrow(BasecampError);
      }
      expect(() => new InMemoryCache(1)).not.toThrow();
    });

    it("evicts the oldest-inserted entry across partitions when full", () => {
      const store = new InMemoryCache(2);
      store.set("a", "u1", entry(1));
      store.set("b", "u2", entry(2));
      store.get("a", "u1"); // reading does not refresh (FIFO, not LRU)
      store.set("a", "u3", entry(3));
      expect(store.get("a", "u1")).toBeUndefined();
      expect(store.get("b", "u2")).toBeDefined();
      expect(store.get("a", "u3")).toBeDefined();
    });

    it("clear(partition) leaves other partitions, whatever the URLs; clearAll clears everything", () => {
      const store = new InMemoryCache();
      store.set("a", "same", entry(1));
      store.set("b", "same", entry(2));
      store.clear("a");
      expect(store.get("a", "same")).toBeUndefined();
      expect(store.get("b", "same")?.etag).toBe('"2"');
      store.clearAll();
      expect(store.size).toBe(0);
    });
  });
});

/** Replace every stored body with bytes that are not JSON. */
async function corrupt(store: InMemoryCache): Promise<void> {
  const url = `${BASE}/projects/1`;
  const partition = await partitionOf(store, url);
  const existing = store.get(partition, url)!;
  store.set(partition, url, { ...existing, body: new TextEncoder().encode("{not json") });
}

/** The derived partition for an Authorization value. */
async function credentialPartition(authorization: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(authorization));
  return `credential:${Array.from(new Uint8Array(digest).slice(0, 8)).map((b) => b.toString(16).padStart(2, "0")).join("")}`;
}

/** The single partition holding `url` in `store` (tests use one credential). */
async function partitionOf(store: InMemoryCache, url: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("Bearer tok"));
  const hex = Array.from(new Uint8Array(digest).slice(0, 8)).map((b) => b.toString(16).padStart(2, "0")).join("");
  const partition = `credential:${hex}`;
  expect(store.get(partition, url), "expected an entry under the token's partition").toBeDefined();
  return partition;
}
