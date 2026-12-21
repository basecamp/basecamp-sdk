/**
 * Read-your-writes tokens and idempotency keys at the edges review found
 * (SPEC §13 "Capture", "Support, per origin", "Probe on ambiguity", "Retry"):
 * which answers are captured and read for key support, a configure that
 * touches the key, the SDK's own network errors on a keyed create, and the
 * default executor's lost create.
 */
import { describe, it, expect } from "vitest";
import {
  BasecampError,
  CACHE_POLICY,
  FRESHNESS_MODE,
  NotConfirmedError,
  TimeoutError,
  createBasecampClient,
  defaultExecutor,
  markNotModified,
  type ExecutorRequest,
} from "../src/index.js";
import { Consistency } from "../src/fresh-after.js";
import { createDownloadURL } from "../src/download.js";

const BASE = "https://3.basecampapi.com/999";
const TODO = { id: 7, content: "t" };
const UUID_V7 = /^"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"$/;
const HONOURED = { "Idempotency-Key-Honored": "?1" };

type Reply = { status?: number; headers?: Record<string, string>; body?: unknown } | "network";

function fakeServer(replies: Reply[]) {
  const sent: Request[] = [];
  const fetch = async (request: Request): Promise<Response> => {
    sent.push(request);
    const reply = replies.shift() ?? {};
    if (reply === "network") throw new TypeError("fetch failed");
    const status = reply.status ?? 200;
    return new Response(status === 204 || status === 304 ? null : JSON.stringify(reply.body ?? TODO), {
      status,
      headers: { "Content-Type": "application/json", ...reply.headers },
    });
  };
  return { fetch, sent };
}

function clientOver(replies: Reply[], options: { enableRetry?: boolean } = {}) {
  const server = fakeServer(replies);
  const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: server.fetch, ...options });
  return { client, sent: server.sent };
}

type Client = ReturnType<typeof clientOver>["client"];

const create = (client: Client, options?: Parameters<Client["todos"]["create"]>[2]) =>
  client.todos.create(1, { content: "t" }, options);

const failure = (promise: Promise<unknown>) => promise.then(() => undefined, (e: unknown) => e);

const CREATE = "POST /999/todolists/1/todos.json";
const paths = (sent: Request[]) => sent.map((r) => `${r.method} ${new URL(r.url).pathname}`);

describe("a cache-only answer says nothing about the origin", () => {
  it("under an executor, a cache-only answer's Idempotency-Key-Honored does not undo a withdrawal", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      // The create's 2xx withdraws support; every read answers with an old ?1.
      return request.method === "POST"
        ? Response.json(TODO, { status: 201 })
        : Response.json({ id: 1, name: "P" }, { headers: HONOURED });
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await client.projects.get(1, { values: { [CACHE_POLICY]: "cache-only" } });
    await client.projects.get(1, { headers: { "Cache-Control": "only-if-cached" } });
    await create(client);
    expect(seen[3]!.method).toBe("POST");
    expect(seen[3]!.idempotent).toBe(false);
    // A networked read's ?1 still counts.
    await client.projects.get(1);
    await create(client);
    expect(seen[5]!.idempotent).toBe(true);
  });

  it("on the SDK's own stack, a cache-only answer's Idempotency-Key-Honored does not undo a withdrawal", async () => {
    const { client, sent } = clientOver([{ status: 201 }, { headers: HONOURED, body: { id: 1 } }, "network", {}]);
    await create(client);
    await client.projects.get(1, { values: { [CACHE_POLICY]: "cache-only" } });
    const error = await failure(create(client));
    // Not honoured: the lost answer is not resent.
    expect(paths(sent).filter((p) => p === CREATE)).toHaveLength(2);
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).retryable).toBe(false);
  });

  it("an executor's revalidated 200 withdraws no key support", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      if (request.method === "POST") return Response.json(TODO, { status: 201, headers: HONOURED });
      return markNotModified(Response.json({ id: 1, name: "P" }));
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await client.projects.get(1);
    await create(client);
    expect(seen[2]!.idempotent).toBe(true);
  });
});

describe("every received attempt is captured", () => {
  it("a retried write's token survives a final answer without one", async () => {
    const { client, sent } = clientOver([
      { status: 503, headers: { "Fresh-After": "v1.first", "Retry-After": "1" } },
      { body: { id: 1, name: "P" } },
    ]);
    await client.projects.update(1, { name: "P" });
    expect(sent).toHaveLength(2);
    expect(client.freshAfter.tokens()).toEqual(["v1.first"]);
  }, 10_000);

  it("a download's retried hop 1 keeps its token; with no request options too; storage is never read", async () => {
    const consistency = new Consistency(BASE);
    const hop1: Reply[] = [
      { status: 503, headers: { "Fresh-After": "v1.hop1" } },
      { status: 302, headers: { Location: "https://storage.example.test/file?sig=1" } },
    ];
    const api = fakeServer(hop1);
    const download = createDownloadURL({
      authStrategy: { authenticate: async (headers) => { headers.set("Authorization", "Bearer tok"); } },
      userAgent: "test",
      baseUrl: BASE,
      requestTimeoutMs: 30_000,
      enableRetry: true,
      retryBaseDelayMs: 1,
      consistency,
      fetch: api.fetch,
      signedDownloadFetch: async () => new Response("file", { headers: { "Fresh-After": "v1.storage" } }),
    });
    const result = await download(`${BASE}/blobs/abc/download/file.txt`);
    expect(await new Response(result.body).text()).toBe("file");
    expect(api.sent).toHaveLength(2);
    expect(consistency.jar.tokens()).toEqual(["v1.hop1"]);
  });
});

describe("the support probe", () => {
  it("is read for key support only: its Fresh-After never reaches the jar", async () => {
    const { client, sent } = clientOver(["network", { headers: { "Fresh-After": "v1.probe", ...HONOURED }, body: { id: 1 } }, { status: 201 }]);
    client.freshAfter.absorb("v1.write");
    await create(client);
    expect(paths(sent)).toEqual([CREATE, "GET /999/my/profile.json", CREATE]);
    expect(client.freshAfter.tokens()).toEqual(["v1.write"]);
  }, 10_000);
});

describe("a configure that touches the key", () => {
  const honoured = (replies: Reply[]) => clientOver([{ status: 201, headers: HONOURED }, ...replies]);

  it("one that removes it: the create is not resent, and its error carries no key", async () => {
    const { client, sent } = honoured(["network", { status: 201 }]);
    await create(client);
    const error = await failure(create(client, { configure: (r) => { r.headers.delete("Idempotency-Key"); } }));
    expect(sent).toHaveLength(2);
    expect(sent[1]!.headers.has("Idempotency-Key")).toBe(false);
    expect((error as { idempotencyKey?: string }).idempotencyKey).toBeUndefined();
  });

  it("one that changes it: a 503 is not retried, and the error carries the key sent", async () => {
    const { client, sent } = honoured([{ status: 503, headers: HONOURED, body: { error: "later" } }, { status: 201 }]);
    await create(client);
    const error = await failure(create(client, { configure: (r) => { r.headers.set("Idempotency-Key", '"changed"'); } }));
    expect(sent).toHaveLength(2);
    expect((error as BasecampError).httpStatus).toBe(503);
    expect((error as BasecampError).idempotencyKey).toBe('"changed"');
  });

  it("one that changes it on a client that doesn't know yet: a lost answer is not probed for", async () => {
    const { client, sent } = clientOver(["network", { headers: HONOURED, body: { id: 1 } }, { status: 201 }]);
    const error = await failure(create(client, { configure: (r) => { r.headers.set("Idempotency-Key", '"changed"'); } }));
    expect(paths(sent)).toEqual([CREATE]);
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).retryable).toBe(false);
    expect((error as BasecampError).idempotencyKey).toBe('"changed"');
  });

  // A configure that keeps the key on attempt 1 and touches it on attempt 2.
  const onRetry = (touch: (headers: Headers) => void) => {
    let calls = 0;
    return (r: Request) => { if (++calls > 1) touch(r.headers); };
  };

  for (const [name, touch] of [
    ["changes", (h: Headers) => h.set("Idempotency-Key", '"changed"')],
    ["removes", (h: Headers) => h.delete("Idempotency-Key")],
  ] as const) {
    it(`one that ${name} it only on the retry: the retry is never sent, and attempt 1's lost answer surfaces with its key`, async () => {
      const { client, sent } = honoured(["network", { status: 201 }]);
      await create(client);
      const error = await failure(create(client, { configure: onRetry(touch) }));
      expect(paths(sent).filter((p) => p === CREATE)).toHaveLength(2);
      expect((error as BasecampError).code).toBe("network");
      expect((error as BasecampError).retryable).toBe(false);
      expect((error as BasecampError).idempotencyKey).toBe(sent[1]!.headers.get("Idempotency-Key"));
    }, 10_000);

    it(`one that ${name} it only on the retry: attempt 1's 503 surfaces, its body and key kept`, async () => {
      const { client, sent } = honoured([
        { status: 503, headers: { ...HONOURED, "Retry-After": "1" }, body: { error: "later" } },
        { status: 201 },
      ]);
      await create(client);
      const error = await failure(create(client, { configure: onRetry(touch) }));
      expect(paths(sent).filter((p) => p === CREATE)).toHaveLength(2);
      expect((error as BasecampError).httpStatus).toBe(503);
      expect((error as BasecampError).message).toContain("later");
      expect((error as BasecampError).idempotencyKey).toBe(sent[1]!.headers.get("Idempotency-Key"));
    }, 10_000);
  }

  it("one that leaves it alone, or a caller's own key header, still retries", async () => {
    const { client, sent } = honoured([
      { status: 503, headers: { ...HONOURED, "Retry-After": "1" }, body: { error: "later" } },
      { status: 201 },
      { status: 503, headers: { ...HONOURED, "Retry-After": "1" }, body: { error: "later" } },
      { status: 201 },
    ]);
    await create(client);
    await create(client, { configure: (r) => { r.headers.set("X-Trace", "1"); } });
    await create(client, { headers: { "Idempotency-Key": '"mine"' } });
    expect(sent).toHaveLength(5);
    expect(sent[1]!.headers.get("Idempotency-Key")).toBe(sent[2]!.headers.get("Idempotency-Key"));
    expect(sent[3]!.headers.get("Idempotency-Key")).toBe('"mine"');
    expect(sent[4]!.headers.get("Idempotency-Key")).toBe('"mine"');
  }, 10_000);
});

describe("a caller's own only-if-cached", () => {
  it("is cache-only: no token sent or captured, and require fails it", async () => {
    const { client, sent } = clientOver(
      [{ headers: { "Fresh-After": "v1.write" } }, { headers: { "Fresh-After": "v1.stored", Freshness: "fresh" } }],
      { enableRetry: false },
    );
    await client.projects.update(1, { name: "P" });
    const error = await failure(
      client.projects.get(1, { headers: { "Cache-Control": "only-if-cached" }, values: { [FRESHNESS_MODE]: "require" } }),
    );
    expect(error).toBeInstanceOf(NotConfirmedError);
    expect((error as NotConfirmedError).freshness).toBe("unknown");
    expect(sent[1]!.headers.has("Fresh-After")).toBe(false);
    expect(client.freshAfter.tokens()).toEqual(["v1.write"]);
  });
});

describe("a configure's own only-if-cached", () => {
  it("is cache-only: the store's answer is not captured, says nothing of key support, and require fails it", async () => {
    // The create's 2xx without the header withdraws support; the read's answer,
    // a store's under only-if-cached, carries a token, fresh and ?1.
    const { client, sent } = clientOver(
      [
        { status: 201, headers: { "Fresh-After": "v1.write" } },
        { headers: { "Fresh-After": "v1.stored", Freshness: "fresh", ...HONOURED }, body: { id: 1, name: "P" } },
        "network",
        { status: 201 },
      ],
    );
    await create(client);
    const error = await failure(client.projects.get(1, {
      configure: (r) => { r.headers.set("Cache-Control", "only-if-cached"); },
      values: { [FRESHNESS_MODE]: "require" },
    }));
    expect(sent[1]!.headers.get("Cache-Control")).toBe("only-if-cached");
    expect(error).toBeInstanceOf(NotConfirmedError);
    expect((error as NotConfirmedError).freshness).toBe("unknown");
    expect(client.freshAfter.tokens()).toEqual(["v1.write"]);
    // Support stays withdrawn: a lost create is neither resent nor probed for,
    // where an honoured origin would have resent it.
    const lost = await failure(create(client));
    expect(paths(sent).slice(2)).toEqual([CREATE]);
    expect((lost as BasecampError).code).toBe("network");
  }, 10_000);
});

describe("the SDK's own network error on a keyed create, under an executor", () => {
  it("an executor's timeout is not retryable and carries the key; a read's stays retryable", async () => {
    const executor = async () => { throw new TimeoutError(); };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    const created = (await failure(create(client))) as BasecampError;
    expect(created.code).toBe("network");
    expect(created.retryable).toBe(false);
    expect(created.idempotencyKey).toMatch(UUID_V7);
    const read = (await failure(client.projects.get(1))) as BasecampError;
    expect(read.code).toBe("network");
    expect(read.retryable).toBe(true);
  });

  it("a resolution to something other than a Response is not retryable and carries the key", async () => {
    const executor = (async () => "nope") as unknown as Parameters<typeof createBasecampClient>[0]["executor"];
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    const created = (await failure(create(client))) as BasecampError;
    expect(created.code).toBe("network");
    expect(created.retryable).toBe(false);
    expect(created.idempotencyKey).toMatch(UUID_V7);
  });

  it("the app's own network error passes as it is", async () => {
    const own = new BasecampError("network", "mine", { retryable: true });
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor: async () => { throw own; } });
    const created = await failure(create(client));
    expect(created).toBe(own);
    expect(own.retryable).toBe(true);
  });
});

describe("NotConfirmedError", () => {
  it("exits 7, as api_error does", () => {
    const error = new NotConfirmedError("stale", 200);
    expect(error.exitCode).toBe(7);
    expect(error.exitCode).toBe(new BasecampError("api_error", "x").exitCode);
  });
});

describe("the default executor's lost create", () => {
  it("resends a create built while its origin honours keys, under the same key", async () => {
    const server = fakeServer([{ status: 201, headers: HONOURED }, "network", { status: 201 }]);
    const executor = defaultExecutor({ accessToken: "tok", fetch: server.fetch, baseUrl: BASE });
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await create(client);
    expect(server.sent).toHaveLength(3);
    expect(server.sent[1]!.headers.get("Idempotency-Key")).toBe(server.sent[2]!.headers.get("Idempotency-Key"));
  }, 10_000);

  it("a create built before its origin honours keys is sent once, and fails not retryable, carrying its key", async () => {
    const server = fakeServer(["network", {}]);
    const executor = defaultExecutor({ accessToken: "tok", fetch: server.fetch, baseUrl: BASE });
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    const error = (await failure(create(client))) as BasecampError;
    expect(server.sent).toHaveLength(1);
    expect(error.code).toBe("network");
    expect(error.retryable).toBe(false);
    expect(error.idempotencyKey).toBe(server.sent[0]!.headers.get("Idempotency-Key"));
  });

  const keyedCreate = (configure: ((r: Request) => void) | undefined): ExecutorRequest => ({
    operation: { service: "Todos", operation: "CreateTodo", resourceType: "todo", isMutation: true },
    method: "POST",
    url: `${BASE}/todolists/1/todos.json`,
    headers: new Headers({ "Idempotency-Key": '"k1"', "Content-Type": "application/json" }),
    body: null,
    idempotent: true,
    retryPolicy: { maxAttempts: 3, baseDelayMs: 1, backoff: "constant", retryOn: [503] },
    requestOptions: configure ? { configure } : {},
    signal: undefined,
  });
  const onRetry = (touch: (headers: Headers) => void) => {
    let calls = 0;
    return (r: Request) => { if (++calls > 1) touch(r.headers); };
  };

  for (const [name, touch] of [
    ["changes", (h: Headers) => h.set("Idempotency-Key", '"changed"')],
    ["removes", (h: Headers) => h.delete("Idempotency-Key")],
  ] as const) {
    it(`a configure that ${name} the key only on the retry: one POST, and attempt 1's lost answer with its key`, async () => {
      const server = fakeServer(["network", { status: 201 }]);
      const executor = defaultExecutor({ accessToken: "tok", fetch: server.fetch, baseUrl: BASE });
      const error = (await failure(executor(keyedCreate(onRetry(touch))))) as BasecampError;
      expect(server.sent).toHaveLength(1);
      expect(error.code).toBe("network");
      expect(error.retryable).toBe(false);
      expect(error.idempotencyKey).toBe('"k1"');
    });

    it(`a configure that ${name} the key only on the retry: one POST, and attempt 1's 503`, async () => {
      const server = fakeServer([{ status: 503, body: { error: "later" } }, { status: 201 }]);
      const executor = defaultExecutor({ accessToken: "tok", fetch: server.fetch, baseUrl: BASE });
      const response = (await executor(keyedCreate(onRetry(touch))));
      expect(server.sent).toHaveLength(1);
      expect(response.status).toBe(503);
      expect(await response.json()).toEqual({ error: "later" });
    });
  }

  it("a configure that removes the key on attempt 1: sent once, its error carrying no key", async () => {
    const server = fakeServer(["network", { status: 201 }]);
    const executor = defaultExecutor({ accessToken: "tok", fetch: server.fetch, baseUrl: BASE });
    const error = (await failure(executor(keyedCreate((r) => { r.headers.delete("Idempotency-Key"); })))) as BasecampError;
    expect(server.sent).toHaveLength(1);
    expect(error.code).toBe("network");
    expect(error.idempotencyKey).toBeUndefined();
  });

  it("a read's failure to send stays retryable, carrying no key", async () => {
    const executor = defaultExecutor({ accessToken: "tok", fetch: fakeServer(["network", "network", "network"]).fetch, baseUrl: BASE, enableRetry: false });
    const error = (await failure(executor({
      operation: { service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false },
      method: "GET",
      url: `${BASE}/projects/1.json`,
      headers: new Headers(),
      body: null,
      idempotent: true,
      retryPolicy: { maxAttempts: 1, baseDelayMs: 1, backoff: "exponential", retryOn: [] },
      requestOptions: {},
      signal: undefined,
    }))) as BasecampError;
    expect(error.code).toBe("network");
    expect(error.retryable).toBe(true);
    expect(error.idempotencyKey).toBeUndefined();
  });
});
