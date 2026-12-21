/**
 * Read-your-writes tokens (SPEC §13 "Read-Your-Writes Tokens"): the jar's
 * rules, driven through a client over a fake transport, and the jar itself
 * under an injected clock.
 */
import { describe, it, expect } from "vitest";
import {
  BasecampError,
  CACHE_POLICY,
  FRESHNESS_MODE,
  NotConfirmedError,
  createBasecampClient,
  type ExecutorRequest,
} from "../src/index.js";
import { requestCallInit } from "../src/request-options.js";
import {
  FRESH_AFTER_MAX_HEADER_BYTES,
  FRESH_AFTER_TTL_MS,
  TokenJar,
} from "../src/fresh-after.js";

const BASE = "https://3.basecampapi.com/999";
const PROJECT = { id: 1, name: "P" };

type Reply = { status?: number; headers?: Record<string, string>; body?: unknown };

/** A transport that answers from a queue and records what it was sent. */
function fakeServer(replies: Reply[]) {
  const sent: Request[] = [];
  const fetch = async (request: Request): Promise<Response> => {
    sent.push(request);
    const reply = replies.shift() ?? {};
    const status = reply.status ?? 200;
    const body = status === 204 || status === 304 ? null : JSON.stringify(reply.body ?? PROJECT);
    return new Response(body, {
      status,
      headers: { "Content-Type": "application/json", ...reply.headers },
    });
  };
  return { fetch, sent };
}

function clientOver(replies: Reply[], extra: { enableCache?: boolean } = {}) {
  const server = fakeServer(replies);
  const client = createBasecampClient({
    accountId: "999",
    accessToken: "tok",
    baseUrl: BASE,
    enableRetry: false,
    fetch: server.fetch,
    ...extra,
  });
  return { client, sent: server.sent };
}

const update = (client: ReturnType<typeof clientOver>["client"]) => client.projects.update(1, { name: "P" });

describe("the jar (an injected monotonic clock)", () => {
  it("drops a token 15 s after it arrived", () => {
    let now = 1_000;
    const jar = new TokenJar(() => now);
    jar.absorb("v1.a");
    now += FRESH_AFTER_TTL_MS - 1;
    expect(jar.tokens()).toEqual(["v1.a"]);
    now += 1;
    expect(jar.tokens()).toEqual([]);
    expect(jar.outgoing()).toBeUndefined();
  });

  it("holds at most four tokens, dropping the oldest", () => {
    const jar = new TokenJar(() => 0);
    for (const t of ["a", "b", "c", "d", "e"]) jar.absorb(t);
    expect(jar.tokens()).toEqual(["b", "c", "d", "e"]);
  });

  it("sends at most 2,048 bytes, leaving the oldest tokens off", () => {
    const jar = new TokenJar(() => 0);
    const tokens = ["a", "b", "c", "d"].map((c) => c.repeat(512));
    for (const t of tokens) jar.absorb(t);
    const outgoing = jar.outgoing()!;
    // Four 512-byte tokens joined by ", " are 2,054 bytes: the oldest goes.
    expect(outgoing).toBe(tokens.slice(1).join(", "));
    expect(outgoing.length).toBeLessThanOrEqual(FRESH_AFTER_MAX_HEADER_BYTES);
    // The jar keeps all four; only the header leaves one off.
    expect(jar.tokens()).toEqual(tokens);
  });

  it("a newer token replaces no older one", () => {
    const jar = new TokenJar(() => 0);
    jar.absorb("old");
    jar.absorb("meanwhile");
    jar.capture("mine");
    expect(jar.tokens()).toEqual(["old", "meanwhile", "mine"]);
  });

  it("an equal token is replaced, not repeated", () => {
    const jar = new TokenJar(() => 0);
    jar.absorb("a");
    jar.absorb("b");
    jar.absorb("a");
    expect(jar.tokens()).toEqual(["b", "a"]);
  });
});

describe("client.freshAfter", () => {
  it("absorbs, lists and clears tokens, and the next read carries them", async () => {
    const { client, sent } = clientOver([{}, {}]);
    expect(client.freshAfter.tokens()).toEqual([]);
    client.freshAfter.absorb("v1.from-elsewhere");
    client.freshAfter.absorb("v1.second");
    expect(client.freshAfter.tokens()).toEqual(["v1.from-elsewhere", "v1.second"]);
    await client.projects.get(1);
    expect(sent[0]!.headers.get("Fresh-After")).toBe("v1.from-elsewhere, v1.second");
    expect(sent[0]!.headers.get("Cache-Control")).toBe("no-cache");
    client.freshAfter.clear();
    expect(client.freshAfter.tokens()).toEqual([]);
    await client.projects.get(1);
    expect(sent[1]!.headers.has("Fresh-After")).toBe(false);
    expect(sent[1]!.headers.has("Cache-Control")).toBe(false);
  });

  it("refuses a value outside the token grammar as usage", () => {
    const { client } = clientOver([]);
    for (const bad of ["", "a b", "v1.a, v1.b", "x".repeat(513), "toké", "a;b"]) {
      let error: unknown;
      try {
        client.freshAfter.absorb(bad);
      } catch (e) {
        error = e;
      }
      expect(error, JSON.stringify(bad)).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("usage");
    }
    expect(client.freshAfter.tokens()).toEqual([]);
    client.freshAfter.absorb("x".repeat(512));
    expect(client.freshAfter.tokens()).toHaveLength(1);
  });
});

describe("capture and attach through a client", () => {
  it("two overlapping writes answered in reverse order keep both tokens", async () => {
    const sent: Request[] = [];
    const release: Array<() => void> = [];
    const answers = ["v1.first", "v1.second"];
    const fetch = (request: Request): Promise<Response> => {
      sent.push(request);
      if (request.method === "GET") return Promise.resolve(Response.json(PROJECT));
      const token = answers[sent.length - 1]!;
      return new Promise((resolve) => {
        release.push(() => resolve(Response.json(PROJECT, { headers: { "Fresh-After": token } })));
      });
    };
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, enableRetry: false, fetch });
    const first = update(client);
    const second = update(client);
    await waitFor(() => release.length === 2);
    release[1]!();
    await second;
    release[0]!();
    await first;
    expect(client.freshAfter.tokens()).toEqual(["v1.second", "v1.first"]);
    await client.projects.get(1);
    expect(sent[2]!.headers.get("Fresh-After")).toBe("v1.second, v1.first");
  });

  it("a write never carries a token, and a token rides before the caller's headers", async () => {
    const { client, sent } = clientOver([{ headers: { "Fresh-After": "v1.a" } }, {}, {}]);
    await update(client);
    await update(client);
    expect(sent[1]!.headers.has("Fresh-After")).toBe(false);
    await client.projects.get(1, { headers: { "Cache-Control": "max-age=0" } });
    expect(sent[2]!.headers.get("Fresh-After")).toBe("v1.a");
    // The caller's Cache-Control replaces the SDK's no-cache.
    expect(sent[2]!.headers.get("Cache-Control")).toBe("max-age=0");
  });

  it("a caller's own Fresh-After replaces the jar's", async () => {
    const { client, sent } = clientOver([{ headers: { "Fresh-After": "v1.a" } }, {}]);
    await update(client);
    await client.projects.get(1, { headers: { "Fresh-After": "v1.mine" } });
    expect(sent[1]!.headers.get("Fresh-After")).toBe("v1.mine");
  });

  it("a cache-only read sends no token and captures none", async () => {
    const { client, sent } = clientOver([
      { headers: { "Fresh-After": "v1.a" } },
      { headers: { "Fresh-After": "v1.from-cache-only" } },
    ]);
    await update(client);
    await client.projects.get(1, { values: { [CACHE_POLICY]: "cache-only" } });
    expect(sent[1]!.headers.has("Fresh-After")).toBe(false);
    expect(sent[1]!.headers.get("Cache-Control")).toBe("only-if-cached");
    expect(client.freshAfter.tokens()).toEqual(["v1.a"]);
  });

  it("under an executor, a cache-only read's token is never captured", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      return Response.json(PROJECT, { headers: { "Fresh-After": request.method === "PUT" ? "v1.write" : "v1.stored" } });
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await update(client);
    await client.projects.get(1, { values: { [CACHE_POLICY]: "cache-only" } });
    expect(seen[1]!.headers.has("Fresh-After")).toBe(false);
    expect(client.freshAfter.tokens()).toEqual(["v1.write"]);
    // A networked read under the executor carries the token, and its answer's is captured.
    await client.projects.get(1);
    expect(seen[2]!.headers.get("Fresh-After")).toBe("v1.write");
    // A newer token replaces no older one: both are kept.
    expect(client.freshAfter.tokens()).toEqual(["v1.write", "v1.stored"]);
  });

  it("a caller's own only-if-cached makes the read cache-only: no token, no no-cache, nothing captured", async () => {
    const { client, sent } = clientOver([
      { headers: { "Fresh-After": "v1.a" } },
      { headers: { "Fresh-After": "v1.from-cache-only" } },
    ]);
    await update(client);
    // Any case of the name, and the directive among others in any case.
    await client.projects.get(1, { headers: { "cache-control": "max-age=0, Only-If-Cached" } });
    expect(sent[1]!.headers.has("Fresh-After")).toBe(false);
    expect(sent[1]!.headers.get("Cache-Control")).toBe("max-age=0, Only-If-Cached");
    expect(client.freshAfter.tokens()).toEqual(["v1.a"]);
  });

  it("under an executor, a caller's own only-if-cached sends no token and captures none", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      return Response.json(PROJECT, { headers: { "Fresh-After": request.method === "PUT" ? "v1.write" : "v1.stored" } });
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await update(client);
    await client.projects.get(1, { headers: { "CACHE-CONTROL": "only-if-cached" } });
    expect(seen[1]!.headers.has("Fresh-After")).toBe(false);
    expect(seen[1]!.headers.get("Cache-Control")).toBe("only-if-cached");
    expect(client.freshAfter.tokens()).toEqual(["v1.write"]);
  });

  it("the store keeps its validator and key with a token on the read", async () => {
    const { client, sent } = clientOver(
      [
        { headers: { ETag: '"e1"' } },
        { headers: { "Fresh-After": "v1.a" } },
        { status: 304, headers: { ETag: '"e1"', Freshness: "fresh" } },
      ],
      { enableCache: true },
    );
    await client.projects.get(1);
    await update(client);
    const project = await client.projects.get(1);
    expect(sent[2]!.headers.get("Fresh-After")).toBe("v1.a");
    expect(sent[2]!.headers.get("If-None-Match")).toBe('"e1"');
    expect(project.name).toBe("P");
  });

  it("the store revalidates and stores a read carrying a token, and keeps no freshness claim (SPEC §17 step 4)", async () => {
    const { client, sent } = clientOver(
      [
        { headers: { ETag: '"e1"' }, body: { id: 1, name: "one" } },
        { headers: { "Fresh-After": "v1.write" } },
        { headers: { ETag: '"e2"', Freshness: "fresh", "Fresh-After": "v1.read" }, body: { id: 1, name: "two" } },
        { status: 304, headers: { ETag: '"e2"' } },
      ],
      { enableCache: true },
    );
    await client.projects.get(1);
    await update(client);
    expect((await client.projects.get(1)).name).toBe("two");
    expect(sent[2]!.headers.get("Fresh-After")).toBe("v1.write");
    expect(sent[2]!.headers.get("If-None-Match")).toBe('"e1"');
    // The cache-only answer is the read's 200, with neither claim.
    const cached = await client.GET("/projects/{projectId}.json", {
      params: { path: { projectId: 1 } },
      ...requestCallInit({ values: { [CACHE_POLICY]: "cache-only" } }),
    });
    expect(sent).toHaveLength(3);
    expect((cached.data as { name: string }).name).toBe("two");
    expect(cached.response.headers.has("Freshness")).toBe(false);
    expect(cached.response.headers.has("Fresh-After")).toBe(false);
    // A bare 304 is answered from the entry with no claim of the stored 200's.
    const revalidated = await client.GET("/projects/{projectId}.json", { params: { path: { projectId: 1 } } });
    expect(sent[3]!.headers.get("If-None-Match")).toBe('"e2"');
    expect((revalidated.data as { name: string }).name).toBe("two");
    expect(revalidated.response.headers.has("Freshness")).toBe(false);
    expect(revalidated.response.headers.has("Fresh-After")).toBe(false);
  });

  it("a stale 304 answers from the entry and stores nothing back", async () => {
    const { client, sent } = clientOver(
      [
        { headers: { ETag: '"e1"' } },
        { status: 304, headers: { ETag: '"e2"', Freshness: "stale" } },
        { status: 304, headers: { ETag: '"e1"' } },
      ],
      { enableCache: true },
    );
    await client.projects.get(1);
    expect((await client.projects.get(1)).name).toBe("P");
    await client.projects.get(1);
    // The stale 304's new ETag was not stored back.
    expect(sent[2]!.headers.get("If-None-Match")).toBe('"e1"');
  });
});

describe("the require mode", () => {
  const require = { values: { [FRESHNESS_MODE]: "require" } };

  it("fails a walk on its first page that is not fresh, and reads no further", async () => {
    const next = (page: number) => ({ Link: `<${BASE}/projects.json?page=${page}>; rel="next"` });
    const { client, sent } = clientOver([
      { headers: { Freshness: "fresh", ...next(2) }, body: [PROJECT] },
      { headers: { Freshness: "stale", ...next(3) }, body: [PROJECT] },
      { headers: { Freshness: "fresh" }, body: [PROJECT] },
    ]);
    const error = await client.projects.list(undefined, require).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(NotConfirmedError);
    expect((error as NotConfirmedError).freshness).toBe("stale");
    expect((error as NotConfirmedError).httpStatus).toBe(200);
    expect(sent).toHaveLength(2);
  });

  it("fails a walk's first page that is not fresh before any other page", async () => {
    const { client, sent } = clientOver([
      { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` }, body: [PROJECT] },
    ]);
    const error = await client.projects.list(undefined, require).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(NotConfirmedError);
    expect((error as NotConfirmedError).freshness).toBe("unknown");
    expect(sent).toHaveLength(1);
  });

  it("a store-resolved 304 is judged by the 304's Freshness", async () => {
    const { client } = clientOver(
      [{ headers: { ETag: '"e1"' } }, { status: 304, headers: { ETag: '"e1"', Freshness: "fresh" } }],
      { enableCache: true },
    );
    await client.projects.get(1);
    await expect(client.projects.get(1, require)).resolves.toMatchObject({ name: "P" });
  });

  it("a cache-only read always fails, even when the store answers", async () => {
    const { client } = clientOver([{ headers: { ETag: '"e1"', Freshness: "fresh" } }], { enableCache: true });
    await client.projects.get(1);
    const error = await client.projects
      .get(1, { values: { [FRESHNESS_MODE]: "require", [CACHE_POLICY]: "cache-only" } })
      .catch((e: unknown) => e);
    expect(error).toBeInstanceOf(NotConfirmedError);
    expect((error as NotConfirmedError).freshness).toBe("unknown");
  });

  it("an unrecognised mode is automatic, and omit sends no token", async () => {
    const { client, sent } = clientOver([{ headers: { "Fresh-After": "v1.a" } }, {}, {}]);
    await update(client);
    await expect(client.projects.get(1, { values: { [FRESHNESS_MODE]: "REQUIRE" } })).resolves.toBeDefined();
    expect(sent[1]!.headers.get("Fresh-After")).toBe("v1.a");
    await client.projects.get(1, { values: { [FRESHNESS_MODE]: "omit" } });
    expect(sent[2]!.headers.has("Fresh-After")).toBe(false);
  });

  it("is never applied to a write", async () => {
    const { client } = clientOver([{}]);
    await expect(client.projects.update(1, { name: "P" }, require)).resolves.toBeDefined();
  });
});

async function waitFor(condition: () => boolean): Promise<void> {
  for (let i = 0; i < 100 && !condition(); i++) await new Promise((resolve) => setImmediate(resolve));
  expect(condition()).toBe(true);
}

describe("require and the request hooks", () => {
  it("a read that fails not confirmed still ends its request, on the SDK's stack and under an executor", async () => {
    for (const viaExecutor of [false, true]) {
      const starts: number[] = [];
      const ends: number[] = [];
      const hooks = {
        onRequestStart: () => void starts.push(1),
        onRequestEnd: (_info: unknown, result: { statusCode: number }) => void ends.push(result.statusCode),
      };
      const answer = () => Response.json(PROJECT);
      const client = viaExecutor
        ? createBasecampClient({ accountId: "999", baseUrl: BASE, hooks, executor: async () => answer() })
        : createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, hooks, fetch: async () => answer() });
      const error = await client.projects.get(1, { values: { [FRESHNESS_MODE]: "require" } }).catch((e: unknown) => e);
      expect(error, String(viaExecutor)).toBeInstanceOf(NotConfirmedError);
      expect(starts, String(viaExecutor)).toHaveLength(1);
      expect(ends, String(viaExecutor)).toEqual([200]);
    }
  });
});

describe("only the API origin is read", () => {
  it("a read redirected off the origin carries no token there, and its answer is neither captured nor judged", async () => {
    const { http, HttpResponse } = await import("msw");
    const { server } = await import("./setup.js");
    const FOREIGN = "https://storage.example.com";
    const seen: Array<{ url: string; freshAfter: string | null }> = [];
    server.use(
      http.get(`${BASE}/projects/1.json`, ({ request }) => {
        seen.push({ url: request.url, freshAfter: request.headers.get("Fresh-After") });
        return new HttpResponse(null, { status: 302, headers: { Location: `${FOREIGN}/projects/1.json` } });
      }),
      http.get(`${FOREIGN}/projects/1.json`, ({ request }) => {
        seen.push({ url: request.url, freshAfter: request.headers.get("Fresh-After") });
        return HttpResponse.json(PROJECT, { headers: { "Fresh-After": "v1.foreign" } });
      }),
    );
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, enableRetry: false });
    client.freshAfter.absorb("v1.mine");
    await client.projects.get(1);
    expect(seen.map((s) => s.freshAfter)).toEqual(["v1.mine", null]);
    // The foreign token is not kept.
    expect(client.freshAfter.tokens()).toEqual(["v1.mine"]);
  });

  it("under an executor, an answer from another origin is not captured", async () => {
    const executor = async () => {
      const response = Response.json(PROJECT, { headers: { "Fresh-After": "v1.foreign" } });
      Object.defineProperty(response, "url", { value: "https://elsewhere.example.com/x.json" });
      return response;
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await client.projects.get(1);
    expect(client.freshAfter.tokens()).toEqual([]);
  });
});

describe("require off the API origin", () => {
  it("a read redirected elsewhere that says fresh fails not confirmed, as unknown", async () => {
    const { http, HttpResponse } = await import("msw");
    const { server } = await import("./setup.js");
    const FOREIGN = "https://storage.example.com";
    server.use(
      http.get(`${BASE}/projects/1.json`, () =>
        new HttpResponse(null, { status: 302, headers: { Location: `${FOREIGN}/projects/1.json` } })),
      http.get(`${FOREIGN}/projects/1.json`, () => HttpResponse.json(PROJECT, { headers: { Freshness: "fresh" } })),
    );
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, enableRetry: false });
    const error = await client.projects.get(1, { values: { [FRESHNESS_MODE]: "require" } }).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(NotConfirmedError);
    expect((error as NotConfirmedError).freshness).toBe("unknown");
  });

  it("under an executor, an answer from another origin that says fresh fails as unknown", async () => {
    const executor = async () => {
      const response = Response.json(PROJECT, { headers: { Freshness: "fresh" } });
      Object.defineProperty(response, "url", { value: "https://elsewhere.example.com/x.json" });
      return response;
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    const error = await client.projects.get(1, { values: { [FRESHNESS_MODE]: "require" } }).catch((e: unknown) => e);
    expect((error as NotConfirmedError).freshness).toBe("unknown");
    // On the origin, the same answer passes.
    const onOrigin = createBasecampClient({
      accountId: "999", baseUrl: BASE, executor: async () => Response.json(PROJECT, { headers: { Freshness: "fresh" } }),
    });
    await expect(onOrigin.projects.get(1, { values: { [FRESHNESS_MODE]: "require" } })).resolves.toMatchObject({ name: "P" });
  });
});
