/**
 * SPEC §13 "Per-Call Request Options": options attached to one call reach the
 * transport (the `fetch` client option) on every request the call makes, and
 * nothing about them reaches the wire except caller headers.
 *
 * Every test here drives a scripted transport passed as `fetch`, so what the
 * transport receives is observed directly — the Request object, its headers,
 * and the options registered against it.
 */
import { describe, it, expect } from "vitest";
import {
  CACHE_POLICY as SDK_CACHE_POLICY,
  createBasecampClient,
  requestOptionsFor,
  BasecampError,
  type RequestOptions,
} from "../src/index.js";

const BASE = "https://3.basecampapi.com/999";
const CACHE_POLICY = Symbol("cachePolicy");
const SENTINEL = "never-on-the-wire-7f3a";

interface Seen {
  request: Request;
  options: RequestOptions | undefined;
  headers: Record<string, string>;
  body: string;
}

const project = (id: number) => ({
  id,
  status: "active",
  created_at: "2025-01-01T00:00:00Z",
  updated_at: "2025-01-01T00:00:00Z",
  name: `Project ${id}`,
  url: `${BASE}/projects/${id}.json`,
  app_url: `https://3.basecamp.com/999/projects/${id}`,
});

function json(body: unknown, init: ResponseInit = {}): Response {
  return new Response(JSON.stringify(body), {
    status: 200,
    ...init,
    headers: { "Content-Type": "application/json", ...(init.headers ?? {}) },
  });
}

/**
 * A transport serving `responses` in order and recording each request. A
 * constructed Response has an empty `url`; pagination resolves Link headers
 * against it, so it is set to the request's, as a real fetch would.
 */
function scripted(responses: Array<Response | ((r: Request) => Response)>) {
  const seen: Seen[] = [];
  let i = 0;
  const fetch = async (request: Request): Promise<Response> => {
    const headers: Record<string, string> = {};
    request.headers.forEach((v, k) => { headers[k] = v; });
    const body = request.body ? await request.clone().text() : "";
    seen.push({ request, options: requestOptionsFor(request), headers, body });
    const next = responses[i++];
    if (!next) throw new Error(`unscripted request ${i}: ${request.method} ${request.url}`);
    const response = typeof next === "function" ? next(request) : next;
    Object.defineProperty(response, "url", { value: request.url });
    return response;
  };
  return { seen, fetch };
}

function client(fetch: (r: Request) => Promise<Response>, extra: { enableCache?: boolean } = {}) {
  return createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch, ...extra });
}

describe("per-call request options (SPEC §13)", () => {
  it("reach the transport, with caller headers, on every retry attempt; configure runs on each", async () => {
    const t = scripted([new Response(null, { status: 503, headers: { "Retry-After": "1" } }), json([project(1)])]);
    const configured: Array<Record<string, string | null>> = [];
    const options: RequestOptions = {
      values: { [CACHE_POLICY]: "network-only" },
      headers: { "X-Request-Tag": "t1" },
      configure: (request) => {
        configured.push({
          auth: request.headers.get("Authorization"),
          ua: request.headers.get("User-Agent"),
          tag: request.headers.get("X-Request-Tag"),
          mark: request.headers.get("X-Configured"),
        });
        request.headers.set("X-Configured", "yes");
      },
    };

    const result = await client(t.fetch).projects.list(undefined, options);

    expect(result.map((p) => p.id)).toEqual([1]);
    expect(t.seen).toHaveLength(2);
    for (const s of t.seen) {
      // The call's one frozen snapshot, the same on every request it makes.
      expect(s.options).toEqual(options);
      expect(s.options).toBe(t.seen[0]!.options);
      expect(Object.isFrozen(s.options)).toBe(true);
      expect(s.options?.values?.[CACHE_POLICY]).toBe("network-only");
      expect(s.headers["x-request-tag"]).toBe("t1");
      expect(s.headers["x-configured"]).toBe("yes");
    }
    // configure ran once per attempt, after auth and User-Agent, and each
    // attempt starts from the SDK's request, not the previous attempt's edits.
    expect(configured).toEqual([
      { auth: "Bearer tok", ua: expect.stringMatching(/^basecamp-sdk-ts\//), tag: "t1", mark: null },
      { auth: "Bearer tok", ua: expect.stringMatching(/^basecamp-sdk-ts\//), tag: "t1", mark: null },
    ]);
  });

  it("reach the transport on every page of a walk", async () => {
    const t = scripted([
      json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
      json([project(2)]),
    ]);
    const options: RequestOptions = { values: { [CACHE_POLICY]: "cache-first" }, headers: { "X-Request-Tag": "walk" } };

    const result = await client(t.fetch).projects.list(undefined, options);

    expect(result.map((p) => p.id)).toEqual([1, 2]);
    expect(t.seen.map((s) => new URL(s.request.url).search)).toEqual(["", "?page=2"]);
    for (const s of t.seen) {
      // The call's one frozen snapshot, the same on every request it makes.
      expect(s.options).toEqual(options);
      expect(s.options).toBe(t.seen[0]!.options);
      expect(Object.isFrozen(s.options)).toBe(true);
      expect(s.headers["x-request-tag"]).toBe("walk");
      expect(s.headers["authorization"]).toBe("Bearer tok");
    }
  });

  it("reach the transport on single-resource, mutation, no-content and multipart calls", async () => {
    const t = scripted([
      json(project(5)),
      json(project(6), { status: 201 }),
      new Response(null, { status: 204 }),
      new Response(null, { status: 204 }),
    ]);
    const c = client(t.fetch);
    const options: RequestOptions = { headers: { "Idempotency-Key": "\"k\"" }, values: { [CACHE_POLICY]: "x" } };

    await c.projects.get(5, options);
    await c.projects.create({ name: "New" }, options);
    await c.projects.trash(5, options);
    await c.projects.updateProjectLogo(5, new Blob(["png"], { type: "image/png" }), "logo.png", options);

    expect(t.seen).toHaveLength(4);
    for (const s of t.seen) {
      // The call's one frozen snapshot, the same on every request it makes.
      expect(s.options).toEqual(options);
      expect(Object.isFrozen(s.options)).toBe(true);
      expect(s.headers["idempotency-key"]).toBe("\"k\"");
    }
    expect(t.seen[1]!.headers["content-type"]).toBe("application/json");
  });

  it.each(["Authorization", "authorization", "USER-AGENT", "Accept", "content-type"])(
    "refuses the SDK-owned header %s with a usage error before any request",
    async (name) => {
      const t = scripted([json([])]);
      const err = await client(t.fetch).projects.list(undefined, { headers: { [name]: "x" } }).catch((e) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");
      expect(t.seen).toHaveLength(0);
    },
  );

  it.each([
    ["CR/LF in a value", { "X-Tag": "a\r\nX-Injected: 1" }],
    ["LF in a value", { "X-Tag": "a\nb" }],
    ["NUL in a value", { "X-Tag": "a\u0000b" }],
    ["a name that is not a token", { "X Tag": "a" }],
    ["an empty name", { "": "a" }],
  ])("refuses %s with a usage error before any request", async (_label, headers) => {
    const t = scripted([json(project(1))]);
    const err = await client(t.fetch).projects.get(1, { headers }).catch((e) => e);
    expect((err as BasecampError).code).toBe("usage");
    expect(t.seen).toHaveLength(0);
  });

  it("a call without options sends exactly what it did before, and registers nothing", async () => {
    const t = scripted([json(project(1)), json(project(1))]);
    const c = client(t.fetch);

    await c.projects.get(1);
    await c.projects.get(1, {});

    expect(t.seen[0]!.options).toBeUndefined();
    expect(Object.keys(t.seen[0]!.headers).sort()).toEqual(["accept", "authorization", "user-agent"]);
    // An empty options object is still the call's (so the transport can see
    // it was given one), and changes nothing on the wire.
    expect(t.seen[1]!.options).toEqual({});
    expect(t.seen[1]!.headers).toEqual(t.seen[0]!.headers);
  });

  it("never puts a value on the wire", async () => {
    const t = scripted([json(project(1), { status: 201 })]);
    const options: RequestOptions = {
      values: { [CACHE_POLICY]: SENTINEL, plainKey: SENTINEL, nested: { deep: SENTINEL } },
    };

    await client(t.fetch).projects.create({ name: "N" }, options);

    const s = t.seen[0]!;
    const wire = [s.request.url, JSON.stringify(s.headers), s.body].join("\n");
    expect(wire).not.toContain(SENTINEL);
    expect(s.options?.values?.plainKey).toBe(SENTINEL);
  });

  it("keeps concurrent calls' options apart", async () => {
    // The transport yields before answering, so the three calls interleave.
    const seen: Array<{ url: string; tag: string | null; options: RequestOptions | undefined }> = [];
    const c = client(async (r) => {
      seen.push({ url: r.url, tag: r.headers.get("X-Tag"), options: requestOptionsFor(r) });
      await new Promise((resolve) => setTimeout(resolve, 0));
      const id = Number(new URL(r.url).pathname.split("/").pop()!.replace(".json", ""));
      return json(project(id));
    });
    const a: RequestOptions = { headers: { "X-Tag": "a" }, values: { [CACHE_POLICY]: "a" } };
    const b: RequestOptions = { headers: { "X-Tag": "b" }, values: { [CACHE_POLICY]: "b" } };

    await Promise.all([c.projects.get(1, a), c.projects.get(2, b), c.projects.get(3)]);

    const byUrl = Object.fromEntries(seen.map((s) => [new URL(s.url).pathname, s]));
    expect(byUrl["/999/projects/1.json"]).toMatchObject({ tag: "a", options: a });
    expect(byUrl["/999/projects/2.json"]).toMatchObject({ tag: "b", options: b });
    expect(byUrl["/999/projects/3.json"]).toMatchObject({ tag: null, options: undefined });
  });

  it("hands the transport the Request configure returned, bound to the options", async () => {
    const t = scripted([json(project(1))]);
    const options: RequestOptions = {
      configure: (request) => new Request(request, { headers: { ...Object.fromEntries(request.headers), "X-Replaced": "1" } }),
    };

    await client(t.fetch).projects.get(1, options);

    expect(t.seen[0]!.headers["x-replaced"]).toBe("1");
    expect(t.seen[0]!.options).toEqual(options);
    expect(Object.isFrozen(t.seen[0]!.options)).toBe(true);
  });

  it("configure may change an owned header; the refusal applies only to caller headers", async () => {
    const t = scripted([json(project(1))]);
    await client(t.fetch).projects.get(1, {
      configure: (request) => { request.headers.set("Accept", "application/vnd.test+json"); },
    });
    expect(t.seen[0]!.headers["accept"]).toBe("application/vnd.test+json");
  });

  it("a caller If-None-Match makes the ETag cache step aside", async () => {
    const t = scripted([
      json(project(1), { headers: { ETag: '"cached"' } }),
      new Response(null, { status: 304 }),
    ]);
    const c = client(t.fetch, { enableCache: true });

    await c.projects.get(1); // primes the cache with ETag "cached"
    const err = await c.projects.get(1, { headers: { "If-None-Match": '"mine"' } }).catch((e) => e);

    // The caller's validator went out instead of the cache's...
    expect(t.seen[1]!.headers["if-none-match"]).toBe('"mine"');
    // ...and the 304 reached the caller as a 304, not as the cached body.
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).httpStatus).toBe(304);
  });

  it("the signal cancels the call", async () => {
    const controller = new AbortController();
    const c = client(async (request) => {
      controller.abort(new Error("cancelled by caller"));
      await new Promise((resolve) => setTimeout(resolve, 0));
      request.signal.throwIfAborted();
      return json(project(1));
    });

    await expect(c.projects.get(1, { signal: controller.signal })).rejects.toThrow("cancelled by caller");
  });

  it("reach every page of a wrapped walk, with configure run on each page", async () => {
    const t = scripted([
      json(
        { person: { id: 7, name: "P" }, events: [{ id: 1 }] },
        { headers: { Link: `<${BASE}/reports/users/progress/7.json?page=2>; rel="next"` } },
      ),
      json({ person: { id: 7, name: "P" }, events: [{ id: 2 }] }),
    ]);
    let configured = 0;
    const options: RequestOptions = {
      headers: { "X-Request-Tag": "wrapped" },
      configure: (request) => { configured++; request.headers.set("X-Page-Seen", "1"); },
    };

    const result = await client(t.fetch).reports.personProgress(7, undefined, options);

    expect(result.events.map((e) => e.id)).toEqual([1, 2]);
    expect(t.seen).toHaveLength(2);
    expect(configured).toBe(2);
    for (const s of t.seen) {
      // The call's one frozen snapshot, the same on every request it makes.
      expect(s.options).toEqual(options);
      expect(s.options).toBe(t.seen[0]!.options);
      expect(Object.isFrozen(s.options)).toBe(true);
      expect(s.headers["x-request-tag"]).toBe("wrapped");
      expect(s.headers["x-page-seen"]).toBe("1");
    }
  });

  it("reach the transport on a network-error retry", async () => {
    const t = scripted([
      () => { throw new TypeError("fetch failed"); },
      json(project(1)),
    ]);
    const options: RequestOptions = { headers: { "X-Request-Tag": "net" }, values: { [CACHE_POLICY]: "n" } };

    await client(t.fetch).projects.get(1, options);

    expect(t.seen).toHaveLength(2);
    for (const s of t.seen) {
      // The call's one frozen snapshot, the same on every request it makes.
      expect(s.options).toEqual(options);
      expect(s.options).toBe(t.seen[0]!.options);
      expect(Object.isFrozen(s.options)).toBe(true);
      expect(s.headers["x-request-tag"]).toBe("net");
    }
  });

  it("configure sees the refreshed token on a retry (TypeScript has no 401 replay)", async () => {
    const t = scripted([new Response(null, { status: 503, headers: { "Retry-After": "1" } }), json(project(1))]);
    let n = 0;
    const c = createBasecampClient({
      accountId: "999", baseUrl: BASE, fetch: t.fetch,
      accessToken: async () => `tok${++n}`,
    });
    const auths: Array<string | null> = [];

    await c.projects.get(1, { configure: (request) => { auths.push(request.headers.get("Authorization")); } });

    expect(auths).toEqual(["Bearer tok1", "Bearer tok2"]);
  });

  it("a throwing configure fails the call once, unretried, with its own error", async () => {
    const t = scripted([json(project(1)), json(project(1))]);
    const boom = new Error("configure failed");
    let calls = 0;

    const err = await client(t.fetch)
      .projects.get(1, { configure: () => { calls++; throw boom; } })
      .catch((e) => e);

    expect(err).toBe(boom);
    expect(calls).toBe(1);
    expect(t.seen).toHaveLength(0);
  });

  it("sends the headers it validated, even when the caller mutates them mid-call", async () => {
    const headers: Record<string, string> = { "X-Request-Tag": "t1" };
    const mutate = () => {
      headers["Authorization"] = "Bearer other";
      headers["X-Request-Tag"] = "t2";
    };
    // Between a retry's attempts.
    const retried = scripted([
      () => { mutate(); return new Response(null, { status: 503, headers: { "Retry-After": "0" } }); },
      json([project(1)]),
    ]);
    await client(retried.fetch).projects.list(undefined, { headers });
    // Between a walk's pages.
    delete headers["Authorization"];
    headers["X-Request-Tag"] = "t1";
    const walked = scripted([
      () => { mutate(); return json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }); },
      json([project(2)]),
    ]);
    await client(walked.fetch).projects.list(undefined, { headers });

    for (const s of [...retried.seen, ...walked.seen]) {
      expect(s.headers["authorization"]).toBe("Bearer tok");
      expect(s.headers["x-request-tag"]).toBe("t1");
    }
    expect(retried.seen).toHaveLength(2);
    expect(walked.seen).toHaveLength(2);
  });

  it.each(["Host","content-length","Transfer-Encoding","connection","Keep-Alive","upgrade","Expect","te","Trailer"])(
    "refuses %s, a transport header, with a usage error before any request",
    async (name) => {
      const t = scripted([json(project(1))]);
      const err = await client(t.fetch).projects.get(1, { headers: { [name]: "x" } }).catch((e) => e);
      expect((err as BasecampError).code).toBe("usage");
      expect(t.seen).toHaveLength(0);
    },
  );

  it("refuses a header value HTTP cannot carry with a usage error before any request", async () => {
    const t = scripted([json(project(1))]);
    const err = await client(t.fetch).projects.get(1, { headers: { "X-Tag": "snow ☃" } }).catch((e) => e);
    expect((err as BasecampError).code).toBe("usage");
    expect(t.seen).toHaveLength(0);
  });

  it.each([
    ["X-Trace", "x-trace"],
    ["If-None-Match", "IF-NONE-MATCH"],
  ])("refuses two header names differing only by case (%s, %s) with a usage error before any request", async (a, b) => {
    const t = scripted([json(project(1))]);
    const err = await client(t.fetch).projects.get(1, { headers: { [a]: "1", [b]: "2" } }).catch((e) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("usage");
    expect((err as BasecampError).message).toMatch(/more than once/);
    expect(t.seen).toHaveLength(0);
  });

  it.each([
    ["a number", 42],
    ["null", null],
    ["undefined", undefined],
  ])("refuses a non-string header value (%s) as usage, naming it as non-string", async (_label, value) => {
    const t = scripted([json(project(1))]);
    const headers = { "X-Tag": value } as unknown as Record<string, string>;
    const err = await client(t.fetch).projects.get(1, { headers }).catch((e) => e);
    expect((err as BasecampError).code).toBe("usage");
    expect((err as BasecampError).message).toMatch(/non-string value/);
    expect((err as BasecampError).message).not.toMatch(/CR, LF or NUL/);
    expect(t.seen).toHaveLength(0);
  });

  it.each([
    ["another host", "https://evil.example/999/projects/1.json"],
    ["another scheme", "http://3.basecampapi.com/999/projects/1.json"],
    ["another port", "https://3.basecampapi.com:8443/999/projects/1.json"],
  ])("refuses a configure replacement to %s as usage, sending nothing", async (_label, url) => {
    const t = scripted([json(project(1))]);
    const err = await client(t.fetch)
      .projects.get(1, { configure: (request) => new Request(url, request) })
      .catch((e) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("usage");
    expect((err as BasecampError).message).toMatch(/origin/);
    expect(t.seen).toHaveLength(0);
  });

  it("refuses a configure that changes the request's method, sending nothing", async () => {
    const t = scripted([json(project(1)), json(project(1)), json(project(1))]);
    const err = await client(t.fetch).projects
      .get(1, { configure: (r) => new Request(r, { method: "DELETE" }) })
      .catch((e) => e);
    expect((err as BasecampError).code).toBe("usage");
    expect((err as BasecampError).message).toMatch(/method/);
    expect(t.seen).toHaveLength(0);
  });

  it("refuses a configure that moves a walk's follow-up page to another origin", async () => {
    const t = scripted([
      json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
      json([project(2)]),
    ]);
    const err = await client(t.fetch)
      .projects.list(undefined, {
        configure: (request) =>
          new URL(request.url).search === "?page=2" ? new Request("https://evil.example/p2", request) : undefined,
      })
      .catch((e) => e);
    expect((err as BasecampError).code).toBe("usage");
    expect(t.seen).toHaveLength(1);
  });

  it("allows a configure replacement to the same origin with another path", async () => {
    const t = scripted([json(project(1))]);
    await client(t.fetch).projects.get(1, { configure: (request) => new Request(`${BASE}/projects/1.json?x=1`, request) });
    expect(t.seen[0]!.request.url).toBe(`${BASE}/projects/1.json?x=1`);
  });

  it.each([
    ["a plain object", { url: "x" }],
    ["null", null],
    ["a string", "https://3.basecampapi.com/999/projects/1.json"],
  ])("refuses a configure that returns %s as usage, sending nothing", async (_label, value) => {
    const t = scripted([json(project(1))]);
    const configure = (() => value) as unknown as RequestOptions["configure"];
    const err = await client(t.fetch).projects.get(1, { configure }).catch((e) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("usage");
    expect((err as BasecampError).message).toMatch(/undefined or a Request/);
    expect(t.seen).toHaveLength(0);
  });

  it("options never persist past the call", async () => {
    const t = scripted([json(project(1)), json(project(1))]);
    const c = client(t.fetch);
    await c.projects.get(1, { headers: { "X-Tag": "once" } });
    await c.projects.get(1);
    expect(t.seen[1]!.headers["x-tag"]).toBeUndefined();
    expect(t.seen[1]!.options).toBeUndefined();
  });
});

describe("the SDK's ETag cache and the call's options (review of #1143)", () => {
  const cacheOnly: RequestOptions = { values: { [SDK_CACHE_POLICY]: "cache-only" } };

  it("steps aside, no lookup and no store, for a call whose options set configure", async () => {
    const t = scripted([
      json(project(1), { headers: { ETag: '"a"' } }),
      json(project(2), { headers: { ETag: '"b"' } }),
      json(project(1), { headers: { ETag: '"a"' } }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.get(1);
    // A same-origin configure that points the read at another resource.
    const rewritten = await c.projects.get(1, {
      configure: (r) => new Request(r.url.replace("/projects/1", "/projects/2"), r),
    });
    expect(rewritten.id).toBe(2);
    expect(t.seen[1]!.request.url).toContain("/projects/2");
    expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
    await c.projects.get(1);
    // Project 2's body and ETag were not stored under project 1's key.
    expect(t.seen[2]!.headers["if-none-match"]).toBe('"a"');
  });

  it("a caller's If-Modified-Since makes the read the caller's own conditional GET", async () => {
    const t = scripted([
      json(project(1), { headers: { ETag: '"cached"' } }),
      new Response(null, { status: 304 }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.get(1);
    const err = await c.projects.get(1, { headers: { "If-Modified-Since": "Wed, 01 Jan 2025 00:00:00 GMT" } }).catch((e) => e);
    expect(t.seen[1]!.headers["if-modified-since"]).toBe("Wed, 01 Jan 2025 00:00:00 GMT");
    expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).httpStatus).toBe(304);
  });

  it("a warm cache-only read is answered from the store with no send", async () => {
    const t = scripted([json(project(1), { headers: { ETag: '"a"' } })]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.get(1);
    const cached = await c.projects.get(1, cacheOnly);
    expect(cached.id).toBe(1);
    expect(t.seen).toHaveLength(1);
  });

  it("a cold cache-only read is cache_miss with no send", async () => {
    const t = scripted([]);
    const c = client(t.fetch, { enableCache: true });
    const err = await c.projects.get(1, cacheOnly).catch((e) => e);
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("cache_miss");
    expect(t.seen).toHaveLength(0);
  });

  it("observe on a warm ETag cache emits cache then network, with one send", async () => {
    const t = scripted([
      json(project(1), { headers: { ETag: '"a"' } }),
      new Response(null, { status: 304 }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.get(1);
    const sources: string[] = [];
    for await (const emission of c.observe((o) => c.projects.get(1, o))) {
      expect(emission.value.id).toBe(1);
      sources.push(emission.source);
    }
    expect(sources).toEqual(["cache", "network"]);
    expect(t.seen).toHaveLength(2);
    expect(t.seen[1]!.headers["if-none-match"]).toBe('"a"');
  });
});

describe("the SDK's ETag store as a cache-only answerer (round 3)", () => {
  const cacheOnly: RequestOptions = { values: { [SDK_CACHE_POLICY]: "cache-only" } };
  const asIdentity = (header: string, value: () => string) =>
    ({ authenticate: async (headers: Headers) => { headers.set(header, value()); } });

  for (const header of ["Cookie", "X-Session"]) {
    it(`keys entries on the ${header} credential the strategy set, so identities never share them`, async () => {
      let who = "alice";
      const t = scripted([json(project(1), { headers: { ETag: '"alice"' } }), json(project(2), { headers: { ETag: '"bob"' } })]);
      const c = createBasecampClient({
        accountId: "999", baseUrl: BASE, fetch: t.fetch, enableCache: true,
        auth: asIdentity(header, () => `session=${who}`),
      });
      await c.projects.get(1);
      who = "bob";
      const err = await c.projects.get(1, cacheOnly).catch((e) => e);
      expect((err as BasecampError).code).toBe("cache_miss");
      await c.projects.get(1);
      expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
      who = "alice";
      expect((await c.projects.get(1, cacheOnly)).id).toBe(1);
      expect(t.seen).toHaveLength(2);
    });
  }

  it("a cache-only walk is answered page by page from the store, Link and X-Total-Count included", async () => {
    const t = scripted([
      json([project(1)], { headers: { ETag: '"p1"', Link: '</999/projects.json?page=2>; rel="next"', "X-Total-Count": "2" } }),
      json([project(2)], { headers: { ETag: '"p2"', "X-Total-Count": "2" } }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.list();
    const cached = await c.projects.list(undefined, cacheOnly);
    expect(cached.map((p) => p.id)).toEqual([1, 2]);
    expect(cached.meta.totalCount).toBe(2);
    expect(t.seen).toHaveLength(2);
  });

  it("a cache-only walk whose follow-up page is not stored is cache_miss, with no send", async () => {
    const t = scripted([
      json([project(1)], { headers: { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
      json([project(2)]),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.list();
    const err = await c.projects.list(undefined, cacheOnly).catch((e) => e);
    expect((err as BasecampError).code).toBe("cache_miss");
    expect(t.seen).toHaveLength(2);
  });

  it("a revalidated walk keeps walking: a 304 on page 1 serves the stored Link, and page 2 revalidates too", async () => {
    const t = scripted([
      json([project(1)], { headers: { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
      json([project(2)], { headers: { ETag: '"p2"' } }),
      new Response(null, { status: 304, headers: { ETag: '"p1"' } }),
      new Response(null, { status: 304, headers: { ETag: '"p2"' } }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.list();
    expect((await c.projects.list()).map((p) => p.id)).toEqual([1, 2]);
    expect(t.seen[3]!.request.url).toBe(`${BASE}/projects.json?page=2`);
    expect(t.seen[3]!.headers["if-none-match"]).toBe('"p2"');
  });

  for (const status of [401, 403, 404, 410]) {
    it(`evicts the entry on ${status}`, async () => {
      const t = scripted([
        json(project(1), { headers: { ETag: '"a"' } }),
        json({ error: "gone" }, { status }),
        json(project(1), { headers: { ETag: '"b"' } }),
      ]);
      const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: t.fetch, enableCache: true, enableRetry: false });
      await c.projects.get(1);
      await c.projects.get(1).catch(() => undefined);
      const err = await c.projects.get(1, cacheOnly).catch((e) => e);
      expect((err as BasecampError).code).toBe("cache_miss");
    });
  }

  it("keeps the entry on 503", async () => {
    const t = scripted([json(project(1), { headers: { ETag: '"a"' } }), json({ error: "busy" }, { status: 503 })]);
    const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: t.fetch, enableCache: true, enableRetry: false });
    await c.projects.get(1);
    await c.projects.get(1).catch(() => undefined);
    expect((await c.projects.get(1, cacheOnly)).id).toBe(1);
  });

  it("observe reports notModified when the store answered a 304, and not when the origin sent a new body", async () => {
    const t = scripted([
      json(project(1), { headers: { ETag: '"a"' } }),
      new Response(null, { status: 304, headers: { ETag: '"a"' } }),
      json(project(1), { headers: { ETag: '"b"' } }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.get(1);
    const run = async () => {
      const out: Array<[string, boolean]> = [];
      for await (const e of c.observe((o) => c.projects.get(1, o))) out.push([e.source, e.notModified]);
      return out;
    };
    expect(await run()).toEqual([["cache", false], ["network", true]]);
    expect(await run()).toEqual([["cache", false], ["network", false]]);
  });

  it("observe over a walk reports notModified only when every page was a 304", async () => {
    const t = scripted([
      json([project(1)], { headers: { ETag: '"p1"', Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
      json([project(2)], { headers: { ETag: '"p2"' } }),
      new Response(null, { status: 304, headers: { ETag: '"p1"' } }),
      json([project(3)], { headers: { ETag: '"p3"' } }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.list();
    const out: Array<[string, boolean]> = [];
    for await (const e of c.observe((o) => c.projects.list(undefined, o))) out.push([e.source, e.notModified]);
    expect(out).toEqual([["cache", false], ["network", false]]);
  });
});

describe("an edit validates the caller's options before its read (review of #1143)", () => {
  it("two Cache-Control names differing by case are refused as usage, nothing sent", async () => {
    const headers = { "Cache-Control": "max-age=0", "cache-control": "no-store" };
    for (const write of [
      (c: ReturnType<typeof client>) => c.todos.edit(1, (t) => { t.content = "x"; }, { headers }),
      (c: ReturnType<typeof client>) => c.todos.update(1, { content: "x" }, { headers }),
    ]) {
      const t = scripted([]);
      const err = await write(client(t.fetch)).catch((e) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");
      expect(t.seen).toHaveLength(0);
    }
  });
});

describe("the SDK's ETag store steps aside for a customized call, at every site (round 4)", () => {
  const cacheOnly: RequestOptions = { values: { [SDK_CACHE_POLICY]: "cache-only" } };

  it("a call with any caller header gets no validator, and its answer is not stored", async () => {
    const t = scripted([
      json(project(1), { headers: { ETag: '"a"' } }),
      json(project(1), { headers: { ETag: '"z"' } }),
      new Response(null, { status: 304 }),
    ]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.get(1);
    await c.projects.get(1, { headers: { "X-Tenant": "t1" } });
    expect(t.seen[1]!.headers["if-none-match"]).toBeUndefined();
    await c.projects.get(1);
    expect(t.seen[2]!.headers["if-none-match"]).toBe('"a"');
  });

  for (const [name, options] of [
    ["a caller header", { headers: { "X-Tenant": "t1" } }],
    ["configure", { configure: () => {} }],
    ["a caller conditional header", { headers: { "If-None-Match": '"a"' } }],
  ] as Array<[string, RequestOptions]>) {
    it(`a cache-only call carrying ${name} is cache_miss with no send, warm store or not`, async () => {
      const t = scripted([json(project(1), { headers: { ETag: '"a"' } })]);
      const c = client(t.fetch, { enableCache: true });
      await c.projects.get(1);
      const err = await c.projects.get(1, { ...options, ...cacheOnly }).catch((e) => e);
      expect((err as BasecampError).code).toBe("cache_miss");
      expect(t.seen).toHaveLength(1);
    });

    it(`a cache-only walk carrying ${name} is cache_miss with no send`, async () => {
      const t = scripted([json([project(1)], { headers: { ETag: '"p1"' } })]);
      const c = client(t.fetch, { enableCache: true });
      await c.projects.list();
      const err = await c.projects.list(undefined, { ...options, ...cacheOnly }).catch((e) => e);
      expect((err as BasecampError).code).toBe("cache_miss");
      expect(t.seen).toHaveLength(1);
    });
  }

  it("observe with a caller header: the cache pass sends nothing, the network pass sends once", async () => {
    const t = scripted([json(project(1), { headers: { ETag: '"a"' } }), json(project(1))]);
    const c = client(t.fetch, { enableCache: true });
    await c.projects.get(1);
    const sources: string[] = [];
    for await (const e of c.observe((o) => c.projects.get(1, o), { headers: { "X-Tenant": "t1" } })) sources.push(e.source);
    expect(sources).toEqual(["network"]);
    expect(t.seen).toHaveLength(2);
  });

  it("a stored page answers at its final URL, so a cache-only walk resolves relative links as the network walk did", async () => {
    const seen: string[] = [];
    const pages: Record<string, Response> = {};
    const fetch = async (request: Request): Promise<Response> => {
      seen.push(request.url);
      const page2 = request.url.endsWith("/v2/page2.json");
      const response = page2
        ? json([project(2)], { headers: { ETag: '"p2"' } })
        : json([project(1)], { headers: { ETag: '"p1"', Link: '<page2.json>; rel="next"' } });
      Object.defineProperty(response, "url", { value: page2 ? request.url : `${BASE}/v2/projects.json` });
      pages[request.url] = response;
      return response;
    };
    const c = client(fetch, { enableCache: true });
    expect((await c.projects.list()).map((p) => p.id)).toEqual([1, 2]);
    expect(seen[1]).toBe(`${BASE}/v2/page2.json`);
    expect((await c.projects.list(undefined, cacheOnly)).map((p) => p.id)).toEqual([1, 2]);
    expect(seen).toHaveLength(2);
  });

  it("a 304 to a request sent without the store's validator is api_error, even when an entry was stored meanwhile", async () => {
    let release!: () => void;
    const gate = new Promise<void>((resolve) => { release = resolve; });
    let n = 0;
    const sent: Array<string | null> = [];
    const fetch = async (request: Request): Promise<Response> => {
      sent.push(request.headers.get("If-None-Match"));
      const mine = ++n;
      if (mine === 1) {
        await gate;
        return new Response(null, { status: 304 });
      }
      return json(project(1), { headers: { ETag: '"a"' } });
    };
    const c = client(fetch, { enableCache: true });
    const cold = c.projects.get(1).catch((e) => e);
    await new Promise((resolve) => setTimeout(resolve, 5));
    await c.projects.get(1);
    release();
    const err = await cold;
    expect(sent[0]).toBeNull();
    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("api_error");
    expect((err as BasecampError).httpStatus).toBe(304);
  });

  it("a retry that re-authenticates as another identity recomputes the key and the validator", async () => {
    let who = "A";
    const sent: Array<[string | null, string | null]> = [];
    let step = 0;
    const script: Array<() => Response> = [
      () => json({ ...project(1), name: "A" }, { headers: { ETag: '"a"' } }),
      () => json({ ...project(1), name: "B" }, { headers: { ETag: '"b"' } }),
      () => { who = "B"; return json({ error: "busy" }, { status: 503, headers: { "Retry-After": "0" } }); },
      () => new Response(null, { status: 304 }),
    ];
    const fetch = async (request: Request): Promise<Response> => {
      sent.push([request.headers.get("Authorization"), request.headers.get("If-None-Match")]);
      const response = script[step++]!();
      Object.defineProperty(response, "url", { value: request.url });
      return response;
    };
    const c = createBasecampClient({
      accountId: "999", baseUrl: BASE, fetch, enableCache: true,
      auth: { authenticate: async (headers: Headers) => { headers.set("Authorization", `Bearer ${who}`); } },
    });
    await c.projects.get(1);
    who = "B";
    await c.projects.get(1);
    who = "A";
    const result = await c.projects.get(1);
    expect(sent.slice(2)).toEqual([["Bearer A", '"a"'], ["Bearer B", '"b"']]);
    expect(result.name).toBe("B");
  });
});
