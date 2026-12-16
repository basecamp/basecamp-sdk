/**
 * observePages (SPEC section 13 "Reactive reads"): cached-then-fresh over a
 * whole list, a page at a time, keeping the cached prefix where observe over a
 * whole walk is all or nothing.
 */
import { describe, it, expect } from "vitest";
import {
  BasecampError,
  CACHE_POLICY,
  createBasecampClient,
  markNotModified,
  markWalkTag,
  type BasecampClient,
  type ExecutorRequest,
  type ObservedPages,
} from "../src/index.js";

const API = "https://3.basecampapi.com/999";

const project = (id: number) => ({
  id,
  name: `P${id}`,
  status: "active",
  created_at: "2025-01-01T00:00:00Z",
  updated_at: "2025-01-01T00:00:00Z",
});

function json(body: unknown, headers: Record<string, string> = {}, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", ...headers } });
}

const next = (page: number) => ({ Link: `<${API}/projects.json?page=${page}>; rel="next"` });

const pagesOf = (client: BasecampClient) =>
  client.observePages((continuation, o) => client.projects.listPage({ continuation }, o));

type Shape = { source: string; complete: boolean; ids: number[][] };
const shape = (e: ObservedPages<{ id: number }>): Shape => ({
  source: e.source,
  complete: e.complete,
  ids: e.pages.map((p) => p.items.map((i) => i.id)),
});

async function collect(stream: AsyncIterable<ObservedPages<{ id: number }>>): Promise<{ emitted: Shape[]; error?: unknown }> {
  const emitted: Shape[] = [];
  try {
    for await (const e of stream) emitted.push(shape(e));
    return { emitted };
  } catch (error) {
    return { emitted, error };
  }
}

const isPage2 = (url: string) => new URL(url).searchParams.get("page") === "2";

describe("observePages under an app executor", () => {
  it("emits the cached prefix when page 2 misses, then every page from the network", async () => {
    const seen: Array<{ url: string; policy: unknown }> = [];
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      executor: async (r: ExecutorRequest) => {
        const policy = r.requestOptions.values?.[CACHE_POLICY];
        seen.push({ url: r.url, policy });
        if (policy === "cache-only") {
          // Page 1 was stored by walk w, so the cache pass goes on to page 2 (SPEC "Page walks").
          return isPage2(r.url) ? new Response(null, { status: 504 }) : markWalkTag(json([project(1)], next(2)), "w/1");
        }
        return isPage2(r.url) ? json([project(2), project(3)]) : json([project(1)], next(2));
      },
    });

    const { emitted, error } = await collect(pagesOf(client));

    expect(error).toBeUndefined();
    expect(emitted).toEqual([
      { source: "cache", complete: false, ids: [[1]] },
      { source: "network", complete: true, ids: [[1], [2, 3]] },
    ]);
    expect(seen.map((s) => s.policy)).toEqual(["cache-only", "cache-only", "network-only", "network-only"]);
  });

  it("marks a cached list complete when every page hit, stored by one walk", async () => {
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      executor: async (r) => {
        const page = isPage2(r.url) ? json([project(2)]) : json([project(1)], next(2));
        return r.requestOptions.values?.[CACHE_POLICY] === "cache-only" ? markWalkTag(page, isPage2(r.url) ? "w/2" : "w/1") : page;
      },
    });

    const { emitted } = await collect(pagesOf(client));

    expect(emitted.map((e) => [e.source, e.complete])).toEqual([["cache", true], ["network", true]]);
  });

  it("ends with the network error after the cache emission, which stands", async () => {
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      executor: async (r) => {
        if (r.requestOptions.values?.[CACHE_POLICY] === "cache-only") return json([project(1)]);
        return json({ error: "gone" }, {}, 404);
      },
    });

    const { emitted, error } = await collect(pagesOf(client));

    expect(emitted).toEqual([{ source: "cache", complete: true, ids: [[1]] }]);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("not_found");
  });

  it("cancels the network read in flight when the stream is closed", async () => {
    let aborted = false;
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      executor: (r) => {
        if (r.requestOptions.values?.[CACHE_POLICY] === "cache-only") return Promise.resolve(json([project(1)]));
        return new Promise<Response>((_resolve, reject) => {
          r.signal?.addEventListener("abort", () => {
            aborted = true;
            reject(r.signal!.reason);
          });
        });
      },
    });

    const iterator = pagesOf(client)[Symbol.asyncIterator]();
    expect((await iterator.next()).value?.source).toBe("cache");
    const pending = iterator.next();
    await new Promise((resolve) => setTimeout(resolve, 10));
    await iterator.return!();

    expect(aborted).toBe(true);
    // As with observe: nothing is emitted after return(); a rejection, if any, is the abort.
    const settled = await pending.then((r) => r, (e: unknown) => e);
    expect(settled instanceof Error ? settled.name : settled).toEqual(
      settled instanceof Error ? "AbortError" : { done: true, value: undefined },
    );
  });
});

describe("observePages on the default stack", () => {
  it("without a store or an executor emits the network walk alone, sending no only-if-cached", async () => {
    const sent: Request[] = [];
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      fetch: async (request) => {
        sent.push(request as Request);
        return isPage2((request as Request).url) ? json([project(2)]) : json([project(1)], next(2));
      },
    });

    const { emitted } = await collect(pagesOf(client));

    expect(emitted).toEqual([{ source: "network", complete: true, ids: [[1], [2]] }]);
    expect(sent).toHaveLength(2);
    expect(sent.map((r) => r.headers.get("Cache-Control"))).toEqual(["no-cache", "no-cache"]);
  });

  it("with the ETag store keeps a stored page 1 when page 2 was never stored", async () => {
    const sent: string[] = [];
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async (request) => {
        const r = request as Request;
        sent.push(r.url);
        return isPage2(r.url)
          ? json([project(2)])
          : json([project(1)], { ...next(2), ETag: '"p1"' });
      },
    });
    await client.projects.listPage();
    sent.length = 0;

    const { emitted, error } = await collect(pagesOf(client));

    expect(error).toBeUndefined();
    expect(emitted).toEqual([
      { source: "cache", complete: false, ids: [[1]] },
      { source: "network", complete: true, ids: [[1], [2]] },
    ]);
    // The cache pass sent nothing; the network pass read both pages.
    expect(sent).toHaveLength(2);
  });

  it("stops a cache pass whose stored links cycle at the client's page cap", async () => {
    // A store answering one URL with the tag a page walk needs at every step
    // (no real store can: it keeps one tag per URL), so only the cap stops it.
    let cached = 0;
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      maxPages: 3,
      executor: async (r) =>
        r.requestOptions.values?.[CACHE_POLICY] === "cache-only"
          ? markWalkTag(json([project(1)], next(2)), `w/${++cached}`)
          : json([project(1)]),
    });

    const { emitted } = await collect(pagesOf(client));

    expect(emitted[0]).toEqual({ source: "cache", complete: false, ids: [[1], [1], [1]] });
  });

  describe("the network emission's complete follows the last page read, as §8 truncation does", () => {
    const capped = (maxPages: number) =>
      createBasecampClient({
        accountId: "999",
        accessToken: "tok",
        baseUrl: API,
        enableRetry: false,
        maxPages,
        fetch: async (request) =>
          isPage2((request as Request).url) ? json([project(2)]) : json([project(1)], next(2)),
      });

    it("stopped at the page cap with a next link still present: complete is false", async () => {
      const client = capped(1);
      const emissions: ObservedPages<{ id: number }>[] = [];
      for await (const e of pagesOf(client)) emissions.push(e);
      expect(emissions.map(shape)).toEqual([{ source: "network", complete: false, ids: [[1]] }]);
      expect(emissions[0]!.pages.at(-1)!.next).toBe(`${API}/projects.json?page=2`);
    });

    it("a two-page walk under a cap of two or more ends complete", async () => {
      for (const maxPages of [2, 3]) {
        const { emitted } = await collect(pagesOf(capped(maxPages)));
        expect(emitted).toEqual([{ source: "network", complete: true, ids: [[1], [2]] }]);
      }
    });
  });
});

describe("observePages' notModified (SPEC section 13 \"Revalidated responses\")", () => {
  const flags = async (stream: AsyncIterable<ObservedPages<{ id: number }>>) => {
    const seen: Array<[string, boolean]> = [];
    for await (const e of stream) seen.push([e.source, e.notModified]);
    return seen;
  };

  it("under an app executor: true when every page of the walk came back flagged; a cache emission is false", async () => {
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      executor: async (r) => {
        const page = isPage2(r.url) ? json([project(2)]) : json([project(1)], next(2));
        return r.requestOptions.values?.[CACHE_POLICY] === "cache-only"
          ? markWalkTag(page, isPage2(r.url) ? "w/2" : "w/1")
          : markNotModified(page);
      },
    });
    expect(await flags(pagesOf(client))).toEqual([["cache", false], ["network", true]]);
  });

  it("under an app executor: false when the cache emission held fewer pages than the walk, every page flagged", async () => {
    // Untagged pages: the cache emission is page 1 alone, so the network's two
    // pages are not what the app was shown, however revalidated.
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      executor: async (r) => {
        const page = isPage2(r.url) ? json([project(2)]) : json([project(1)], next(2));
        return r.requestOptions.values?.[CACHE_POLICY] === "cache-only" ? page : markNotModified(page);
      },
    });
    expect(await flags(pagesOf(client))).toEqual([["cache", false], ["network", false]]);
  });

  it("under an app executor: one fresh page makes it false", async () => {
    const client = createBasecampClient({
      accountId: "999",
      baseUrl: API,
      executor: async (r) => {
        if (r.requestOptions.values?.[CACHE_POLICY] === "cache-only") return new Response(null, { status: 504 });
        return isPage2(r.url) ? json([project(2)]) : markNotModified(json([project(1)], next(2)));
      },
    });
    expect(await flags(pagesOf(client))).toEqual([["network", false]]);
  });

  it("with the ETag store: true when the store answered every page with a 304, false after a fresh one", async () => {
    let fresh = false;
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async (request) => {
        const r = request as Request;
        const etag = isPage2(r.url) ? '"p2"' : '"p1"';
        if (!fresh && r.headers.get("If-None-Match") === etag) return new Response(null, { status: 304, headers: { ETag: etag } });
        return isPage2(r.url) ? json([project(2)], { ETag: etag }) : json([project(1)], { ...next(2), ETag: etag });
      },
    });
    await client.projects.list();

    expect(await flags(pagesOf(client))).toEqual([["cache", false], ["network", true]]);
    fresh = true;
    expect(await flags(pagesOf(client))).toEqual([["cache", false], ["network", false]]);
  });

  it("without a store or an executor it is false", async () => {
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      fetch: async () => markNotModified(json([project(1)])),
    });
    expect(await flags(pagesOf(client))).toEqual([["network", false]]);
  });
});
