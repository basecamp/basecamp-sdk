/**
 * Page walks (SPEC §13 "Cache Policy and Reactive Reads", "Page walks"): a
 * cache emission never joins two reads, or calls such a join complete; a store
 * that stages leaves the last finished walk whole; a full list() is a walk.
 */
import { describe, it, expect } from "vitest";
import {
  BasecampError,
  CACHE_POLICY,
  CacheMissError,
  PAGE_WALK,
  createBasecampClient,
  markNotModified,
  markWalkTag,
  requestOptionsFor,
  type BasecampClient,
  type ExecutorRequest,
  type ObservedPages,
  type PageWalk,
  type RequestExecutor,
} from "../src/index.js";
import { walkingStore } from "./helpers/walking-executor.js";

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

const pageNumber = (url: string) => Number(new URL(url).searchParams.get("page") ?? "1");

/** A paginated list the test rewrites between reads: its pages, and the pages that fail or are gone. */
class ListOrigin {
  pages: number[][] = [];
  failing = new Set<number>();
  gone = new Set<number>();
  /** Pages whose answer waits for the test to release it. */
  holding = new Set<number>();
  readonly held: Array<{ page: number; release: () => void }> = [];

  async answer(url: string): Promise<Response> {
    const n = pageNumber(url);
    // The answer is decided when the request arrives; a held one is delivered later.
    const response = this.respond(n);
    if (this.holding.has(n)) {
      this.holding.delete(n);
      await new Promise<void>((release) => this.held.push({ page: n, release }));
    }
    return response;
  }

  private respond(n: number): Response {
    if (this.failing.has(n)) return json({ error: "unavailable" }, {}, 503);
    if (this.gone.has(n)) return json({ error: "gone" }, {}, 404);
    const ids = this.pages[n - 1] ?? [];
    const link: Record<string, string> = n < this.pages.length ? { Link: `<${API}/projects.json?page=${n + 1}>; rel="next"` } : {};
    return json(ids.map(project), { ETag: `"${ids.join("-")}"`, ...link });
  }
}

const pagesOf = (client: BasecampClient, options?: Parameters<BasecampClient["observePages"]>[1]) =>
  client.observePages((continuation, o) => client.projects.listPage({ continuation }, o), options);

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

/** The stream's cache emission, if it made one. */
async function cacheEmission(client: BasecampClient): Promise<Shape | undefined> {
  const { emitted } = await collect(pagesOf(client));
  return emitted.find((e) => e.source === "cache");
}

const onExecutor = (executor: RequestExecutor, maxPages?: number) =>
  createBasecampClient({ accountId: "999", baseUrl: API, executor, ...(maxPages ? { maxPages } : {}) });

const onSdkStore = (origin: ListOrigin, maxPages?: number) =>
  createBasecampClient({
    accountId: "999",
    accessToken: "tok",
    baseUrl: API,
    enableRetry: false,
    enableCache: true,
    ...(maxPages ? { maxPages } : {}),
    fetch: (request) => origin.answer((request as Request).url),
  });

/** Settles once `condition` holds, within 2 s: a count of event-loop turns runs out too soon on a loaded machine. */
async function until(condition: () => boolean, what: string): Promise<void> {
  const deadline = Date.now() + 2000;
  while (!condition() && Date.now() < deadline) await new Promise((resolve) => setImmediate(resolve));
  if (!condition()) throw new Error(`never: ${what}`);
}

type Kind = "staging executor" | "tag-only executor" | "untagged executor" | "SDK store";

function clientFor(kind: Kind, origin: ListOrigin, maxPages?: number) {
  if (kind === "SDK store") return { client: onSdkStore(origin, maxPages), calls: [] as string[] };
  const store = walkingStore((r) => origin.answer(r.url), {
    stages: kind === "staging executor",
    tags: kind !== "untagged executor",
  });
  return { client: onExecutor(store.executor, maxPages), calls: store.calls, executor: store.executor };
}

describe("a walk that fails after page 1 never makes a torn cache emission", () => {
  const cases: Array<[Kind, Shape]> = [
    // The last finished walk, whole.
    ["staging executor", { source: "cache", complete: true, ids: [[1], [2]] }],
    ["SDK store", { source: "cache", complete: true, ids: [[1], [2]] }],
    // The newest read's pages up to the first it didn't rewrite.
    ["tag-only executor", { source: "cache", complete: false, ids: [[10]] }],
    // The first page alone.
    ["untagged executor", { source: "cache", complete: false, ids: [[10]] }],
  ];

  for (const [kind, expected] of cases) {
    it(`${kind}: the next cache emission is ${JSON.stringify(expected.ids)}, complete ${expected.complete}, never [[10], [2]]`, async () => {
      const origin = new ListOrigin();
      origin.pages = [[1], [2]];
      const { client } = clientFor(kind, origin);
      // Walk A stores both pages.
      expect((await collect(pagesOf(client))).error).toBeUndefined();

      // Walk B reads a new page 1, then page 2 answers 503.
      origin.pages = [[10], [20]];
      origin.failing.add(2);
      const failed = await collect(pagesOf(client));
      expect((failed.error as BasecampError).httpStatus).toBe(503);

      const cached = await cacheEmission(client);
      expect(cached).toEqual(expected);
      // Never the join of B's page 1 and A's page 2, least of all called complete.
      expect(cached?.ids).not.toEqual([[10], [2]]);
    });
  }
});

describe("a walk maxPages cut short leaves no join with the old page after it", () => {
  for (const kind of ["staging executor", "tag-only executor"] as const) {
    it(`${kind}: a three-page walk, then a two-page one, reads back as the two pages, incomplete`, async () => {
      const origin = new ListOrigin();
      origin.pages = [[1], [2], [3]];
      const store = walkingStore((r) => origin.answer(r.url), { stages: kind === "staging executor" });
      const whole = onExecutor(store.executor, 10);
      const capped = onExecutor(store.executor, 2);
      await collect(pagesOf(whole));

      origin.pages = [[10], [20], [30]];
      const truncated = await collect(pagesOf(capped));
      expect(truncated.emitted.at(-1)).toEqual({ source: "network", complete: false, ids: [[10], [20]] });

      // Page 3 is still walk A's: not joined, and the list is not called complete.
      expect(await cacheEmission(whole)).toEqual({ source: "cache", complete: false, ids: [[10], [20]] });
    });
  }
});

describe("finishWalk is called exactly once per walk", () => {
  const finishes = (calls: string[]) => calls.filter((c) => c.startsWith("finish "));

  it("committed before the network emission when the walk ends", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const { client, calls } = clientFor("staging executor", origin);
    const seenAtEmission: string[][] = [];
    for await (const e of pagesOf(client)) if (e.source === "network") seenAtEmission.push([...calls]);
    expect(seenAtEmission).toHaveLength(1);
    expect(seenAtEmission[0]).toHaveLength(2);
    const [begin, finish] = seenAtEmission[0]!;
    const id = begin!.slice("begin ".length);
    expect(finish).toBe(`finish ${id} true`);
  });

  it("abandoned once on an error", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    origin.failing.add(2);
    const { client, calls } = clientFor("staging executor", origin);
    expect((await collect(pagesOf(client))).error).toBeInstanceOf(BasecampError);
    expect(calls).toHaveLength(2);
    expect(finishes(calls)).toEqual([`finish ${calls[0]!.slice("begin ".length)} false`]);
  });

  it("abandoned once on return(), and an answer landing afterwards is neither emitted nor stored", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const store = walkingStore((r) => origin.answer(r.url));
    const client = onExecutor(store.executor);
    await collect(pagesOf(client));

    origin.pages = [[10], [20]];
    origin.holding.add(2);
    store.calls.length = 0;
    const iterator = pagesOf(client)[Symbol.asyncIterator]();
    expect((await iterator.next()).value?.source).toBe("cache");
    const pending = iterator.next();
    await until(() => origin.held.length === 1, "page 2 requested");
    await iterator.return!();
    expect(finishes(store.calls)).toEqual([`finish ${store.calls[0]!.slice("begin ".length)} false`]);

    // Page 2's answer lands after return(), the executor ignoring the abort.
    origin.held[0]!.release();
    expect(await pending.then((r) => r, (e: unknown) => e)).toEqual({ done: true, value: undefined });
    expect(finishes(store.calls)).toHaveLength(1);
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });
  });

  it("SDK store: an answer landing after return() is not stored over the last finished walk", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const client = onSdkStore(origin);
    await collect(pagesOf(client));

    origin.pages = [[10], [20]];
    origin.holding.add(2);
    const iterator = pagesOf(client)[Symbol.asyncIterator]();
    expect((await iterator.next()).value?.source).toBe("cache");
    const pending = iterator.next();
    await until(() => origin.held.length === 1, "page 2 requested");
    await iterator.return!();
    // The transport ignores the abort: page 2's 200 still reaches the store.
    origin.held[0]!.release();
    await pending.then((r) => r, (e: unknown) => e);
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });
  });

  it("abandoned once when the caller's signal aborts the walk", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    origin.holding.add(2);
    const controller = new AbortController();
    const executor = walkingStore(async (r) => {
      const answer = origin.answer(r.url);
      // This executor gives up when the call is cancelled.
      return await new Promise<Response>((resolve, reject) => {
        r.signal?.addEventListener("abort", () => reject(r.signal!.reason));
        answer.then(resolve, reject);
      });
    });
    const client = onExecutor(executor.executor);
    const done = collect(pagesOf(client, { signal: controller.signal }));
    await until(() => origin.held.length === 1, "page 2 requested");
    controller.abort();
    const { error } = await done;
    expect((error as Error).name).toBe("AbortError");
    expect(finishes(executor.calls)).toHaveLength(1);
    expect(finishes(executor.calls)[0]).toMatch(/ false$/);
    origin.held[0]!.release();
  });

  it("finish never runs ahead of a slow begin, and a throwing staging call fails nothing", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1]];
    const order: string[] = [];
    const execute = (r: ExecutorRequest) => origin.answer(r.url);
    const executor: RequestExecutor = Object.assign(execute, {
      async beginWalk(id: string) {
        await new Promise((resolve) => setTimeout(resolve, 5));
        order.push(`begin ${id}`);
        throw new Error("begin failed");
      },
      finishWalk(id: string, commit: boolean) {
        order.push(`finish ${id} ${commit}`);
        throw new Error("finish failed");
      },
    });
    const { emitted, error } = await collect(pagesOf(onExecutor(executor)));
    expect(error).toBeUndefined();
    expect(emitted.at(-1)).toEqual({ source: "network", complete: true, ids: [[1]] });
    expect(order.map((o) => o.split(" ")[0])).toEqual(["begin", "finish"]);
    expect(order[1]).toMatch(/ true$/);
  });
});

describe("the SDK store stages walks", () => {
  it("of two overlapping walks committed in the opposite order to their begins, the later-begun one stands", async () => {
    const origin = new ListOrigin();
    origin.pages = [[100]];
    origin.holding.add(1);
    const client = onSdkStore(origin);

    // Walk X begins and sends page 1, whose answer the origin holds.
    const x = collect(pagesOf(client));
    await until(() => origin.held.length === 1, "walk X's page 1 requested");

    // Walk Y begins after it, reads the new list and commits first.
    origin.pages = [[200]];
    const y = await collect(pagesOf(client));
    expect(y.emitted.at(-1)).toEqual({ source: "network", complete: true, ids: [[200]] });

    // X's answer lands and X commits last: it does not write over Y's.
    origin.held[0]!.release();
    expect((await x).emitted.at(-1)).toEqual({ source: "network", complete: true, ids: [[100]] });

    origin.failing.add(1);
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[200]] });
  });

  it("a held walk keeps a page answered 304 though another walk committed meanwhile", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    let conditional = 0;
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async (input) => {
        const request = input as Request;
        const answer = await origin.answer(request.url);
        if (request.headers.get("If-None-Match") !== answer.headers.get("ETag")) return answer;
        conditional++;
        return new Response(null, { status: 304, headers: answer.headers });
      },
    });
    await collect(pagesOf(client));

    // Walk X begins first and waits on page 2; Y begins after it and waits on
    // page 2 as well; X commits, then Y's 304 lands and Y commits.
    origin.holding.add(2);
    const x = collect(pagesOf(client));
    await until(() => origin.held.length === 1, "walk X's page 2 requested");
    origin.holding.add(2);
    const y = collect(pagesOf(client));
    await until(() => origin.held.length === 2, "walk Y's page 2 requested");
    origin.held[0]!.release();
    await x;
    origin.held[1]!.release();
    await y;

    expect(conditional).toBe(4);
    origin.failing.add(1);
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });
  });

  it("an entry removed during a held walk is not brought back by its commit", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    origin.holding.add(2);
    const client = onSdkStore(origin);

    const walk = collect(pagesOf(client));
    await until(() => origin.held.length === 1, "page 2 requested");
    // Page 1 is gone now: a single read of it answers 404, and the store removes it.
    origin.gone.add(1);
    await expect(client.projects.listPage()).rejects.toMatchObject({ code: "not_found" });
    origin.held[0]!.release();
    expect((await walk).emitted.at(-1)?.source).toBe("network");

    await expect(
      client.projects.listPage(undefined, { values: { [CACHE_POLICY]: "cache-only" } }),
    ).rejects.toMatchObject({ code: "cache_miss" });
    // Page 2, which nothing removed, was committed.
    await expect(
      client.projects.listPage({ continuation: `${API}/projects.json?page=2` }, { values: { [CACHE_POLICY]: "cache-only" } }),
    ).resolves.toMatchObject({ items: [{ id: 2 }] });
  });

  it("a 304 that lands after its entry was removed is not brought back by the walk's commit", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1]];
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async (input) => {
        const request = input as Request;
        const answer = await origin.answer(request.url);
        const matches = answer.ok && request.headers.get("If-None-Match") === answer.headers.get("ETag");
        return matches ? new Response(null, { status: 304, headers: answer.headers }) : answer;
      },
    });
    await collect(pagesOf(client));

    origin.holding.add(1);
    const walk = collect(pagesOf(client));
    await until(() => origin.held.length === 1, "page 1 requested");
    origin.gone.add(1);
    await expect(client.projects.listPage()).rejects.toMatchObject({ code: "not_found" });
    origin.held[0]!.release();
    expect((await walk).emitted.at(-1)?.source).toBe("network");

    await expect(
      client.projects.listPage(undefined, { values: { [CACHE_POLICY]: "cache-only" } }),
    ).rejects.toMatchObject({ code: "cache_miss" });
  });

  for (const removedFirst of [false, true]) {
    it(`a walk's 304 landing after a newer 200 of its page${removedFirst ? " and a 403 before it" : ""} is not held, so its commit keeps the newer page`, async () => {
      const origin = new ListOrigin();
      origin.pages = [[1], [2]];
      let forbidden = false;
      const client = createBasecampClient({
        accountId: "999",
        accessToken: "tok",
        baseUrl: API,
        enableRetry: false,
        enableCache: true,
        fetch: async (input) => {
          const request = input as Request;
          if (forbidden) return json({ error: "forbidden" }, {}, 403);
          const answer = await origin.answer(request.url);
          const matches = answer.ok && request.headers.get("If-None-Match") === answer.headers.get("ETag");
          return matches ? new Response(null, { status: 304, headers: { ETag: answer.headers.get("ETag")! } }) : answer;
        },
      });
      await collect(pagesOf(client));

      // Walk B's conditional GET of page 2 is out; the origin answers it 304
      // as of when it arrived.
      origin.holding.add(2);
      const walk = collect(pagesOf(client));
      await until(() => origin.held.length === 1, "walk B's page 2 requested");
      const page2 = { continuation: `${API}/projects.json?page=2` };
      if (removedFirst) {
        forbidden = true;
        await expect(client.projects.listPage(page2)).rejects.toMatchObject({ httpStatus: 403 });
        forbidden = false;
      }
      // Meanwhile a single read stores page 2 anew, untagged.
      origin.pages = [[1], [3]];
      await expect(client.projects.listPage(page2)).resolves.toMatchObject({ items: [{ id: 3 }] });
      origin.held[0]!.release();
      expect((await walk).emitted.at(-1)).toEqual({ source: "network", complete: true, ids: [[1], [2]] });

      // B's page 1 alone: page 2 is the newer read's, never B's stale copy.
      origin.failing.add(1);
      expect(await cacheEmission(client)).toEqual({ source: "cache", complete: false, ids: [[1]] });
      await expect(
        client.projects.listPage(page2, { values: { [CACHE_POLICY]: "cache-only" } }),
      ).resolves.toMatchObject({ items: [{ id: 3 }] });
    });
  }

  it("a walk's page answered 304 is retagged, though nothing else changed", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const validators: Array<string | null> = [];
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async (request) => {
        const r = request as Request;
        const answer = await origin.answer(r.url);
        validators.push(r.headers.get("If-None-Match"));
        return r.headers.get("If-None-Match") === answer.headers.get("ETag")
          ? new Response(null, { status: 304, headers: { ETag: answer.headers.get("ETag")! } })
          : answer;
      },
    });
    await collect(pagesOf(client));
    // Page 2 changes, and a single read of it stores it untagged: the cache pass stops at page 1.
    origin.pages = [[1], [3]];
    await client.projects.listPage({ continuation: `${API}/projects.json?page=2` });
    const second = await collect(pagesOf(client));
    expect(second.emitted.map((e) => [e.source, e.ids])).toEqual([
      ["cache", [[1]]],
      ["network", [[1], [3]]],
    ]);
    expect(validators.slice(-2)).toEqual(['"1"', '"3"']);
    // Walk B's two 304s retagged both entries: one walk again.
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [3]] });
  });
});

describe("a full list() is a page walk", () => {
  for (const kind of ["staging executor", "SDK store"] as const) {
    it(`${kind}: success primes a whole tagged cache emission; a failed list() keeps it`, async () => {
      const origin = new ListOrigin();
      origin.pages = [[1], [2]];
      const { client } = clientFor(kind, origin);

      expect((await client.projects.list()).map((p) => p.id)).toEqual([1, 2]);
      expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });

      origin.pages = [[10], [20]];
      origin.failing.add(2);
      await expect(client.projects.list()).rejects.toMatchObject({ httpStatus: 503 });
      expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });
    });
  }

  it("each page of a full list() carries the walk; a selected page, maxItems, cache-only list and single read carry none", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const seen: Array<{ method: string; page: number; walk: PageWalk | undefined; policy: unknown }> = [];
    const store = walkingStore((r) => {
      seen.push({
        method: r.method,
        page: pageNumber(r.url),
        walk: r.requestOptions.values?.[PAGE_WALK] as PageWalk | undefined,
        policy: r.requestOptions.values?.[CACHE_POLICY],
      });
      return r.method === "GET" ? origin.answer(r.url) : json(project(1));
    });
    const client = onExecutor(store.executor);

    await client.projects.list();
    const [first, second] = seen;
    expect(first!.walk?.page).toBe(1);
    expect(second!.walk).toEqual({ id: first!.walk!.id, page: 2, tag: `${first!.walk!.id}/2` });
    expect(first!.walk!.tag).toBe(`${first!.walk!.id}/1`);
    expect(first!.walk!.id).not.toContain("/");
    expect(store.calls).toEqual([`begin ${first!.walk!.id}`, `finish ${first!.walk!.id} true`]);

    // A walk value the caller sets is never carried: not on a single read, a write, or a list.
    const foreign = { id: "mine", page: 1, tag: "mine/1" };
    const reused = first!.walk!;
    seen.length = 0;
    store.calls.length = 0;
    await client.projects.list({ page: 1 }, { values: { [PAGE_WALK]: foreign } });
    await client.projects.list({ maxItems: 1 });
    await client.projects.get(1, { values: { [PAGE_WALK]: reused } });
    await client.projects.update(1, { name: "x" }, { values: { [PAGE_WALK]: reused } });
    expect(seen.map((s) => [s.method, s.walk])).toEqual([
      ["GET", undefined],
      ["GET", undefined],
      ["GET", undefined],
      ["PUT", undefined],
    ]);
    expect(store.calls).toEqual([]);

    // A cache-only list() is no walk: it reads stored pages unchecked.
    const cached = await client.projects.list(undefined, { values: { [CACHE_POLICY]: "cache-only", [PAGE_WALK]: foreign } });
    expect(cached.map((p) => p.id)).toEqual([1, 2]);
    expect(store.calls).toEqual([]);

    // The caller's own walk value on a full list() is replaced by the SDK's.
    seen.length = 0;
    await client.projects.list(undefined, { values: { [PAGE_WALK]: foreign } });
    expect(seen[0]!.walk?.id).not.toBe("mine");
  });

  it("a client with neither a store nor an executor walks nothing: its requests carry no walk", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const carried: unknown[] = [];
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      fetch: async (request) => {
        carried.push(requestOptionsFor(request as Request)?.values?.[PAGE_WALK]);
        return origin.answer((request as Request).url);
      },
    });
    await client.projects.list();
    await collect(pagesOf(client));
    expect(carried).toEqual([undefined, undefined, undefined, undefined]);
  });

  it("observePages' cache pass carries no walk, and its network pass carries one per page", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const seen: Array<[unknown, string | undefined]> = [];
    const store = walkingStore((r) => origin.answer(r.url));
    const recording: RequestExecutor = Object.assign(
      (r: ExecutorRequest) => {
        seen.push([r.requestOptions.values?.[CACHE_POLICY], (r.requestOptions.values?.[PAGE_WALK] as PageWalk | undefined)?.tag]);
        return store.executor(r);
      },
      { beginWalk: store.executor.beginWalk!, finishWalk: store.executor.finishWalk! },
    );
    const client = onExecutor(recording);
    await collect(pagesOf(client, { values: { [PAGE_WALK]: { id: "mine", page: 1, tag: "mine/1" } } }));
    await collect(pagesOf(client));
    const walks = seen.filter(([policy]) => policy === "network-only").map(([, tag]) => tag);
    expect(walks).toHaveLength(4);
    expect(walks.every((tag) => tag !== undefined && !tag.startsWith("mine"))).toBe(true);
    expect(walks[0]!.endsWith("/1") && walks[1]!.endsWith("/2")).toBe(true);
    expect(seen.filter(([policy]) => policy === "cache-only").every(([, tag]) => tag === undefined)).toBe(true);
  });
});

describe("the cache pass reads walk tags per page read", () => {
  it("a read that answers with two GETs counts as no tag, so the emission is page 1 alone", async () => {
    // An executor that delegates each cache-only read to a second client of its own:
    // two GET answers recorded by the outer read would make its tag ambiguous.
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const store = walkingStore((r) => origin.answer(r.url));
    const client = onExecutor(store.executor);
    await collect(pagesOf(client));
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });

    // A read that makes two calls per page through the client: the second answer's tag must not count.
    const doubled = client.observePages(async (continuation, o) => {
      await client.projects.listPage({ continuation }, o);
      return client.projects.listPage({ continuation }, o);
    });
    const { emitted } = await collect(doubled);
    expect(emitted[0]).toEqual({ source: "cache", complete: false, ids: [[1]] });
  });

  it("notModified is false when the cache emission held fewer pages than the network walk", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const executor: RequestExecutor = async (r) => {
      const answer = await origin.answer(r.url);
      return r.requestOptions.values?.[CACHE_POLICY] === "cache-only" ? answer : markNotModified(answer);
    };
    const seen: Array<[string, number, boolean]> = [];
    for await (const e of pagesOf(onExecutor(executor))) seen.push([e.source, e.pages.length, e.notModified]);
    expect(seen).toEqual([["cache", 1, false], ["network", 2, false]]);
  });
});

describe("observePages' cache pass, read by read", () => {
  it("an untagged page 1 is emitted alone, and page 2 is never read from the cache", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const store = walkingStore((r) => origin.answer(r.url), { tags: false, stages: false });
    const cacheOnly: string[] = [];
    const counting: RequestExecutor = (r) => {
      if (r.requestOptions.values?.[CACHE_POLICY] === "cache-only") cacheOnly.push(r.url);
      return store.executor(r);
    };
    const client = onExecutor(counting);
    await collect(pagesOf(client));
    cacheOnly.length = 0;
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: false, ids: [[1]] });
    expect(cacheOnly).toEqual([`${API}/projects.json`]);
  });

  it("an executor answering a cache-only read through another SDK client keeps its own tag: the inner client's answers are not counted", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const inner = walkingStore((r) => origin.answer(r.url));
    const innerClient = onExecutor(inner.executor);
    await collect(pagesOf(innerClient));
    // The outer executor reads each cache-only page through the inner client,
    // with the options it was handed, and answers with a tag of its own.
    const outer: RequestExecutor = async (r) => {
      if (r.requestOptions.values?.[CACHE_POLICY] !== "cache-only") return origin.answer(r.url);
      const n = pageNumber(r.url);
      const page = await innerClient.projects.listPage({ continuation: n > 1 ? r.url : undefined }, r.requestOptions);
      const link: Record<string, string> = page.next ? { Link: `<${page.next}>; rel="next"` } : {};
      return markWalkTag(json(page.items, link), `outer/${n}`);
    };
    expect(await cacheEmission(onExecutor(outer))).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });
  });

  it("snapshots the caller's options when called: later changes reach neither pass, and refused options fail the first step", async () => {
    const MINE = Symbol("mine");
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const seen: Array<[unknown, string | null]> = [];
    const client = onExecutor(async (r) => {
      seen.push([r.requestOptions.values?.[MINE], r.headers.get("X-Probe")]);
      return r.requestOptions.values?.[CACHE_POLICY] === "cache-only" ? Promise.reject(new CacheMissError()) : origin.answer(r.url);
    });
    const values: Record<symbol, unknown> = { [MINE]: "before" };
    const headers: Record<string, string> = { "X-Probe": "before" };
    const stream = pagesOf(client, { values, headers });
    values[MINE] = "after";
    headers["X-Probe"] = "after";
    await collect(stream);
    expect(seen).toEqual([["before", "before"], ["before", "before"], ["before", "before"]]);

    seen.length = 0;
    const refused = await collect(pagesOf(client, { headers: { Authorization: "Bearer x" } }));
    expect(refused.emitted).toEqual([]);
    expect(refused.error).toMatchObject({ code: "usage" });
    expect(seen).toEqual([]);
  });
});

describe("the SDK store's tags outside a walk", () => {
  const revalidating = (origin: ListOrigin, extra: () => Record<string, string>) =>
    createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async (request) => {
        const r = request as Request;
        const answer = await origin.answer(r.url);
        return r.headers.get("If-None-Match") === answer.headers.get("ETag")
          ? new Response(null, { status: 304, headers: { ETag: answer.headers.get("ETag")!, ...extra() } })
          : answer;
      },
    });

  it("a single read's 304 that changes nothing keeps the walk's tag", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    const client = revalidating(origin, () => ({}));
    await collect(pagesOf(client));
    await client.projects.listPage();
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: true, ids: [[1], [2]] });
  });

  it("a single read's 304 that changes X-Total-Count stores the entry back untagged", async () => {
    const origin = new ListOrigin();
    origin.pages = [[1], [2]];
    let total: Record<string, string> = {};
    const client = revalidating(origin, () => total);
    await collect(pagesOf(client));
    total = { "X-Total-Count": "7" };
    await client.projects.listPage();
    expect(await cacheEmission(client)).toEqual({ source: "cache", complete: false, ids: [[1]] });
  });
});
