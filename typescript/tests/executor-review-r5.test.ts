/**
 * Round-5 review of the executor seam: an executor's final status, the merge
 * read and the ETag store, download hop 1 under a wrapped default executor, a
 * 304 after a cross-origin hop, and four smaller findings.
 */
import { describe, it, expect } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import {
  BasecampError,
  CACHE_POLICY,
  createBasecampClient,
  defaultExecutor,
  type BasecampHooks,
  type RequestExecutor,
} from "../src/index.js";

const BASE = "https://3.basecampapi.com/999";
const STORAGE = "https://storage.example";
const project = { id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" };
const todo = (content: string) => ({
  id: 1, content, description: "<p>d</p>", completed: false, due_on: "2024-03-01",
  assignees: [], completion_subscribers: [], created_at: "2024-01-15T10:00:00Z", updated_at: "2024-01-15T10:00:00Z",
});

function json(body: unknown, init: { status?: number; headers?: Record<string, string> } = {}): Response {
  return new Response(JSON.stringify(body), { status: init.status ?? 200, headers: { "Content-Type": "application/json", ...init.headers } });
}

/** A Response reporting `status`, which the platform constructor refuses outside 200-599. */
function withStatus(status: number): Response {
  const response = json(project);
  Object.defineProperty(response, "status", { value: status });
  Object.defineProperty(response, "ok", { value: status >= 200 && status < 300 });
  return response;
}

function counting() {
  const counts = { opStart: 0, opEnd: 0, reqStart: 0, reqEnd: 0 };
  const hooks: BasecampHooks = {
    onOperationStart: () => { counts.opStart++; },
    onOperationEnd: () => { counts.opEnd++; },
    onRequestStart: () => { counts.reqStart++; },
    onRequestEnd: () => { counts.reqEnd++; },
  };
  return { hooks, counts };
}

const settle = (p: Promise<unknown>) => p.then((v) => ({ ok: true as const, v }), (e: unknown) => ({ ok: false as const, e }));

describe("S: an executor's status is a final one, 200 to 599 (SPEC §13)", () => {
  for (const status of [100, 103, 199, 600]) {
    it(`${status} is refused with usage naming it, before mapping, hooks paired`, async () => {
      const { hooks, counts } = counting();
      const c = createBasecampClient({ accountId: "999", baseUrl: BASE, hooks, executor: async () => withStatus(status) });
      const r = await settle(c.projects.get(1));
      expect(r.ok).toBe(false);
      const e = (r as { e: BasecampError }).e;
      expect(e).toBeInstanceOf(BasecampError);
      expect(e.code).toBe("usage");
      expect(e.message).toContain(String(status));
      expect(counts).toEqual({ opStart: 1, opEnd: 1, reqStart: 1, reqEnd: 1 });
    });

    it(`${status} on a download's hop 1 is refused with usage, hooks paired`, async () => {
      const { hooks, counts } = counting();
      const c = createBasecampClient({ accountId: "999", baseUrl: BASE, hooks, executor: async () => withStatus(status) });
      const r = await settle(c.downloadURL(`${BASE}/blobs/abc/download/f.png`));
      expect((r as { e: BasecampError }).e?.code).toBe("usage");
      expect(counts).toEqual({ opStart: 1, opEnd: 1, reqStart: 1, reqEnd: 1 });
    });
  }

  it("200 and 599 are accepted: 200 decodes, 599 maps as §6 does", async () => {
    let status = 200;
    const c = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: async () => withStatus(status) });
    expect((await c.projects.get(1)).id).toBe(1);
    status = 599;
    const r = await settle(c.projects.get(1));
    expect((r as { e: BasecampError }).e.code).toBe("api_error");
    expect((r as { e: BasecampError }).e.httpStatus).toBe(599);
  });
});

describe("2: an edit's read revalidates through the SDK's ETag store (SPEC §18.7)", () => {
  function origin() {
    let current = todo("first");
    let etag = '"v1"';
    const gets: Array<string | null> = [];
    const fetch = async (request: Request): Promise<Response> => {
      let response: Response;
      if (request.method === "GET") {
        gets.push(request.headers.get("If-None-Match"));
        response = request.headers.get("If-None-Match") === etag
          ? new Response(null, { status: 304, headers: { ETag: etag } })
          : json(current, { headers: { ETag: etag } });
      } else {
        current = { ...current, ...(JSON.parse(await request.text()) as object) };
        etag = '"v3"';
        response = json(current);
      }
      Object.defineProperty(response, "url", { value: request.url });
      return response;
    };
    return { fetch, gets, change: (content: string) => { current = todo(content); etag = '"v2"'; } };
  }

  it("the read sends the store's validator, and the store keeps the fresh answer", async () => {
    const o = origin();
    const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: o.fetch, enableCache: true });
    await c.todos.get(1);
    o.change("changed elsewhere");
    await c.todos.edit(1, (t) => { t.description = "<p>mine</p>"; });
    expect(o.gets).toEqual([null, '"v1"']);
    // The store now holds v2: the next read revalidates with it.
    await c.todos.get(1);
    expect(o.gets[2]).toBe('"v2"');
  });

  it("a caller header on the composite still makes the store step aside", async () => {
    const o = origin();
    const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: o.fetch, enableCache: true });
    await c.todos.get(1);
    await c.todos.edit(1, (t) => { t.description = "<p>mine</p>"; }, { headers: { "X-Tag": "t" } });
    expect(o.gets).toEqual([null, null]);
  });
});

describe("4a: download hop 1 is never followed, even through a wrapped default executor", () => {
  it("the wrapper sees the 302, and hop 2 alone reaches the storage host", async () => {
    let storageHits = 0;
    server.use(
      http.get(`${BASE}/blobs/abc/download/f.png`, () => new HttpResponse(null, { status: 302, headers: { Location: `${STORAGE}/f.png?sig=s` } })),
      http.get(`${STORAGE}/f.png`, () => { storageHits++; return new HttpResponse(new Uint8Array([1, 2]), { status: 200 }); }),
    );
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: BASE, enableRetry: false });
    const statuses: number[] = [];
    const wrapper: RequestExecutor = async (r) => { const response = await sdk(r); statuses.push(response.status); return response; };
    const c = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: wrapper });
    const result = await c.downloadURL(`${BASE}/blobs/abc/download/f.png`);
    expect(new Uint8Array(await new Response(result.body).arrayBuffer())).toEqual(new Uint8Array([1, 2]));
    expect(statuses).toEqual([302]);
    expect(storageHits).toBe(1);
  });
});

describe("4b: a 304 after a cross-origin hop is not answered from the first hop's entry", () => {
  it("is api_error 304", async () => {
    let n = 0;
    server.use(
      http.get(`${BASE}/projects/1.json`, () => (++n === 1
        ? HttpResponse.json(project, { headers: { ETag: '"a"' } })
        : new HttpResponse(null, { status: 302, headers: { Location: `${STORAGE}/p.json` } }))),
      http.get(`${STORAGE}/p.json`, () => new HttpResponse(null, { status: 304 })),
    );
    const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, enableCache: true, enableRetry: false });
    await c.projects.get(1);
    const r = await settle(c.projects.get(1));
    expect(r.ok).toBe(false);
    expect((r as { e: BasecampError }).e.code).toBe("api_error");
    expect((r as { e: BasecampError }).e.httpStatus).toBe(304);
  });
});

describe("4c: smaller findings", () => {
  it("a raw 302 from an app executor does not echo its body's signed Location in the error", async () => {
    const signed = `${STORAGE}/secret-path?X-Amz-Signature=s1gn`;
    const c = createBasecampClient({
      accountId: "999", baseUrl: BASE,
      executor: async () => json({ error: `moved to ${signed}` }, { status: 302, headers: { Location: signed } }),
    });
    const r = await settle(c.projects.get(1));
    const e = (r as { e: BasecampError }).e;
    expect(e).toBeInstanceOf(BasecampError);
    expect(e.httpStatus).toBe(302);
    expect(e.message).not.toContain("s1gn");
    expect(e.message).not.toContain("secret-path");
  });

  it("a cache-only read the store would answer still honours an already-aborted signal", async () => {
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: BASE, enableCache: true,
      fetch: async (r) => { const response = json(project, { headers: { ETag: '"a"' } }); Object.defineProperty(response, "url", { value: r.url }); return response; },
    });
    await c.projects.get(1);
    const controller = new AbortController();
    controller.abort();
    const r = await settle(c.projects.get(1, { signal: controller.signal, values: { [CACHE_POLICY]: "cache-only" } }));
    expect(r.ok).toBe(false);
    expect((r as { e: Error }).e.name).toBe("AbortError");
  });

  it("a download cancelled during hop 1's retry backoff ends attempt 1 once", async () => {
    server.use(http.get(`${BASE}/blobs/abc/download/f.png`, () => new HttpResponse(null, { status: 503, headers: { "Retry-After": "5" } })));
    const ends: number[] = [];
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: BASE,
      hooks: { onRequestEnd: (info) => { ends.push(info.attempt); } },
    });
    const controller = new AbortController();
    const call = settle(c.downloadURL(`${BASE}/blobs/abc/download/f.png`, { signal: controller.signal }));
    await new Promise((resolve) => setTimeout(resolve, 50));
    controller.abort();
    expect((await call).ok).toBe(false);
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(ends).toEqual([1]);
  });

  it("an unrecognised cache policy reaches an executor on a write as default", async () => {
    const seen: unknown[] = [];
    const c = createBasecampClient({
      accountId: "999", baseUrl: BASE,
      executor: async (r) => { seen.push(r.requestOptions.values?.[CACHE_POLICY]); return json(project, { status: 201 }); },
    });
    await c.projects.create({ name: "x" }, { values: { [CACHE_POLICY]: "bogus" } });
    expect(seen).toEqual(["default"]);
  });
});

describe("upload streams are demand-driven (highWaterMark 0)", () => {
  it("an executor that never reads the body never opens its source", async () => {
    let opened = 0;
    const source = () => { opened++; return new ReadableStream<Uint8Array>({ start(c) { c.enqueue(new Uint8Array([1])); c.close(); } }); };
    const c = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: async () => json({ attachable_sgid: "s" }) });
    await c.attachments.create({ source, length: 1 }, "image/png", "a.png");
    await new Promise((resolve) => setTimeout(resolve, 10));
    expect(opened).toBe(0);
  });

  it("a wrapped default executor opens the source once", async () => {
    let opened = 0;
    let received: number[] = [];
    server.use(http.post(`${BASE}/attachments.json`, async ({ request }) => {
      received = [...new Uint8Array(await request.arrayBuffer())];
      return HttpResponse.json({ attachable_sgid: "s" });
    }));
    const source = () => { opened++; return new ReadableStream<Uint8Array>({ start(c) { c.enqueue(new Uint8Array([1, 2])); c.close(); } }); };
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: BASE });
    const c = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: (r) => sdk(r) });
    await c.attachments.create({ source, length: 2 }, "image/png", "a.png");
    expect(received).toEqual([1, 2]);
    expect(opened).toBe(1);
  });
});

describe("download hop 1 carries §14's retry set, which a wrapped default executor obeys", () => {
  const HOP1 = `${BASE}/blobs/abc/download/f.png`;
  const wrapped = () => {
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: BASE });
    const policies: unknown[] = [];
    const executor: RequestExecutor = (r) => { policies.push(r.retryPolicy); return sdk(r); };
    return { client: createBasecampClient({ accountId: "999", baseUrl: BASE, executor }), policies };
  };

  it("an app executor sees retryOn {429, 502, 503, 504} on hop 1", async () => {
    const seen: number[][] = [];
    const c = createBasecampClient({
      accountId: "999", baseUrl: BASE,
      executor: async (r) => { seen.push([...(r.retryPolicy?.retryOn ?? [])]); return new Response(new Uint8Array([1]), { status: 200 }); },
    });
    await c.downloadURL(HOP1);
    expect(seen.map((s) => [...s].sort((a, b) => a - b))).toEqual([[429, 502, 503, 504]]);
  });

  it("a 500 on hop 1 is sent once, not retried", async () => {
    let hits = 0;
    server.use(http.get(HOP1, () => { hits++; return HttpResponse.json({ error: "boom" }, { status: 500 }); }));
    const r = await settle(wrapped().client.downloadURL(HOP1));
    expect(r.ok).toBe(false);
    expect(hits).toBe(1);
  });

  for (const status of [503, 502]) {
    it(`a ${status} then a 302 on hop 1 is retried, then the SDK fetches hop 2`, async () => {
      let hits = 0;
      let storageHits = 0;
      server.use(
        http.get(HOP1, () => (++hits === 1
          ? new HttpResponse(null, { status, headers: { "Retry-After": "1" } })
          : new HttpResponse(null, { status: 302, headers: { Location: `${STORAGE}/f.png?sig=s` } }))),
        http.get(`${STORAGE}/f.png`, () => { storageHits++; return new HttpResponse(new Uint8Array([4, 2]), { status: 200 }); }),
      );
      const result = await wrapped().client.downloadURL(HOP1);
      expect(new Uint8Array(await new Response(result.body).arrayBuffer())).toEqual(new Uint8Array([4, 2]));
      expect(hits).toBe(2);
      expect(storageHits).toBe(1);
    }, 10_000);
  }
});

describe("the default executor honours the whole retry policy it is handed (SPEC §13 \"No retry\")", () => {
  const busy = () => {
    let hits = 0;
    const fetch = async (r: Request) => {
      hits++;
      const response = json({ error: "busy" }, { status: 503, headers: { "Retry-After": "1" } });
      Object.defineProperty(response, "url", { value: r.url });
      return response;
    };
    return { fetch, hits: () => hits };
  };

  it("a wrapper that caps maxAttempts at 1: a GET answered 503 is sent once", async () => {
    const o = busy();
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: BASE, fetch: o.fetch });
    const c = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: (r) => sdk({ ...r, retryPolicy: { ...r.retryPolicy, maxAttempts: 1 } }) });
    expect((await settle(c.projects.get(1))).ok).toBe(false);
    expect(o.hits()).toBe(1);
  });

  it("a wrapper that narrows retryOn to {429}: a GET answered 503 is sent once", async () => {
    const o = busy();
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: BASE, fetch: o.fetch });
    const c = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: (r) => sdk({ ...r, retryPolicy: { ...r.retryPolicy, retryOn: [429] } }) });
    expect((await settle(c.projects.get(1))).ok).toBe(false);
    expect(o.hits()).toBe(1);
  });

  it("a wrapper's base delay and backoff are honoured", async () => {
    let hits = 0;
    const fetch = async (r: Request) => {
      hits++;
      const response = hits === 1 ? json({ error: "busy" }, { status: 503 }) : json(project);
      Object.defineProperty(response, "url", { value: r.url });
      return response;
    };
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: BASE, fetch });
    const c = createBasecampClient({
      accountId: "999", baseUrl: BASE,
      executor: (r) => sdk({ ...r, retryPolicy: { ...r.retryPolicy, baseDelayMs: 1, backoff: "constant" } }),
    });
    const started = performance.now();
    expect((await c.projects.get(1)).id).toBe(1);
    expect(hits).toBe(2);
    // The declared policy's 1 s base delay would take at least ~1 s here.
    expect(performance.now() - started).toBeLessThan(500);
  });

  it("unwrapped, a GET answered 503 still retries under the operation's declared policy", async () => {
    const o = busy();
    const c = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: defaultExecutor({ accessToken: "tok", baseUrl: BASE, fetch: o.fetch }) });
    expect((await settle(c.projects.get(1))).ok).toBe(false);
    expect(o.hits()).toBe(3);
  }, 15_000);

  it("a hand-built request without a policy falls back to the operation's declared one", async () => {
    const o = busy();
    const sdk = defaultExecutor({ accessToken: "tok", baseUrl: BASE, fetch: o.fetch });
    const response = await sdk({
      operation: { service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false },
      method: "GET", url: `${BASE}/projects/1.json`, headers: new Headers({ Accept: "application/json" }),
      body: null, idempotent: true, requestOptions: {}, signal: undefined,
    } as unknown as Parameters<RequestExecutor>[0]);
    expect(response.status).toBe(503);
    expect(o.hits()).toBe(3);
  }, 15_000);
});
