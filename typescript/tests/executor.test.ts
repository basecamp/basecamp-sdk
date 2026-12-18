/**
 * SPEC §13 "Request Executor": a client built with an app executor sends every
 * API request through it exactly once — no SDK auth, retry, ETag cache or
 * redirect policy — maps the outcomes SPEC §13 defines onto the SDK's errors,
 * and passes any other error the executor throws to the caller as itself.
 *
 * Every test drives a recording executor, so what the SDK hands it (and how
 * many times) is observed directly.
 */
import { readFileSync } from "node:fs";
import { runInNewContext } from "node:vm";
import { describe, it, expect } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import {
  createBasecampClient,
  defaultExecutor,
  BasecampError,
  CacheMissError,
  TimeoutError,
  CACHE_POLICY,
  isNotModified,
  markNotModified,
  type BasecampClientOptions,
  type BasecampHooks,
  type ExecutorRequest,
  type Observed,
  type RequestExecutor,
  type RequestOptions,
} from "../src/index.js";

const BASE = "https://3.basecampapi.com/999";

const project = (id: number, name = `Project ${id}`) => ({
  id,
  status: "active",
  created_at: "2025-01-01T00:00:00Z",
  updated_at: "2025-01-01T00:00:00Z",
  name,
  url: `${BASE}/projects/${id}.json`,
  app_url: `https://3.basecamp.com/999/projects/${id}`,
});

function json(body: unknown, init: { status?: number; headers?: Record<string, string> } = {}): Response {
  return new Response(JSON.stringify(body), {
    status: init.status ?? 200,
    headers: { "Content-Type": "application/json", ...init.headers },
  });
}

type Reply = Response | Error | ((request: ExecutorRequest) => Response | Promise<Response>);

/** An executor that records each request and answers from a script (the last reply repeats). */
function recorder(replies: Reply[]) {
  const seen: ExecutorRequest[] = [];
  const executor: RequestExecutor = async (request) => {
    seen.push(request);
    const reply = replies[Math.min(seen.length - 1, replies.length - 1)]!;
    if (reply instanceof Error) throw reply;
    if (typeof reply === "function") return reply(request);
    return reply.clone();
  };
  return { seen, executor };
}

function client(executor: RequestExecutor, extra: Partial<BasecampClientOptions> = {}) {
  return createBasecampClient({ accountId: "999", baseUrl: BASE, executor, ...extra });
}

async function failure(promise: Promise<unknown>): Promise<unknown> {
  try {
    await promise;
  } catch (error) {
    return error;
  }
  throw new Error("expected a rejection");
}

function recordingHooks() {
  const events: string[] = [];
  const hooks: BasecampHooks = {
    onOperationStart: (info) => { events.push(`op-start ${info.operation}`); },
    onOperationEnd: (info) => { events.push(`op-end ${info.operation}`); },
    onRequestStart: (info) => { events.push(`req-start ${info.method} attempt=${info.attempt}`); },
    onRequestEnd: (_info, result) => { events.push(`req-end ${result.statusCode}`); },
    onRetry: () => { events.push("retry"); },
  };
  return { events, hooks };
}

describe("request executor (SPEC §13)", () => {
  describe("what the executor is handed", () => {
    it("sends the request as built: one call, no Authorization, the operation named", async () => {
      const t = recorder([json(project(1))]);
      const result = await client(t.executor).projects.get(1, { headers: { "X-Trace": "abc" } });
      expect(result.name).toBe("Project 1");
      expect(t.seen).toHaveLength(1);
      const r = t.seen[0]!;
      expect(r.method).toBe("GET");
      expect(r.url).toMatch(/^https:\/\/3\.basecampapi\.com\/999\/projects\/1(\.json)?$/);
      expect(r.headers.get("Authorization")).toBeNull();
      expect(r.headers.get("Accept")).toBe("application/json");
      expect(r.headers.get("User-Agent")).toMatch(/basecamp/i);
      expect(r.headers.get("X-Trace")).toBe("abc");
      expect(r.body).toBeNull();
      expect(r.idempotent).toBe(true);
      expect(r.operation.operation).toBe("GetProject");
      expect(r.operation.isMutation).toBe(false);
    });

    it("hands a JSON body over as bytes with its content type; a POST is not idempotent", async () => {
      const t = recorder([json(project(2), { status: 201 })]);
      await client(t.executor).projects.create({ name: "New" });
      const r = t.seen[0]!;
      expect(r.method).toBe("POST");
      expect(r.idempotent).toBe(false);
      expect(r.body?.contentType).toBe("application/json");
      expect(r.body?.source).toBeInstanceOf(Uint8Array);
      expect(JSON.parse(new TextDecoder().decode(r.body!.source as Uint8Array))).toEqual({ name: "New" });
    });

    it("passes the call's request options and signal through untouched", async () => {
      const key = Symbol("app");
      const controller = new AbortController();
      const t = recorder([json(project(1))]);
      await client(t.executor).projects.get(1, { values: { [key]: "mine" }, signal: controller.signal });
      expect(t.seen[0]!.requestOptions.values?.[key]).toBe("mine");
      expect(t.seen[0]!.signal).toBe(controller.signal);
    });

    it("carries the operation's own retry policy, read-only, and still sends once", async () => {
      const t = recorder([json({ error: "busy" }, { status: 503 })]);
      const c = client(t.executor);
      await failure(c.account.updateAccountName({ name: "x" }));
      await failure(c.projects.get(1));
      await failure(c.projects.create({ name: "x" }));
      expect(t.seen.map((r) => [r.operation.operation, r.retryPolicy])).toEqual([
        // UpdateAccountName declares two attempts in its own metadata.
        ["UpdateAccountName", { maxAttempts: 2, retryOn: [429, 503], baseDelayMs: 1000, backoff: "exponential" }],
        ["GetProject", { maxAttempts: 3, retryOn: [429, 503], baseDelayMs: 1000, backoff: "exponential" }],
        // Not idempotent: not retry-eligible.
        ["CreateProject", { maxAttempts: 1, retryOn: [429, 503], baseDelayMs: 1000, backoff: "exponential" }],
      ]);
      expect(Object.isFrozen(t.seen[0]!.retryPolicy)).toBe(true);
      expect(t.seen).toHaveLength(3);
    });

    it("a mutation's cache policy reaches the executor as default", async () => {
      const t = recorder([json(project(2), { status: 201 })]);
      await client(t.executor).projects.create({ name: "x" }, { values: { [CACHE_POLICY]: "cache-only" } });
      expect(t.seen[0]!.requestOptions.values?.[CACHE_POLICY]).toBe("default");
      expect(t.seen[0]!.headers.get("Cache-Control")).toBeNull();
    });

    it("reports upload progress support: the SDK's stack yes, an executor as it declares", () => {
      const t = recorder([json(project(1))]);
      expect(createBasecampClient({ accountId: "999", accessToken: "tok" }).supportsUploadProgress).toBe(true);
      expect(client(t.executor).supportsUploadProgress).toBe(false);
      expect(client(Object.assign(t.executor, { supportsUploadProgress: true })).supportsUploadProgress).toBe(true);
      expect(client(defaultExecutor({ accessToken: "tok" })).supportsUploadProgress).toBe(true);
    });

    it("never runs the token provider", async () => {
      let calls = 0;
      const t = recorder([json(project(1))]);
      await client(t.executor, { accessToken: async () => { calls++; return "tok"; } }).projects.get(1);
      expect(calls).toBe(0);
      expect(t.seen[0]!.headers.get("Authorization")).toBeNull();
    });

    it("takes request.url as the response's url when the executor built the Response by hand", async () => {
      const t = recorder([json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }), json([project(2)])]);
      const all = await client(t.executor).projects.list();
      expect(all.map((p) => p.id)).toEqual([1, 2]);
    });
  });

  describe("exactly one execute per call or page", () => {
    it("a 503 GET is not retried", async () => {
      const t = recorder([json({ error: "busy" }, { status: 503 })]);
      const error = await failure(client(t.executor).projects.get(1));
      expect(error).toBeInstanceOf(BasecampError);
      expect(t.seen).toHaveLength(1);
    });

    it("a 401 is not refreshed and resent, even with a refreshable token provider", async () => {
      let calls = 0;
      const t = recorder([json({ error: "expired" }, { status: 401 })]);
      const c = client(t.executor, { accessToken: async () => { calls++; return `tok${calls}`; } });
      const error = await failure(c.projects.get(1));
      expect((error as BasecampError).code).toBe("auth_required");
      expect(t.seen).toHaveLength(1);
      expect(calls).toBe(0);
    });

    it("a thrown transport error is not retried, and reaches the caller as thrown (SPEC §13)", async () => {
      const thrown = new TypeError("fetch failed");
      const t = recorder([thrown]);
      const error = await failure(client(t.executor).projects.get(1));
      expect(error).toBe(thrown);
      expect(t.seen).toHaveLength(1);
    });

    it("a PUT is sent once", async () => {
      const t = recorder([json({ error: "busy" }, { status: 503 })]);
      await failure(client(t.executor).projects.update(1, { name: "Renamed" }));
      expect(t.seen).toHaveLength(1);
      expect(t.seen[0]!.method).toBe("PUT");
    });

    it("a walk is one execute per page, each under the list operation", async () => {
      const t = recorder([
        json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
        json([project(2)]),
      ]);
      await client(t.executor).projects.list();
      expect(t.seen.map((r) => [r.method, r.operation.operation])).toEqual([
        ["GET", "ListProjects"],
        ["GET", "ListProjects"],
      ]);
      expect(t.seen[1]!.url).toBe(`${BASE}/projects.json?page=2`);
    });

    it("a multipart upload gets one attempt", async () => {
      const t = recorder([json({ error: "busy" }, { status: 503 })]);
      await failure(client(t.executor).account.updateAccountLogo(new Blob([new Uint8Array([1, 2, 3])], { type: "image/png" }), "logo.png"));
      expect(t.seen).toHaveLength(1);
      expect(t.seen[0]!.body?.contentType).toMatch(/^multipart\/form-data; boundary=/);
      expect(t.seen[0]!.operation.operation).toBe("UpdateAccountLogo");
    });
  });

  describe("hooks", () => {
    it("fire once, with attempt 1, and onRetry never fires", async () => {
      const { events, hooks } = recordingHooks();
      const t = recorder([json({ error: "busy" }, { status: 503 })]);
      await failure(client(t.executor, { hooks }).projects.get(1));
      expect(events).toEqual(["op-start GetProject", "req-start GET attempt=1", "req-end 503", "op-end GetProject"]);
    });

    it("on a walk, one request pair per page", async () => {
      const { events, hooks } = recordingHooks();
      const t = recorder([
        json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
        json([project(2)]),
      ]);
      await client(t.executor, { hooks }).projects.list();
      expect(events.filter((e) => e.startsWith("req-start"))).toEqual(["req-start GET attempt=1", "req-start GET attempt=1"]);
      expect(events).not.toContain("retry");
    });
  });

  describe("refusals", () => {
    it("configure is refused as usage before the executor runs", async () => {
      const t = recorder([json(project(1))]);
      const error = await failure(client(t.executor).projects.get(1, { configure: (r) => r }));
      expect((error as BasecampError).code).toBe("usage");
      expect(t.seen).toHaveLength(0);
    });

    it("configure on a download or a multipart upload is refused before any request hook", async () => {
      const t = recorder([json(project(1))]);
      const started: string[] = [];
      const c = client(t.executor, { hooks: { onRequestStart: (info) => { started.push(info.url); } } });
      const configure = (r: Request) => r;
      const download = await failure(c.downloadURL(`${BASE}/buckets/1/uploads/2/download/f.png`, { configure }));
      const upload = await failure(c.account.updateAccountLogo(new Blob([new Uint8Array([1])], { type: "image/png" }), "logo.png", { configure }));
      expect([(download as BasecampError).code, (upload as BasecampError).code]).toEqual(["usage", "usage"]);
      expect(started).toEqual([]);
      expect(t.seen).toHaveLength(0);
    });

    it("executor with fetch, or with enableCache, or not a function, is refused at construction", () => {
      const t = recorder([json(project(1))]);
      const usage = (fn: () => unknown) => {
        try {
          fn();
        } catch (error) {
          return (error as BasecampError).code;
        }
        return "built";
      };
      expect(usage(() => client(t.executor, { fetch: globalThis.fetch }))).toBe("usage");
      expect(usage(() => client(t.executor, { enableCache: true }))).toBe("usage");
      expect(usage(() => client("nope" as unknown as RequestExecutor))).toBe("usage");
      expect(usage(() => client(t.executor))).toBe("built");
    });
  });

  describe("errors", () => {
    it("CacheMissError maps to cache_miss, not retryable", async () => {
      const t = recorder([new CacheMissError()]);
      const error = await failure(client(t.executor).projects.get(1));
      expect((error as BasecampError).code).toBe("cache_miss");
      expect((error as BasecampError).retryable).toBe(false);
      expect((error as BasecampError).exitCode).toBe(11);
    });

    it("TimeoutError maps to a retryable network error", async () => {
      const t = recorder([new TimeoutError()]);
      const error = await failure(client(t.executor).projects.get(1));
      expect((error as BasecampError).code).toBe("network");
      expect((error as BasecampError).retryable).toBe(true);
    });

    it("a 504 to an only-if-cached request is cache_miss, sent once", async () => {
      const t = recorder([new Response(null, { status: 504 })]);
      const error = await failure(client(t.executor).projects.get(1, { values: { [CACHE_POLICY]: "cache-only" } }));
      expect(t.seen[0]!.headers.get("Cache-Control")).toBe("only-if-cached");
      expect((error as BasecampError).code).toBe("cache_miss");
      expect(t.seen).toHaveLength(1);
    });

    it("a 504 to an ordinary request stays a server error", async () => {
      const t = recorder([new Response(null, { status: 504 })]);
      const error = await failure(client(t.executor).projects.get(1));
      expect((error as BasecampError).code).not.toBe("cache_miss");
    });

    it("cancellation propagates unwrapped", async () => {
      const controller = new AbortController();
      const t = recorder([
        (request) =>
          new Promise<Response>((_, reject) => {
            request.signal!.addEventListener("abort", () => reject(request.signal!.reason));
          }),
      ]);
      const pending = failure(client(t.executor).projects.get(1, { signal: controller.signal }));
      await new Promise((r) => setTimeout(r, 0));
      controller.abort();
      const error = await pending;
      expect(error).not.toBeInstanceOf(BasecampError);
      expect((error as Error).name).toBe("AbortError");
    });
  });

  describe("downloads", () => {
    it("hop 1 goes through the executor once; hop 2 is a bare fetch", async () => {
      let hop2Auth: string | null = "unset";
      server.use(
        http.get("https://storage.example.com/signed/file.png", ({ request }) => {
          hop2Auth = request.headers.get("Authorization");
          return new HttpResponse(new Uint8Array([9, 9]), { headers: { "Content-Type": "image/png" } });
        }),
      );
      const t = recorder([new Response(null, { status: 302, headers: { Location: "https://storage.example.com/signed/file.png" } })]);
      const key = Symbol("dl");
      const result = await client(t.executor).downloadURL(`${BASE}/blobs/abc/download/file.png`, { values: { [key]: 1 } });
      expect(t.seen).toHaveLength(1);
      expect(t.seen[0]!.url).toBe(`${BASE}/blobs/abc/download/file.png`);
      expect(t.seen[0]!.requestOptions.values?.[key]).toBe(1);
      expect(hop2Auth).toBeNull();
      expect(new Uint8Array(await new Response(result.body).arrayBuffer())).toEqual(new Uint8Array([9, 9]));
    });

    it("a 503 on hop 1 is not retried", async () => {
      const t = recorder([json({ error: "busy" }, { status: 503 })]);
      await failure(client(t.executor).downloadURL(`${BASE}/blobs/abc/download/file.png`));
      expect(t.seen).toHaveLength(1);
    });
  });

  describe("streaming request bodies", () => {
    it("a RequestBody reaches the executor as given, with its content type", async () => {
      const source = () => new ReadableStream<Uint8Array>({ start(c) { c.enqueue(new Uint8Array([1, 2])); c.close(); } });
      const t = recorder([json({ attachable_sgid: "sgid" })]);
      const onProgress = () => {};
      await client(t.executor).attachments.create({ source, length: 2, onProgress }, "image/png", "a.png");
      const body = t.seen[0]!.body!;
      expect(body.source).toBe(source);
      expect(body.length).toBe(2);
      expect(body.onProgress).toBe(onProgress);
      expect(body.contentType).toBe("image/png");
      expect(t.seen[0]!.operation.operation).toBe("CreateAttachment");
    });

    it("raw bytes still work under an executor", async () => {
      const t = recorder([json({ attachable_sgid: "sgid" })]);
      await client(t.executor).attachments.create(new Uint8Array([7, 8]), "image/png", "a.png");
      const source = t.seen[0]!.body!.source;
      expect([...(source as Uint8Array)]).toEqual([7, 8]);
    });

    it("streams through the SDK's own stack, reporting progress per chunk", async () => {
      let received: number[] = [];
      let contentType: string | null = null;
      server.use(
        http.post(`${BASE}/attachments.json`, async ({ request }) => {
          contentType = request.headers.get("Content-Type");
          received = [...new Uint8Array(await request.arrayBuffer())];
          return HttpResponse.json({ attachable_sgid: "sgid" });
        }),
      );
      let opened = 0;
      const progress: Array<[number, number | undefined]> = [];
      const source = () => {
        opened++;
        return new ReadableStream<Uint8Array>({ start(c) { c.enqueue(new Uint8Array([1, 2])); c.enqueue(new Uint8Array([3])); c.close(); } });
      };
      const c = createBasecampClient({ accountId: "999", baseUrl: BASE, accessToken: "tok" });
      const result = await c.attachments.create({ source, length: 3, onProgress: (s, total) => progress.push([s, total]) }, "image/png", "a.png");
      expect(result.attachable_sgid).toBe("sgid");
      expect(opened).toBe(1);
      expect(received).toEqual([1, 2, 3]);
      expect(contentType).toBe("image/png");
      expect(progress).toEqual([[2, 3], [3, 3]]);
    });
  });

  describe("defaultExecutor", () => {
    it("authenticates, retries an idempotent 503, and sends a POST once", async () => {
      const seen: Request[] = [];
      let n = 0;
      const fetch = async (request: Request) => {
        seen.push(request);
        n++;
        const r = n === 1 ? json({}, { status: 503, headers: { "Retry-After": "0" } }) : json(project(1));
        Object.defineProperty(r, "url", { value: request.url });
        return r;
      };
      const c = client(defaultExecutor({ accessToken: "tok", fetch }));
      await c.projects.get(1);
      expect(seen).toHaveLength(2);
      expect(seen[0]!.headers.get("Authorization")).toBe("Bearer tok");

      n = 0;
      seen.length = 0;
      await failure(c.projects.create({ name: "x" }));
      expect(seen).toHaveLength(1);
    });

    it("requires credentials", () => {
      expect(() => defaultExecutor({})).toThrow(BasecampError);
    });

    it("refuses a request a wrapper moved off the API origin, before authenticating or sending", async () => {
      let sends = 0, authenticated = 0;
      const sdk = defaultExecutor({
        auth: { authenticate: async (h) => { authenticated++; h.set("Authorization", "Bearer tok"); } },
        baseUrl: BASE,
        fetch: async () => { sends++; return json(project(1)); },
      });
      const c = client((request) => sdk({ ...request, url: request.url.replace("https://3.basecampapi.com", "https://evil.example") }));
      const err = (await failure(c.projects.get(1))) as BasecampError;
      expect(err).toBeInstanceOf(BasecampError);
      expect(err.code).toBe("usage");
      expect(err.message).not.toContain("/projects/1");
      expect(sends).toBe(0);
      expect(authenticated).toBe(0);
    });

    it("sends the request's headers as given: a wrapper's change to a call header stands", async () => {
      const seen: Request[] = [];
      const sdk = defaultExecutor({
        accessToken: "tok",
        fetch: async (request) => { seen.push(request); return json(project(1)); },
      });
      const c = client((request) => {
        const headers = new Headers(request.headers);
        headers.set("X-Choice", "app");
        return sdk({ ...request, headers });
      });
      await c.projects.get(1, { headers: { "X-Choice": "caller" } });
      expect(seen[0]!.headers.get("X-Choice")).toBe("app");
    });

  });
});

// ---------------------------------------------------------------------------
// Composites: every constituent request carries the call's options
// ---------------------------------------------------------------------------

const fixture = (path: string): Record<string, unknown> =>
  JSON.parse(readFileSync(new URL(`../../spec/fixtures/${path}`, import.meta.url), "utf8"));

function fixtureExecutor() {
  const routes: Array<[RegExp, string]> = [
    [/\/todos\/\d+/, "todos/get.json"],
    [/\/todolists\/\d+/, "todolists/get.json"],
    [/\/documents\/\d+/, "documents/get.json"],
    [/\/card_tables\/cards\/\d+/, "cards/get.json"],
    [/\/schedule_entries\/\d+/, "schedules/entry_get.json"],
    [/\/people\/\d+/, "people/get.json"],
    [/\/comments\/\d+/, "comments/get.json"],
    [/\/recordings\/\d+\/comments/, "comments/create.json"],
    [/\/uploads\/\d+/, "uploads/get.json"],
  ];
  return recorder([
    (request) => {
      const path = new URL(request.url).pathname;
      if (path.includes("/blobs/")) return new Response(new Uint8Array([1]), { headers: { "Content-Type": "image/png" } });
      const route = routes.find(([re]) => re.test(path));
      if (!route) throw new Error(`unrouted ${request.method} ${path}`);
      return json(fixture(route[1]), { status: request.method === "POST" ? 201 : 200 });
    },
  ]);
}

describe("composites pass request options to every generated call", () => {
  const mark = Symbol("composite");
  const options: RequestOptions = { values: { [mark]: "carried" } };
  const comment = fixture("comments/get.json") as { id: number; bucket: { id: number } };

  const cases: Array<[string, (c: ReturnType<typeof client>) => Promise<unknown>, number]> = [
    ["todos.update", (c) => c.todos.update(1, { content: "x" }, options), 1],
    ["todos.edit", (c) => c.todos.edit(1, (t) => { t.content = "x"; }, options), 2],
    ["todolists.update", (c) => c.todolists.update(1, { name: "x" }, options), 1],
    ["todolists.edit", (c) => c.todolists.edit(1, (l) => { l.name = "x"; }, options), 2],
    ["documents.update", (c) => c.documents.update(1, { title: "x" }, options), 1],
    ["documents.edit", (c) => c.documents.edit(1, (d) => { d.title = "x"; }, options), 2],
    ["cards.update", (c) => c.cards.update(1, { title: "x" }, options), 1],
    ["schedules.updateEntry", (c) => c.schedules.updateEntry(1069479400, { summary: "x" }, options), 2],
    ["schedules.editEntry", (c) => c.schedules.editEntry(1069479400, (e) => { e.summary = "x"; }, options), 2],
    ["comments.expandMentions", (c) => c.comments.expandMentions("<div>hi</div>", [1, 2], options), 2],
    ["comments.createWithMentions", (c) => c.comments.createWithMentions(1, "<div>hi</div>", [1], options), 2],
    ["uploads.download", (c) => c.uploads.download(1, options), 2],
    [
      "recordings.summarize",
      (c) => c.recordings.summarize({ bucketId: comment.bucket.id, recordingId: comment.id, eventType: "comment.created" }, options),
      1,
    ],
  ];

  for (const [name, call, requests] of cases) {
    it(name, async () => {
      const t = fixtureExecutor();
      await call(client(t.executor));
      expect(t.seen).toHaveLength(requests);
      for (const r of t.seen) expect(r.requestOptions.values?.[mark]).toBe("carried");
    });
  }
});

describe("recordings.summarize: chat-line discovery carries the options on every read", () => {
  const comment = fixture("comments/get.json") as { id: number; bucket: { id: number } };
  const BUCKET = comment.bucket.id;
  const line = (id: number) => ({ ...fixture("comments/get.json"), id, type: "Chat::Lines::Text", content: "hello" });
  const notFound = () => json({ error: "Record not found" }, { status: 404 });
  const ref = (id: number) => ({ bucketId: BUCKET, recordingId: id, eventType: "chat.line.created" });

  /** Routes: a project with a dock Campfire 77 that does not hold the line, a listing naming 78, which does. */
  function discovery(opts: { project: boolean }) {
    return recorder([
      (request) => {
        const path = new URL(request.url).pathname;
        if (path === `/999/projects/${BUCKET}.json`) {
          return opts.project
            ? json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" }] })
            : notFound();
        }
        if (path === `/999/circles/${BUCKET}.json`) return json({ id: BUCKET, title: "Crew", room_url: `${BASE}/buckets/${BUCKET}/chats/88.json`, people: [] });
        if (path === "/999/chats.json") return json([{ id: 78, title: "Other", bucket: { id: BUCKET, name: "P", type: "Project" } }]);
        const hit = path.match(/^\/999\/chats\/(\d+)\/lines\/(\d+)\.json$/);
        if (hit && hit[1] !== "77") return json(line(Number(hit[2])));
        if (hit) return notFound();
        throw new Error(`unrouted ${path}`);
      },
    ]);
  }

  const mark = Symbol("summarize");
  const options: RequestOptions = { values: { [mark]: "carried" } };

  /** The SDK's own stack over the same routes: the only stack that shares the index. */
  const defaultStack = (t: ReturnType<typeof discovery>) =>
    createBasecampClient({
      accountId: "999", baseUrl: BASE, accessToken: "tok", enableRetry: false,
      fetch: (request) => t.executor(request as unknown as ExecutorRequest),
    });

  it("dock, then the listing: every request carries the options", async () => {
    const t = discovery({ project: true });
    const summary = await client(t.executor).recordings.summarize(ref(9), options);
    expect(summary.campfire_id).toBe(78);
    const paths = t.seen.map((r) => new URL(r.url).pathname);
    expect(paths).toEqual(expect.arrayContaining([`/999/projects/${BUCKET}.json`, "/999/chats/77/lines/9.json", "/999/chats.json", "/999/chats/78/lines/9.json"]));
    for (const r of t.seen) expect(r.requestOptions.values?.[mark]).toBe("carried");
  });

  it("not a project, then the Ping: every request carries the options", async () => {
    const t = discovery({ project: false });
    const summary = await client(t.executor).recordings.summarize(ref(9), options);
    expect(summary.campfire_id).toBe(88);
    const paths = t.seen.map((r) => new URL(r.url).pathname);
    expect(paths.slice(0, 3)).toEqual([`/999/projects/${BUCKET}.json`, `/999/circles/${BUCKET}.json`, "/999/chats/88/lines/9.json"]);
    for (const r of t.seen) expect(r.requestOptions.values?.[mark]).toBe("carried");
  });

  it("on the SDK's own stack, a call with a signal, a cache policy, values or a caller Cache-Control discovers outside the shared cache; other headers share it", async () => {
    const projectReads = (t: ReturnType<typeof discovery>) =>
      t.seen.filter((r) => new URL(r.url).pathname === `/999/projects/${BUCKET}.json`).length;

    for (const own of [
      { signal: new AbortController().signal },
      { values: { [CACHE_POLICY]: "network-only" } },
      // Values may route to another identity in an app executor, and a caller
      // Cache-Control changes what a cache beneath may answer.
      { values: { [mark]: 1 } },
      { headers: { "Cache-Control": "no-cache" } },
      { headers: { "cache-control": "max-age=0", "X-Tag": "t" } },
    ] as RequestOptions[]) {
      const t = discovery({ project: false });
      const c = defaultStack(t);
      await c.recordings.summarize(ref(9), own);
      await c.recordings.summarize(ref(10));
      // The second call found the shared cache empty: the first call's loads never reached it.
      expect(projectReads(t)).toBe(2);
    }

    const t = discovery({ project: false });
    const c = defaultStack(t);
    await c.recordings.summarize(ref(9), { headers: { "X-Tag": "t" } });
    await c.recordings.summarize(ref(10));
    expect(projectReads(t)).toBe(1);
  });

  it("reused options choose the index by what they carry now", async () => {
    const t = discovery({ project: false });
    const c = defaultStack(t);
    const headers: Record<string, string> = { "X-Tag": "t" };
    const options: RequestOptions = { headers };
    await c.recordings.summarize(ref(9), options);
    // The app adds a Cache-Control to the same options and summarizes again.
    headers["Cache-Control"] = "no-cache";
    await c.recordings.summarize(ref(10), options);
    const projectReads = t.seen.filter((r) => new URL(r.url).pathname === `/999/projects/${BUCKET}.json`).length;
    expect(projectReads).toBe(2);
  });

  it("a call that sets configure, which can change who is asking, discovers outside the shared cache", async () => {
    const t = discovery({ project: false });
    // The default stack, the only one configure runs on.
    const c = defaultStack(t);
    await c.recordings.summarize(ref(9), { configure: (request) => { request.headers.set("Authorization", "Bearer other"); } });
    await c.recordings.summarize(ref(10));
    const projectReads = t.seen.filter((r) => new URL(r.url).pathname === `/999/projects/${BUCKET}.json`).length;
    expect(projectReads).toBe(2);
  });

  it("under an app executor no call shares the index, even with no options: the executor may choose the identity from its own state", async () => {
    // Two identities, chosen by state the SDK never sees: each one's dock lists
    // only its own Campfire, and only that Campfire holds the line for it.
    const docks: Record<string, number> = { a: 77, b: 88 };
    let current = "a";
    const seen: Array<[string, string]> = [];
    const executor: RequestExecutor = async (request) => {
      const who = current;
      const path = new URL(request.url).pathname.replace(/\.json$/, "");
      seen.push([who, path]);
      if (path === `/999/projects/${BUCKET}`) {
        return json({ id: BUCKET, dock: [{ id: docks[who], name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" }] });
      }
      const hit = path.match(/^\/999\/chats\/(\d+)\/lines\/(\d+)$/);
      if (hit && Number(hit[1]) === docks[who]) return json(line(Number(hit[2])));
      return notFound();
    };
    const c = client(executor);

    expect((await c.recordings.summarize(ref(9))).campfire_id).toBe(77);
    current = "b";
    expect((await c.recordings.summarize(ref(9))).campfire_id).toBe(88);
    expect(seen.filter(([who]) => who === "b").map(([, path]) => path))
      .toEqual([`/999/projects/${BUCKET}`, "/999/chats/88/lines/9"]);
  });
});

describe("an edit composite's read revalidates (SPEC §18 rule 7)", () => {
  /** An app cache that serves a GET from its store unless the request says Cache-Control: no-cache. */
  function appCache() {
    const store = new Map<string, unknown>();
    const origin: string[] = [];
    const puts: unknown[] = [];
    let serverTodo = { ...fixture("todos/get.json"), description: "<p>server, current</p>" };
    const executor: RequestExecutor = async (request) => {
      if (request.method === "GET") {
        const cached = store.get(request.url);
        if (cached !== undefined && request.headers.get("Cache-Control") !== "no-cache") return json(cached);
        origin.push(request.headers.get("Cache-Control") ?? "");
        store.set(request.url, serverTodo);
        return json(serverTodo);
      }
      const body = JSON.parse(new TextDecoder().decode(request.body!.source as Uint8Array));
      puts.push(body);
      serverTodo = { ...serverTodo, ...body };
      return json(serverTodo);
    };
    return { store, origin, puts, executor, setServer: (patch: Record<string, unknown>) => { serverTodo = { ...serverTodo, ...patch }; } };
  }

  it("the GET reaches the origin past an app cache, whatever the caller's policy, so the callback sees the current record", async () => {
    const app = appCache();
    const c = client(app.executor);
    await c.todos.get(1); // warms the app cache
    app.setServer({ description: "<p>changed elsewhere</p>" });
    const seen: Array<string | null> = [];
    const watching: RequestExecutor = (r) => {
      seen.push(r.method === "GET" ? r.headers.get("Cache-Control") : null);
      if (r.method === "GET") expect(r.requestOptions.values?.[CACHE_POLICY]).toBe("network-only");
      return app.executor(r);
    };
    let read = "";
    await client(watching).todos.edit(1, (t) => {
      read = t.description;
      t.content = "renamed";
    }, {
      headers: { "cache-control": "max-age=600", "X-Tag": "t" },
      values: { [CACHE_POLICY]: "cache-only" },
    });
    expect(seen[0]).toBe("no-cache");
    expect(app.origin.at(-1)).toBe("no-cache");
    expect(read).toBe("<p>changed elsewhere</p>");
    expect(app.puts).toEqual([{ content: "renamed" }]);
  });

  for (const [name, call] of [
    ["todos.edit", (c: ReturnType<typeof client>, o: RequestOptions) => c.todos.edit(1, (t) => { t.content = "x"; }, o)],
    ["todolists.edit", (c: ReturnType<typeof client>, o: RequestOptions) => c.todolists.edit(1, (l) => { l.name = "x"; }, o)],
    ["documents.edit", (c: ReturnType<typeof client>, o: RequestOptions) => c.documents.edit(1, (d) => { d.title = "x"; }, o)],
    ["schedules.updateEntry", (c: ReturnType<typeof client>, o: RequestOptions) => c.schedules.updateEntry(1069479400, { summary: "x" }, o)],
    ["schedules.editEntry", (c: ReturnType<typeof client>, o: RequestOptions) => c.schedules.editEntry(1069479400, (e) => { e.summary = "x"; }, o)],
  ] as const) {
    it(`${name}: the read sends no-cache under network-only; the write keeps the caller's headers under default`, async () => {
      const t = fixtureExecutor();
      await call(client(t.executor), { headers: { "Cache-Control": "max-age=600", "X-Tag": "t" }, values: { [CACHE_POLICY]: "cache-only" } });
      const [read, write] = t.seen;
      expect(read!.method).toBe("GET");
      expect(read!.headers.get("Cache-Control")).toBe("no-cache");
      expect(read!.headers.get("X-Tag")).toBe("t");
      expect(read!.requestOptions.values?.[CACHE_POLICY]).toBe("network-only");
      expect(write!.method).toBe("PUT");
      expect(write!.headers.get("X-Tag")).toBe("t");
      // The policy applies to GETs only: the write carries default.
      expect(write!.requestOptions.values?.[CACHE_POLICY]).toBe("default");
    });
  }

  it("cache-only on todos.edit: a network-only GET, then a PUT whose options carry default", async () => {
    const t = cachingExecutor(() => json(fixture("todos/get.json")));
    const seen: ExecutorRequest[] = [];
    const watching: RequestExecutor = (r) => {
      seen.push(r);
      return t.executor(r);
    };
    await client(watching).todos.edit(1, (t) => { t.content = "x"; }, { values: { [CACHE_POLICY]: "cache-only" } });
    expect(seen.map((r) => [r.method, r.requestOptions.values?.[CACHE_POLICY], r.headers.get("Cache-Control")])).toEqual([
      ["GET", "network-only", "no-cache"],
      ["PUT", "default", null],
    ]);
  });

  it("update makes no read: one PUT under the default policy", async () => {
    const t = fixtureExecutor();
    await client(t.executor).todos.update(1, { content: "x" }, { values: { [CACHE_POLICY]: "cache-only" } });
    expect(t.seen.map((r) => [r.method, r.requestOptions.values?.[CACHE_POLICY]])).toEqual([["PUT", "default"]]);
  });

  it("a read-only composite keeps the caller's policy", async () => {
    const t = fixtureExecutor();
    const comment = fixture("comments/get.json") as { id: number; bucket: { id: number } };
    await client(t.executor).recordings.summarize(
      { bucketId: comment.bucket.id, recordingId: comment.id, eventType: "comment.created" },
      { values: { [CACHE_POLICY]: "cache-only" } },
    );
    expect(t.seen[0]!.headers.get("Cache-Control")).toBe("only-if-cached");
  });
});

// ---------------------------------------------------------------------------
// observe (SPEC §17 "Reactive reads") over an executor's cache
// ---------------------------------------------------------------------------

async function collect<T>(iterable: AsyncIterable<Observed<T>>): Promise<{ emissions: Observed<T>[]; error?: unknown }> {
  const emissions: Observed<T>[] = [];
  try {
    for await (const e of iterable) emissions.push(e);
  } catch (error) {
    return { emissions, error };
  }
  return { emissions };
}

/**
 * A caching executor: stores only what a network-only read (Cache-Control: no-cache) brings back,
 * and answers only-if-cached from the store or with CacheMissError.
 */
function cachingExecutor(network: (request: ExecutorRequest) => Response | Promise<Response>) {
  const store = new Map<string, string>();
  const seen: ExecutorRequest[] = [];
  const executor: RequestExecutor = async (request) => {
    seen.push(request);
    if (request.headers.get("Cache-Control") === "only-if-cached") {
      const hit = store.get(request.url);
      if (hit === undefined) throw new CacheMissError();
      return json(JSON.parse(hit));
    }
    const response = await network(request);
    if (response.ok && request.headers.get("Cache-Control") === "no-cache") store.set(request.url, await response.clone().text());
    return response;
  };
  return { seen, store, executor };
}

describe("observe over an app executor's cache", () => {
  it("the first observe emits [network]; the second, after the network pass stored, emits [cache, network]", async () => {
    let n = 0;
    const t = cachingExecutor(() => json(project(1, `v${++n}`)));
    const c = client(t.executor);

    const first = await collect(c.observe((o) => c.projects.get(1, o)));
    expect(first.emissions.map((e) => [e.source, e.value.name])).toEqual([["network", "v1"]]);

    const second = await collect(c.observe((o) => c.projects.get(1, o)));
    expect(second.emissions.map((e) => [e.source, e.value.name, e.notModified])).toEqual([
      ["cache", "v1", false],
      ["network", "v2", false],
    ]);
    expect(t.seen.map((r) => r.headers.get("Cache-Control"))).toEqual(["only-if-cached", "no-cache", "only-if-cached", "no-cache"]);
    expect(t.seen.map((r) => r.requestOptions.values?.[CACHE_POLICY])).toEqual(["cache-only", "network-only", "cache-only", "network-only"]);
  });

  it("a network error after the cache emission keeps it and ends with the error", async () => {
    let n = 0;
    const t = cachingExecutor(() => (++n === 1 ? json(project(1)) : json({ error: "busy" }, { status: 503 })));
    const c = client(t.executor);
    await c.projects.get(1, { values: { [CACHE_POLICY]: "network-only" } });
    const { emissions, error } = await collect(c.observe((o) => c.projects.get(1, o)));
    expect(emissions.map((e) => e.source)).toEqual(["cache"]);
    expect(error).toBeInstanceOf(BasecampError);
  });

  it("passes the caller's options through with the policy replaced", async () => {
    const t = cachingExecutor(() => json(project(1)));
    const c = client(t.executor);
    await c.projects.get(1, { values: { [CACHE_POLICY]: "network-only" } });
    const mine = Symbol("mine");
    await collect(c.observe((o) => c.projects.get(1, o), { values: { [mine]: "kept", [CACHE_POLICY]: "cache-only" }, headers: { "X-Tag": "t" } }));
    expect(t.seen.slice(1).map((r) => [r.requestOptions.values?.[CACHE_POLICY], r.requestOptions.values?.[mine], r.headers.get("X-Tag")])).toEqual([
      ["cache-only", "kept", "t"],
      ["network-only", "kept", "t"],
    ]);
  });

  const hanging = (onAbort: () => void) =>
    cachingExecutor((request) =>
      new Promise<Response>((_, reject) => {
        request.signal!.addEventListener("abort", () => { onAbort(); reject(request.signal!.reason); });
      }),
    );

  it("leaving the loop after the cache emission aborts the network request in flight", async () => {
    let aborted = false;
    const t = hanging(() => { aborted = true; });
    t.store.set(`${BASE}/projects/1.json`, JSON.stringify(project(1)));
    const c = client(t.executor);
    const iterator = c.observe((o) => c.projects.get(1, o))[Symbol.asyncIterator]();
    expect((await iterator.next()).value?.source).toBe("cache");
    const pending = iterator.next();
    await new Promise((r) => setTimeout(r, 0));
    await iterator.return!();
    await expect(pending).rejects.toBeDefined();
    expect(aborted).toBe(true);
  });

  it("an AbortSignal in the options cancels the request in flight", async () => {
    let aborted = false;
    const t = hanging(() => { aborted = true; });
    t.store.set(`${BASE}/projects/1.json`, JSON.stringify(project(1)));
    const c = client(t.executor);
    const controller = new AbortController();
    const result = collect(c.observe((o) => c.projects.get(1, o), { signal: controller.signal }));
    await new Promise((r) => setTimeout(r, 10));
    controller.abort();
    const { emissions, error } = await result;
    expect(emissions.map((e) => e.source)).toEqual(["cache"]);
    expect(error).toBeDefined();
    expect(aborted).toBe(true);
  });

  it("without an executor there is no cache pass", async () => {
    const seen: Request[] = [];
    const fetch = async (request: Request) => {
      seen.push(request);
      const r = json(project(1));
      Object.defineProperty(r, "url", { value: request.url });
      return r;
    };
    const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch, enableRetry: false });
    const { emissions } = await collect(c.observe((o) => c.projects.get(1, o)));
    expect(emissions.map((e) => e.source)).toEqual(["network"]);
    expect(seen).toHaveLength(1);
  });
});

describe("cache policy without an SDK store", () => {
  function scripted(responses: Response[]) {
    const seen: Array<{ headers: Record<string, string>; options: RequestOptions | undefined }> = [];
    let i = 0;
    const fetch = async (request: Request) => {
      const headers: Record<string, string> = {};
      request.headers.forEach((v, k) => { headers[k] = v; });
      const { requestOptionsFor } = await import("../src/index.js");
      seen.push({ headers, options: requestOptionsFor(request) });
      const r = responses[i++]!;
      Object.defineProperty(r, "url", { value: request.url });
      return r;
    };
    return { seen, fetch };
  }
  const plain = (fetch: (r: Request) => Promise<Response>) =>
    createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch, enableRetry: false });
  const cacheOnly: RequestOptions = { values: { [CACHE_POLICY]: "cache-only" } };
  const networkOnly: RequestOptions = { values: { [CACHE_POLICY]: "network-only" } };

  it("cacheOnly sets Cache-Control: only-if-cached and the transport sees the key", async () => {
    const t = scripted([json(project(1))]);
    await plain(t.fetch).projects.get(1, cacheOnly);
    expect(t.seen[0]!.headers["cache-control"]).toBe("only-if-cached");
    expect(t.seen[0]!.options?.values?.[CACHE_POLICY]).toBe("cache-only");
  });

  it("networkOnly sets Cache-Control: no-cache, on every page of a walk", async () => {
    const t = scripted([
      json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
      json([project(2)]),
    ]);
    await plain(t.fetch).projects.list(undefined, networkOnly);
    expect(t.seen.map((s) => s.headers["cache-control"])).toEqual(["no-cache", "no-cache"]);
  });

  it("a caller Cache-Control header wins", async () => {
    const t = scripted([json(project(1))]);
    await plain(t.fetch).projects.get(1, { ...cacheOnly, headers: { "Cache-Control": "max-age=60" } });
    expect(t.seen[0]!.headers["cache-control"]).toBe("max-age=60");
  });

  it("default sets no Cache-Control", async () => {
    const t = scripted([json(project(1))]);
    await plain(t.fetch).projects.get(1);
    expect(t.seen[0]!.headers["cache-control"]).toBeUndefined();
  });

  it("a 504 to cache-only is cache_miss and is not retried", async () => {
    let n = 0;
    const fetch = async (request: Request) => {
      n++;
      const r = new Response(null, { status: 504 });
      Object.defineProperty(r, "url", { value: request.url });
      return r;
    };
    const c = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch });
    const error = await failure(c.projects.get(1, cacheOnly));
    expect((error as BasecampError).code).toBe("cache_miss");
    expect(n).toBe(1);
  });
});

describe("observe's cancellation (review of #1143)", () => {
  it("an abort during the cache pass ends the stream; no network pass starts", async () => {
    const controller = new AbortController();
    const seen: ExecutorRequest[] = [];
    const c = client(async (request) => {
      seen.push(request);
      controller.abort();
      throw controller.signal.reason;
    });
    const iterator = c.observe((o) => c.projects.get(1, o), { signal: controller.signal })[Symbol.asyncIterator]();
    const error = await iterator.next().then(() => undefined, (e: unknown) => e);
    expect(error).toBe(controller.signal.reason);
    expect(seen.map((r) => r.headers.get("Cache-Control"))).toEqual(["only-if-cached"]);
  });

  it("a network answer arriving after return() is not emitted (a rejection, if any, is the abort)", async () => {
    let release!: () => void;
    const held = new Promise<void>((resolve) => { release = resolve; });
    const c = client(async (request) => {
      if (request.headers.get("Cache-Control") === "only-if-cached") throw new CacheMissError();
      await held; // ignores the abort, as an executor may
      return json(project(1));
    });
    const iterator = c.observe((o) => c.projects.get(1, o))[Symbol.asyncIterator]();
    const pending = iterator.next();
    await new Promise((resolve) => setImmediate(resolve));
    await iterator.return!();
    release();
    const result = await pending.then((r) => r, () => ({ done: true, value: undefined }));
    expect(result.done).toBe(true);
  });
});

// ---------------------------------------------------------------------------
// Revalidated responses (SPEC §13): an executor's notModified
// ---------------------------------------------------------------------------

describe("revalidated responses (SPEC §13)", () => {
  /** onRequestEnd's [status, fromCache] for each execute. */
  function ends() {
    const seen: Array<[number, boolean]> = [];
    const hooks: BasecampHooks = { onRequestEnd: (_info, result) => { seen.push([result.statusCode, result.fromCache]); } };
    return { seen, hooks };
  }

  describe("markNotModified and isNotModified", () => {
    it("marks the same response, invisibly, and reads it back", () => {
      const response = json(project(1));
      expect(isNotModified(response)).toBe(false);
      expect(markNotModified(response)).toBe(response);
      expect(isNotModified(response)).toBe(true);
      expect(Object.keys(response)).toEqual([]);
      // Marking twice is harmless.
      expect(isNotModified(markNotModified(response))).toBe(true);
    });

    it("is a shared symbol, so another copy of the SDK reads the same mark", () => {
      const response = markNotModified(json(project(1)));
      expect((response as unknown as Record<symbol, unknown>)[Symbol.for("@37signals/basecamp.notModified")]).toBe(true);
    });

    it("rides on the response, not on a clone or a rebuilt one", () => {
      const response = markNotModified(json(project(1)));
      expect(isNotModified(response.clone())).toBe(false);
      expect(isNotModified(new Response(response.body, response))).toBe(false);
    });
  });

  describe("the request hooks report it as fromCache", () => {
    it("on a GET answered 2xx", async () => {
      const { seen, hooks } = ends();
      const c = client(async () => markNotModified(json(project(1))), { hooks });
      await c.projects.get(1);
      expect(seen).toEqual([[200, true]]);
    });

    it("on a walk's follow-up page, which the client finalizes itself", async () => {
      const { seen, hooks } = ends();
      const c = client(async (r) =>
        new URL(r.url).searchParams.get("page") === "2"
          ? markNotModified(json([project(2)]))
          : json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } }),
        { hooks },
      );
      const projects = await c.projects.list();
      expect(projects.map((p) => p.id)).toEqual([1, 2]);
      expect(seen).toEqual([[200, false], [200, true]]);
    });

    it("on a download's hop 1, which the download finalizes itself", async () => {
      const { seen, hooks } = ends();
      const c = client(async () => markNotModified(new Response("png", { status: 200, headers: { "Content-Type": "image/png" } })), { hooks });
      await c.downloadURL(`${BASE}/blobs/abc/download/file.png`);
      expect(seen).toEqual([[200, true]]);
    });

    it("not without the flag", async () => {
      const { seen, hooks } = ends();
      await client(async () => json(project(1)), { hooks }).projects.get(1);
      expect(seen).toEqual([[200, false]]);
    });

    it("not on a mutation, whatever the flag", async () => {
      const { seen, hooks } = ends();
      const c = client(async () => markNotModified(json(project(1), { status: 201 })), { hooks });
      await c.projects.create({ name: "P" });
      expect(seen).toEqual([[201, false]]);
    });

    it("not on a GET answered outside 2xx, whatever the flag", async () => {
      const { seen, hooks } = ends();
      const c = client(async () => markNotModified(json({ error: "gone" }, { status: 404 })), { hooks });
      expect((await failure(c.projects.get(1)) as BasecampError).code).toBe("not_found");
      expect(seen).toEqual([[404, false]]);
    });

    it("a returned 304 stays api_error, whatever the flag", async () => {
      const { seen, hooks } = ends();
      const c = client(async () => markNotModified(new Response(null, { status: 304 })), { hooks });
      const error = await failure(c.projects.get(1)) as BasecampError;
      expect([error.code, error.httpStatus]).toEqual(["api_error", 304]);
      expect(seen).toEqual([[304, false]]);
    });
  });

  describe("observe counts it as the store's 304", () => {
    /** Network answers for project 1, in turn; a "304" is the stored 200, flagged. */
    const answering = (...answers: Array<"200" | "304">) => {
      let n = 0;
      return cachingExecutor(() => {
        const answer = answers[Math.min(n++, answers.length - 1)];
        return answer === "304" ? markNotModified(json(project(1))) : json(project(1));
      });
    };

    it("a network pass whose GET came back flagged is notModified", async () => {
      const t = answering("200", "304");
      const c = client(t.executor);
      await c.projects.get(1, { values: { [CACHE_POLICY]: "network-only" } });
      const { emissions } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions.map((e) => [e.source, e.notModified])).toEqual([["cache", false], ["network", true]]);
    });

    it("a client the executor calls with the forwarded options is not counted toward the pass", async () => {
      const t = answering("200", "304");
      const inner = client(async () => json(project(1)));
      const signals: Array<AbortSignal | undefined> = [];
      const c = client(async (r) => {
        signals.push(r.signal);
        // A fresh GET through another client, handed this request's options.
        await inner.projects.get(2, r.requestOptions);
        return t.executor(r);
      });
      await c.projects.get(1, { values: { [CACHE_POLICY]: "network-only" } });
      const { emissions } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions.map((e) => [e.source, e.notModified])).toEqual([["cache", false], ["network", true]]);
      expect(signals.at(-1)).toBeInstanceOf(AbortSignal);
    });

    it("a fresh answer is not", async () => {
      const t = answering("200");
      const c = client(t.executor);
      const { emissions } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions.map((e) => [e.source, e.notModified])).toEqual([["network", false]]);
    });

    it("one unflagged GET among flagged ones makes the pass not notModified", async () => {
      let n = 0;
      const c = client(async (r) => {
        if (r.headers.get("Cache-Control") === "only-if-cached") throw new CacheMissError();
        n++;
        return markNotModified(json(project(r.url.includes("/2") ? 2 : 1)));
      });
      const both = (o: RequestOptions) => Promise.all([c.projects.get(1, o), c.projects.get(2, o)]);
      expect((await collect(c.observe(both))).emissions.map((e) => e.notModified)).toEqual([true]);

      const mixed = client(async (r) => {
        if (r.headers.get("Cache-Control") === "only-if-cached") throw new CacheMissError();
        return r.url.includes("/2") ? json(project(2)) : markNotModified(json(project(1)));
      });
      const read = (o: RequestOptions) => Promise.all([mixed.projects.get(1, o), mixed.projects.get(2, o)]);
      expect((await collect(mixed.observe(read))).emissions.map((e) => e.notModified)).toEqual([false]);
      expect(n).toBe(2);
    });

    it("a read that sent nothing is not notModified", async () => {
      const c = client(async () => markNotModified(json(project(1))));
      const { emissions } = await collect(c.observe(async () => "nothing sent"));
      expect(emissions.map((e) => [e.source, e.notModified])).toEqual([["cache", false], ["network", false]]);
    });
  });
});

// ---------------------------------------------------------------------------
// The executor's own errors are the app's (SPEC §13)
// ---------------------------------------------------------------------------

/** An app's own error type, which no SDK code can recognise. */
class AppOffline extends Error {
  constructor(readonly detail = "offline") {
    super(`app: ${detail}`);
    this.name = "AppOffline";
  }
}

/** An executor that throws `thrown` for every request whose path matches `when`, and answers the rest from `otherwise`. */
function throwing(thrown: unknown, when: RegExp = /./, otherwise?: (request: ExecutorRequest) => Response | Promise<Response>) {
  const seen: ExecutorRequest[] = [];
  const executor: RequestExecutor = async (request) => {
    seen.push(request);
    if (when.test(new URL(request.url).pathname) || !otherwise) throw thrown;
    return otherwise(request);
  };
  return { seen, executor };
}

function endHooks() {
  const ends: Array<Error | undefined> = [];
  const operationEnds: Array<Error | undefined> = [];
  const hooks: BasecampHooks = {
    onRequestEnd: (_info, result) => { ends.push(result.error); },
    onOperationEnd: (_info, result) => { operationEnds.push(result.error); },
  };
  return { ends, operationEnds, hooks };
}

describe("the executor's own errors pass through (SPEC §13)", () => {
  it("a get surfaces the same instance, its own stack and cause untouched; onRequestEnd and onOperationEnd see it too", async () => {
    const root = new Error("socket closed");
    const thrown = new AppOffline();
    Object.defineProperty(thrown, "cause", { value: root });
    const stack = thrown.stack;
    const { ends, operationEnds, hooks } = endHooks();
    const t = throwing(thrown);
    const error = await failure(client(t.executor, { hooks }).projects.get(1));
    expect(error).toBe(thrown);
    expect(error).not.toBeInstanceOf(BasecampError);
    expect((error as Error).cause).toBe(root);
    expect((error as Error).stack).toBe(stack);
    expect((error as Error).message).toBe("app: offline");
    expect(ends).toEqual([thrown]);
    expect(ends[0]).toBe(thrown);
    expect(operationEnds[0]).toBe(thrown);
    expect(t.seen).toHaveLength(1);
  });

  it("an Error from another realm is the same instance to the caller and the hooks", async () => {
    const thrown = runInNewContext('new Error("from another realm")') as Error;
    expect(thrown instanceof Error).toBe(false);
    const { ends, operationEnds, hooks } = endHooks();
    const t = throwing(thrown);
    expect(await failure(client(t.executor, { hooks }).projects.get(1))).toBe(thrown);
    expect(ends[0]).toBe(thrown);
    expect(operationEnds[0]).toBe(thrown);
  });

  it("a mutation, a raw-body upload and a multipart upload surface the same instance", async () => {
    for (const call of [
      (c: ReturnType<typeof client>) => c.projects.create({ name: "x" }),
      (c: ReturnType<typeof client>) => c.attachments.create(new Uint8Array([1]), "image/png", "a.png"),
      (c: ReturnType<typeof client>) => c.account.updateAccountLogo(new Blob([new Uint8Array([1])], { type: "image/png" }), "logo.png"),
    ]) {
      const thrown = new AppOffline();
      const { ends, hooks } = endHooks();
      const t = throwing(thrown);
      expect(await failure(call(client(t.executor, { hooks })))).toBe(thrown);
      expect(ends).toEqual([thrown]);
      expect(ends[0]).toBe(thrown);
      expect(t.seen).toHaveLength(1);
    }
  });

  it("a walk's second page surfaces the same instance, as does onRequestEnd for that page", async () => {
    const thrown = new AppOffline("page 2");
    const { ends, hooks } = endHooks();
    let n = 0;
    const executor: RequestExecutor = async () => {
      if (++n === 1) return json([project(1)], { headers: { Link: `<${BASE}/projects.json?page=2>; rel="next"` } });
      throw thrown;
    };
    expect(await failure(client(executor, { hooks }).projects.list())).toBe(thrown);
    expect(ends).toEqual([undefined, thrown]);
    expect(ends[1]).toBe(thrown);
  });

  it("a thrown non-Error value reaches the caller as it is; the hook gets an Error carrying it", async () => {
    for (const call of [
      (c: ReturnType<typeof client>) => c.projects.get(1),
      (c: ReturnType<typeof client>) => c.account.updateAccountLogo(new Blob([new Uint8Array([1])], { type: "image/png" }), "logo.png"),
    ]) {
      const { ends, operationEnds, hooks } = endHooks();
      const error = await failure(call(client(throwing("offline").executor, { hooks })));
      expect(error).toBe("offline");
      expect(ends).toHaveLength(1);
      expect(ends[0]).toBeInstanceOf(Error);
      expect(ends[0]!.cause).toBe("offline");
      expect(operationEnds).toHaveLength(1);
      expect(operationEnds[0]).toBeInstanceOf(Error);
      expect(operationEnds[0]!.cause).toBe("offline");
    }
  });

  it("a thrown value String() cannot render reaches the caller as it is; the hooks get an Error whose cause is it", async () => {
    const unrenderables = [
      Object.create(null) as object,
      { toString() { throw new Error("no text"); } },
      { [Symbol.toPrimitive]() { throw new Error("no primitive"); } },
    ];
    for (const value of unrenderables) {
      for (const call of [
        (c: ReturnType<typeof client>) => c.projects.get(1),
        (c: ReturnType<typeof client>) => c.account.updateAccountLogo(new Blob([new Uint8Array([1])], { type: "image/png" }), "logo.png"),
      ]) {
        const { ends, operationEnds, hooks } = endHooks();
        expect(await failure(call(client(throwing(value).executor, { hooks })))).toBe(value);
        expect(ends).toHaveLength(1);
        expect(ends[0]).toBeInstanceOf(Error);
        expect(ends[0]!.cause).toBe(value);
        expect(ends[0]!.message).toMatch(/cannot be rendered/);
        expect(operationEnds[0]!.cause).toBe(value);
      }
      // And with no hooks at all, the value still arrives as itself.
      expect(await failure(client(throwing(value).executor).projects.get(1))).toBe(value);
    }
  });

  it("the defined outcomes still map: CacheMissError, TimeoutError and AbortSignal.timeout's DOMException", async () => {
    const miss = await failure(client(throwing(new CacheMissError()).executor).projects.get(1));
    expect((miss as BasecampError).code).toBe("cache_miss");
    for (const timeout of [new TimeoutError(), new DOMException("timed out", "TimeoutError")]) {
      const { ends, hooks } = endHooks();
      const error = await failure(client(throwing(timeout).executor, { hooks }).projects.get(1));
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("network");
      expect((error as BasecampError).retryable).toBe(true);
      expect((error as BasecampError).cause).toBe(timeout);
      expect(ends[0]).toBe(error);
    }
  });

  it("an AbortError DOMException, and a BasecampError the executor throws, pass as they are", async () => {
    const abort = new DOMException("aborted", "AbortError");
    expect(await failure(client(throwing(abort).executor).projects.get(1))).toBe(abort);
    const verdict = new BasecampError("auth_required", "app could not refresh");
    expect(await failure(client(throwing(verdict).executor).projects.get(1))).toBe(verdict);
  });

  it("an executor that resolves to something other than a Response is still the SDK's network error", async () => {
    const executor = (async () => ({ status: 200 })) as unknown as RequestExecutor;
    const error = await failure(client(executor).projects.get(1));
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).cause).toBeInstanceOf(TypeError);
  });

  it("a download's hop 1 keeps the opaque projection: the fixed network error, never the executor's instance", async () => {
    const thrown = new AppOffline(`${BASE}/blobs/abc/download/file.png?signature=secret`);
    const { ends, hooks } = endHooks();
    const error = await failure(client(throwing(thrown).executor, { hooks }).downloadURL(`${BASE}/blobs/abc/download/file.png`));
    expect(error).toBeInstanceOf(BasecampError);
    expect(error).not.toBe(thrown);
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).cause).not.toBe(thrown);
    expect((error as BasecampError).message).not.toContain("secret");
    expect(ends).toHaveLength(1);
    expect(ends[0]).toBe(error);
  });

  describe("a wrapped defaultExecutor still fails a send with the SDK's network error", () => {
    it("a transport failure", async () => {
      const cause = new TypeError("fetch failed");
      const sdk = defaultExecutor({ accessToken: "tok", enableRetry: false, fetch: async () => { throw cause; } });
      const logged: string[] = [];
      const c = client(async (request) => { logged.push(request.operation.operation); return sdk(request); });
      const error = await failure(c.projects.get(1));
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("network");
      expect((error as BasecampError).retryable).toBe(true);
      expect((error as BasecampError).cause).toBe(cause);
      expect(logged).toEqual(["GetProject"]);
    });

    it("a credential that fails to apply is the auth strategy's own error, as from a client with no executor", async () => {
      const cause = new Error("keychain locked");
      const sdk = defaultExecutor({ auth: { authenticate: async () => { throw cause; } }, fetch: async () => json(project(1)) });
      expect(await failure(client((request) => sdk(request)).projects.get(1))).toBe(cause);
      const executorless = createBasecampClient({ accountId: "999", baseUrl: BASE, auth: { authenticate: async () => { throw cause; } }, fetch: async () => json(project(1)) });
      expect(await failure(executorless.projects.get(1))).toBe(cause);
    });

    it("an auth strategy's timeout-shaped DOMException reads as §13's Timeout through a wrapping executor, as any executor's would", async () => {
      // SPEC §13: the client reads an executor's throw by its shape and cannot
      // tell, from outside, whose code inside threw it.
      const thrown = new DOMException("token fetch timed out", "TimeoutError");
      let sends = 0;
      const sdk = defaultExecutor({ auth: { authenticate: async () => { throw thrown; } }, fetch: async () => { sends++; return json(project(1)); } });
      let rejected: unknown;
      const wrapper = async (request: ExecutorRequest) => { try { return await sdk(request); } catch (e) { rejected = e; throw e; } };
      const error = await failure(client(wrapper).projects.get(1));
      // The default executor hands the strategy's own value on; it is the client
      // that reads its shape, not a send failure the executor wrapped.
      expect(rejected).toBe(thrown);
      expect((error as BasecampError).code).toBe("network");
      expect((error as BasecampError).retryable).toBe(true);
      expect((error as BasecampError).message).not.toContain("failed to send");
      expect((error as BasecampError).cause).toBe(thrown);
      expect(sends).toBe(0);
      // The control: the same shape thrown by the transport beneath is §13's Timeout.
      const timing = defaultExecutor({ accessToken: "tok", enableRetry: false, fetch: async () => { throw new DOMException("slow", "TimeoutError"); } });
      expect((await failure(client((request) => timing(request)).projects.get(1)) as BasecampError).code).toBe("network");
    });

    it("an auth rejection that lands after the deadline is still the auth strategy's own error", async () => {
      const cause = new Error("vault unreachable");
      const sdk = defaultExecutor({
        enableRetry: false,
        requestTimeoutMs: 10,
        auth: { authenticate: async () => { await new Promise((r) => setTimeout(r, 40)); throw cause; } },
        fetch: async () => json(project(1)),
      });
      expect(await failure(client((request) => sdk(request)).projects.get(1))).toBe(cause);
    });

    it("a configure that throws is its own error, unwrapped", async () => {
      const thrown = new Error("configure broke");
      let sends = 0;
      const sdk = defaultExecutor({ accessToken: "tok", fetch: async () => { sends++; return json(project(1)); } });
      const request = {
        url: `${BASE}/projects/1.json`, method: "GET", headers: new Headers(), body: null, signal: undefined,
        operation: { service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false },
        idempotent: true, requestOptions: { configure: () => { throw thrown; } },
      } as unknown as ExecutorRequest;
      await expect(sdk(request)).rejects.toBe(thrown);
      expect(sends).toBe(0);
    });

    it("a configure that raises the deadline's own abort is this executor's timeout", async () => {
      const sdk = defaultExecutor({
        enableRetry: false,
        requestTimeoutMs: 10,
        auth: { authenticate: async (headers: Headers) => { await new Promise((r) => setTimeout(r, 40)); headers.set("Authorization", "Bearer tok"); } },
        fetch: async () => json(project(1)),
      });
      const request = {
        url: `${BASE}/projects/1.json`, method: "GET", headers: new Headers(), body: null, signal: undefined,
        operation: { service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false },
        idempotent: true,
        requestOptions: { configure: (built: Request) => { built.signal.throwIfAborted(); return built; } },
      } as unknown as ExecutorRequest;
      await expect(sdk(request)).rejects.toBeInstanceOf(TimeoutError);
    });

    it("a typed outcome its fetch throws (CacheMissError, TimeoutError) survives for the client to map, wrapped or as the executor itself", async () => {
      for (const wrap of [false, true]) {
        const miss = new CacheMissError();
        const missing = defaultExecutor({ accessToken: "tok", enableRetry: false, fetch: async () => { throw miss; } });
        const missError = await failure(client(wrap ? (request) => missing(request) : missing).projects.get(1));
        expect((missError as BasecampError).code).toBe("cache_miss");
        expect((missError as BasecampError).retryable).toBe(false);
        expect((missError as BasecampError).cause).toBe(miss);

        const timeout = new TimeoutError();
        const timing = defaultExecutor({ accessToken: "tok", enableRetry: false, fetch: async () => { throw timeout; } });
        const timeoutError = await failure(client(wrap ? (request) => timing(request) : timing).projects.get(1));
        expect((timeoutError as BasecampError).code).toBe("network");
        expect((timeoutError as BasecampError).retryable).toBe(true);
        expect((timeoutError as BasecampError).cause).toBe(timeout);
        expect((timeoutError as BasecampError).message).toBe("The request executor timed out");
      }
    });

    it("a fetch rejecting with a value String() cannot render is still its network error, the value as the cause's cause", async () => {
      const value = Object.create(null) as object;
      const sdk = defaultExecutor({ accessToken: "tok", enableRetry: false, fetch: async () => { throw value; } });
      const error = await failure(client((request) => sdk(request)).projects.get(1));
      expect((error as BasecampError).code).toBe("network");
      expect(((error as BasecampError).cause as Error).cause).toBe(value);
    });

    it("its timeout is still a retryable network error, and the caller's cancellation still unwrapped", async () => {
      const hang: (request: Request) => Promise<Response> = (request) =>
        new Promise((_, reject) => { request.signal.addEventListener("abort", () => reject(request.signal.reason)); });
      const timed = defaultExecutor({ accessToken: "tok", enableRetry: false, requestTimeoutMs: 10, fetch: hang });
      const timeout = await failure(client((request) => timed(request)).projects.get(1));
      expect((timeout as BasecampError).code).toBe("network");
      expect((timeout as BasecampError).retryable).toBe(true);

      const sdk = defaultExecutor({ accessToken: "tok", enableRetry: false, fetch: hang });
      const controller = new AbortController();
      const pending = failure(client((request) => sdk(request)).projects.get(1, { signal: controller.signal }));
      await new Promise((r) => setTimeout(r, 0));
      controller.abort();
      const cancelled = await pending;
      expect(cancelled).not.toBeInstanceOf(BasecampError);
      expect((cancelled as Error).name).toBe("AbortError");
    });
  });

  describe("through every hand-written composite", () => {
    const comment = fixture("comments/get.json") as { id: number; bucket: { id: number } };
    const composites: Array<[string, (c: ReturnType<typeof client>) => Promise<unknown>]> = [
      ["todos.update", (c) => c.todos.update(1, { content: "x" })],
      ["todos.edit", (c) => c.todos.edit(1, (t) => { t.content = "x"; })],
      ["todolists.update", (c) => c.todolists.update(1, { name: "x" })],
      ["todolists.edit", (c) => c.todolists.edit(1, (l) => { l.name = "x"; })],
      ["documents.update", (c) => c.documents.update(1, { title: "x" })],
      ["documents.edit", (c) => c.documents.edit(1, (d) => { d.title = "x"; })],
      ["cards.update", (c) => c.cards.update(1, { title: "x" })],
      ["schedules.updateEntry", (c) => c.schedules.updateEntry(1069479400, { summary: "x" })],
      ["schedules.editEntry", (c) => c.schedules.editEntry(1069479400, (e) => { e.summary = "x"; })],
      ["comments.expandMentions", (c) => c.comments.expandMentions("<div>hi</div>", [1, 2])],
      ["comments.createWithMentions", (c) => c.comments.createWithMentions(1, "<div>hi</div>", [1])],
      ["uploads.download", (c) => c.uploads.download(1)],
      ["recordings.summarize", (c) => c.recordings.summarize({ bucketId: comment.bucket.id, recordingId: comment.id, eventType: "comment.created" })],
    ];
    // Each composite's first request throws, then (where it has one) its write.
    for (const [name, call] of composites) {
      for (const stage of ["first request", "write"] as const) {
        it(`${name}: the ${stage} throwing`, async () => {
          const thrown = new AppOffline(name);
          const fixtures = fixtureExecutor();
          let sent = 0;
          const executor: RequestExecutor = async (request) => {
            if (stage === "first request" && sent++ === 0) throw thrown;
            if (stage === "write" && request.method !== "GET") throw thrown;
            return fixtures.executor(request);
          };
          const outcome = await call(client(executor)).then(() => "resolved", (error: unknown) => error);
          // A read-only composite has no write to throw.
          if (stage === "write" && outcome === "resolved") return;
          expect(outcome).toBe(thrown);
        });
      }
    }

    // summarize's Campfire discovery reads a 404 as "not here" and moves on;
    // the app's own error at each of those reads must stop it, as itself.
    const BUCKET = comment.bucket.id;
    const chatRef = { bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" };
    const discovery = (project: boolean, throwAt: RegExp, thrown: unknown) =>
      throwing(thrown, throwAt, (request) => {
        const path = new URL(request.url).pathname.replace(/\.json$/, "");
        if (path === `/999/projects/${BUCKET}`) {
          return project
            ? json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" }] })
            : json({ error: "Record not found" }, { status: 404 });
        }
        if (path === `/999/circles/${BUCKET}`) return json({ id: BUCKET, title: "Crew", room_url: `${BASE}/buckets/${BUCKET}/chats/88.json`, people: [] });
        if (path === "/999/chats") return json([{ id: 78, title: "Other", bucket: { id: BUCKET, name: "P", type: "Project" } }]);
        return json({ error: "Record not found" }, { status: 404 });
      });
    for (const [label, project, at] of [
      ["the project read", true, new RegExp(`/projects/${BUCKET}`)],
      ["the Ping read after a 404 project", false, new RegExp(`/circles/${BUCKET}`)],
      ["a line read in a candidate Campfire", true, /\/chats\/77\/lines\//],
      ["the Campfire listing", true, /\/chats(\.json)?$/],
    ] as const) {
      it(`recordings.summarize discovery: ${label} throwing`, async () => {
        const thrown = new AppOffline(label);
        const t = discovery(project, at, thrown);
        expect(await failure(client(t.executor).recordings.summarize(chatRef))).toBe(thrown);
      });
    }
  });

  describe("reactive reads", () => {
    it("observe: a throw on the cache pass is no cache emission; on the network pass it ends the stream as itself", async () => {
      const thrown = new AppOffline();
      const t = throwing(thrown);
      const c = client(t.executor);
      const { emissions, error } = await collect(c.observe((o) => c.projects.get(1, o)));
      expect(emissions).toEqual([]);
      expect(error).toBe(thrown);
      expect(t.seen.map((r) => r.requestOptions.values?.[CACHE_POLICY])).toEqual(["cache-only", "network-only"]);
    });

    it("observePages: the network pass's error is the same instance", async () => {
      const thrown = new AppOffline();
      const c = client(throwing(thrown).executor);
      let error: unknown;
      try {
        for await (const _ of c.observePages((continuation, o) => c.projects.listPage({ continuation }, o))) { /* none */ }
      } catch (e) {
        error = e;
      }
      expect(error).toBe(thrown);
    });
  });
});
