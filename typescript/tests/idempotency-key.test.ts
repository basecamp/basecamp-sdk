/**
 * Idempotency keys (SPEC §13 "Idempotency Keys", §7 Gate 2): the UUIDv7 the
 * SDK mints and when, the caller's key, what the client learns about its
 * origin's support, the probe, the refusals, and the key on errors, on the
 * SDK's own stack and under an app executor.
 */
import { describe, it, expect } from "vitest";
import {
  BasecampError,
  OutcomeUnknownError,
  createBasecampClient,
  defaultExecutor,
  type ExecutorRequest,
} from "../src/index.js";
import { isCarriableIdempotencyKey, mintIdempotencyKey } from "../src/fresh-after.js";

const BASE = "https://3.basecampapi.com/999";
const TODO = { id: 7, content: "t" };
const UUID_V7 = /^"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"$/;
const HONOURED = { "Idempotency-Key-Honored": "?1" };

type Reply =
  | { status?: number; headers?: Record<string, string>; body?: unknown }
  | "network"
  | Error
  | "hang";

function fakeServer(replies: Reply[]) {
  const sent: Request[] = [];
  const fetch = async (request: Request): Promise<Response> => {
    sent.push(request);
    const reply = replies.shift() ?? {};
    if (reply === "network") throw new TypeError("fetch failed");
    if (reply instanceof Error) throw reply;
    if (reply === "hang") {
      return new Promise((_, reject) => {
        request.signal.addEventListener("abort", () => reject(request.signal.reason), { once: true });
      });
    }
    const status = reply.status ?? 201;
    return new Response(status === 204 || status === 304 ? null : JSON.stringify(reply.body ?? TODO), {
      status,
      headers: { "Content-Type": "application/json", ...reply.headers },
    });
  };
  return { fetch, sent };
}

function clientOver(replies: Reply[], options: { enableRetry?: boolean; requestTimeoutMs?: number } = {}) {
  const server = fakeServer(replies);
  const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: server.fetch, ...options });
  return { client, sent: server.sent };
}

type Client = ReturnType<typeof clientOver>["client"];

const create = (client: Client, headers?: Record<string, string>) =>
  client.todos.create(1, { content: "t" }, headers ? { headers } : undefined);

const failure = (promise: Promise<unknown>) => promise.then(() => undefined, (e: unknown) => e);

const paths = (sent: Request[]) => sent.map((r) => `${r.method} ${new URL(r.url).pathname}`);
const PROBE = "GET /999/my/profile.json";
const CREATE = "POST /999/todolists/1/todos.json";

const refusal = (status: number, code: string, headers: Record<string, string> = HONOURED): Reply => ({
  status,
  headers,
  body: { error: "Idempotency refusal", code },
});

describe("minted keys", () => {
  it("is a quoted lowercase UUIDv7 whose first 48 bits are the injected clock's milliseconds", () => {
    const now = 0x0190f3c27b1e;
    const key = mintIdempotencyKey(now, (bytes) => bytes.fill(0xff));
    expect(key).toMatch(UUID_V7);
    // 48-bit time, then version 7 over 12 random bits, variant 10 over 62.
    expect(key).toBe('"0190f3c2-7b1e-7fff-bfff-ffffffffffff"');
    const zero = mintIdempotencyKey(now, (bytes) => bytes.fill(0));
    expect(zero).toBe('"0190f3c2-7b1e-7000-8000-000000000000"');
    const hex = key.slice(1, -1).replaceAll("-", "");
    expect(parseInt(hex.slice(0, 12), 16)).toBe(now);
  });

  it("asks for exactly ten random bytes and keeps the clock out of them", () => {
    let asked = 0;
    mintIdempotencyKey(1, (bytes) => { asked = bytes.length; });
    expect(asked).toBe(10);
    expect(mintIdempotencyKey(1, (bytes) => bytes.fill(0))).toBe('"00000000-0001-7000-8000-000000000000"');
  });

  it("a create carries a fresh UUIDv7 minted at its send, new on every call", async () => {
    const { client, sent } = clientOver([{}, {}]);
    const before = Date.now();
    await create(client);
    await create(client);
    const after = Date.now();
    const keys = sent.map((r) => r.headers.get("Idempotency-Key")!);
    for (const key of keys) {
      expect(key).toMatch(UUID_V7);
      const ms = parseInt(key.slice(1, -1).replaceAll("-", "").slice(0, 12), 16);
      expect(ms).toBeGreaterThanOrEqual(before);
      expect(ms).toBeLessThanOrEqual(after);
    }
    expect(keys[0]).not.toBe(keys[1]);
  });

  it("no key on a GET, a PUT, or a POST the operation declares idempotent", async () => {
    const { client, sent } = clientOver([{ status: 200 }, { status: 200 }, { status: 204 }]);
    await client.todos.get(7);
    await client.projects.update(1, { name: "P" });
    await client.todos.complete(7);
    expect(sent.map((r) => r.headers.has("Idempotency-Key"))).toEqual([false, false, false]);
  });

  it("is one key across every retry of the call", async () => {
    const { client, sent } = clientOver([{ status: 200, headers: HONOURED }, { status: 503 }, "network", {}]);
    await client.projects.get(1);
    await create(client);
    expect(paths(sent.slice(1))).toEqual([CREATE, CREATE, CREATE]);
    const keys = sent.slice(1).map((r) => r.headers.get("Idempotency-Key"));
    expect(new Set(keys).size).toBe(1);
    expect(keys[0]).toMatch(UUID_V7);
  }, 10_000);
});

describe("a caller's key", () => {
  it("is sent exactly as given, quoted or bare", async () => {
    const { client, sent } = clientOver([{}, {}]);
    await create(client, { "Idempotency-Key": '"persisted-1"' });
    await create(client, { "Idempotency-Key": "00000000-0000-4000-8000-000000000002" });
    expect(sent[0]!.headers.get("Idempotency-Key")).toBe('"persisted-1"');
    expect(sent[1]!.headers.get("Idempotency-Key")).toBe("00000000-0000-4000-8000-000000000002");
  });

  it("no header can carry is refused as usage before anything is sent, on any request", async () => {
    const { client, sent } = clientOver([{}, {}]);
    for (const bad of ["", "x".repeat(258), "tab\tin", "café", "del\u007f"]) {
      const error = await failure(create(client, { "Idempotency-Key": bad }));
      expect(error, JSON.stringify(bad)).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("usage");
    }
    const onRead = await failure(client.todos.get(7, { headers: { "Idempotency-Key": "x".repeat(258) } }));
    expect((onRead as BasecampError).code).toBe("usage");
    expect(sent).toHaveLength(0);
  });

  it("what a header can carry: 1 to 257 characters, each 0x20 to 0x7E", () => {
    expect(isCarriableIdempotencyKey("a")).toBe(true);
    expect(isCarriableIdempotencyKey('"a"')).toBe(true);
    expect(isCarriableIdempotencyKey('with " and \\')).toBe(true);
    expect(isCarriableIdempotencyKey("~".repeat(257))).toBe(true);
    expect(isCarriableIdempotencyKey("~".repeat(258))).toBe(false);
    expect(isCarriableIdempotencyKey("")).toBe(false);
    expect(isCarriableIdempotencyKey("café")).toBe(false);
    expect(isCarriableIdempotencyKey("nul\u0000")).toBe(false);
  });
});

describe("support, per origin", () => {
  it("Idempotency-Key-Honored: ?1 at any status makes the origin honoured, for every operation", async () => {
    const { client, sent } = clientOver([
      { status: 422, headers: HONOURED, body: { error: "invalid" } },
      { status: 503 },
      { status: 201, body: { id: 1, name: "P" } },
    ]);
    await failure(client.people.me());
    // Learned from a GET's 422, applied to another operation's create.
    await client.projects.create({ name: "P" });
    expect(sent).toHaveLength(3);
  }, 10_000);

  it("a 2xx without the header withdraws it: the next create is attempted once and not probed", async () => {
    const { client, sent } = clientOver([{ status: 200, headers: HONOURED }, { status: 200 }, "network", {}]);
    await client.projects.get(1);
    await client.projects.get(1);
    const error = await failure(create(client));
    expect((error as BasecampError).code).toBe("network");
    expect(paths(sent)).toEqual(["GET /999/projects/1.json", "GET /999/projects/1.json", CREATE]);
  });

  it("an error status without the header changes nothing", async () => {
    const { client, sent } = clientOver([{ status: 200, headers: HONOURED }, { status: 404, body: { error: "gone" } }, { status: 503 }, {}]);
    await client.projects.get(1);
    await failure(client.projects.get(2));
    await create(client);
    expect(sent).toHaveLength(4);
  }, 10_000);

  it("a 304 with the header makes it honoured; one without doesn't withdraw it", async () => {
    // Read beneath the ETag store, which turns each 304 into the stored 200.
    const server = fakeServer([
      { status: 200, headers: { ETag: '"e1"' }, body: { id: 1, name: "P" } },
      { status: 304, headers: { ETag: '"e1"', ...HONOURED } },
      { status: 304, headers: { ETag: '"e1"' } },
      { status: 503 },
      {},
    ]);
    const withStore = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: server.fetch, enableCache: true });
    await withStore.projects.get(1); // 200: not honoured
    await withStore.projects.get(1); // 304 + ?1: honoured
    await withStore.projects.get(1); // 304 alone: still honoured
    await withStore.todos.create(1, { content: "t" }); // 503 retried
    expect(paths(server.sent)).toEqual([...Array(3).fill("GET /999/projects/1.json"), CREATE, CREATE]);
    expect(server.sent[1]!.headers.get("If-None-Match")).toBe('"e1"');
  }, 10_000);

  it("is not learned from another origin", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      const response = Response.json(TODO, { status: 201, headers: HONOURED });
      Object.defineProperty(response, "url", { value: "https://elsewhere.example.com/todos.json" });
      return response;
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await create(client);
    expect(seen[1]!.idempotent).toBe(false);
    expect(seen[1]!.retryPolicy.maxAttempts).toBe(1);
  });

  it("is per client: another client starts unknown", async () => {
    const first = clientOver([{ status: 200, headers: HONOURED }]);
    await first.client.projects.get(1);
    const second = clientOver([{ status: 503 }, {}]);
    await failure(create(second.client));
    expect(second.sent).toHaveLength(1);
  });
});

describe("the probe", () => {
  it("is sent once, carries no Fresh-After, key or caller header, and a silent answer ends the create", async () => {
    const { client, sent } = clientOver(["network", { status: 200, body: { id: 1, name: "Me" } }, {}]);
    client.freshAfter.absorb("tok-1");
    const error = await failure(create(client, { "X-Trace": "abc" }));
    expect(paths(sent)).toEqual([CREATE, PROBE]);
    const probe = sent[1]!;
    expect(probe.headers.has("Fresh-After")).toBe(false);
    expect(probe.headers.has("Idempotency-Key")).toBe(false);
    expect(probe.headers.has("X-Trace")).toBe(false);
    expect(probe.headers.get("Authorization")).toBe("Bearer tok");
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).idempotencyKey).toBe(sent[0]!.headers.get("Idempotency-Key"));
  });

  it("one that advertises resends the create under the same key, counting the failed attempt", async () => {
    const lost = clientOver(["network", { status: 200, headers: HONOURED, body: { id: 1 } }, "network", {}]);
    await create(lost.client);
    expect(paths(lost.sent)).toEqual([CREATE, PROBE, CREATE, CREATE]);
    expect(lost.sent[3]!.headers.get("Idempotency-Key")).toBe(lost.sent[0]!.headers.get("Idempotency-Key"));
  }, 10_000);

  it("a probe that itself fails is discarded, and the call probes no more; the next call may", async () => {
    const { client, sent } = clientOver(["network", "network", "network", { status: 503 }]);
    const first = await failure(create(client));
    expect((first as BasecampError).code).toBe("network");
    expect(paths(sent)).toEqual([CREATE, PROBE]);
    // Support is still unknown: the next create's lost answer probes again; its 503 ends it.
    const second = await failure(create(client));
    expect(paths(sent)).toEqual([CREATE, PROBE, CREATE, PROBE]);
    expect((second as BasecampError).code).toBe("network");
  });

  it("is not sent for any status (a 5xx is an answer), or a failure to connect", async () => {
    for (const reply of [{ status: 500 }, { status: 502 }, { status: 504 }, { status: 503 }, { status: 429, headers: { "Retry-After": "0" } }, { status: 422, body: { error: "x" } }]) {
      const { client, sent } = clientOver([reply, {}]);
      await failure(create(client));
      expect(paths(sent), JSON.stringify(reply)).toEqual([CREATE]);
    }
    const refused = new TypeError("fetch failed", { cause: Object.assign(new Error("connect ECONNREFUSED"), { code: "ECONNREFUSED" }) });
    const { client, sent } = clientOver([refused, {}]);
    const error = await failure(create(client));
    expect(paths(sent)).toEqual([CREATE]);
    expect((error as BasecampError).code).toBe("network");
  });

  it("runs under the call's whole-call timeout: a hanging probe ends at the create's budget, not its own", async () => {
    // The create's answer is lost 800 ms into a 1000 ms budget; the probe then
    // hangs. Under its own fresh timeout it would run to ~1800 ms.
    const sent: Request[] = [];
    const fetch = async (request: Request): Promise<Response> => {
      sent.push(request);
      return new Promise((_, reject) => {
        const timer = sent.length === 1 ? setTimeout(() => reject(new TypeError("fetch failed")), 800) : undefined;
        request.signal.addEventListener("abort", () => { clearTimeout(timer); reject(request.signal.reason); }, { once: true });
      });
    };
    const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch, requestTimeoutMs: 1000 });
    const started = performance.now();
    const error = await failure(create(client));
    const elapsed = performance.now() - started;
    expect(paths(sent)).toEqual([CREATE, PROBE]);
    expect(elapsed).toBeLessThan(1500);
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).idempotencyKey).toBe(sent[0]!.headers.get("Idempotency-Key"));
  });

  it("is one attempt: a probe answered 503 is not retried", async () => {
    const { client, sent } = clientOver(["network", { status: 503 }, { status: 200 }, {}]);
    await failure(create(client));
    expect(paths(sent)).toEqual([CREATE, PROBE]);
  });

  it("is not sent while support is known", async () => {
    const { client, sent } = clientOver([{ status: 200 }, "network", {}]);
    await client.projects.get(1);
    await failure(create(client));
    expect(paths(sent)).toEqual(["GET /999/projects/1.json", CREATE]);
  });

  it("is not sent when the call cannot resend: retry disabled", async () => {
    const { client, sent } = clientOver(["network", {}], { enableRetry: false });
    await failure(create(client));
    expect(paths(sent)).toEqual([CREATE]);
  });

  it("is never sent under an app executor", async () => {
    let calls = 0;
    const executor = async () => {
      calls++;
      throw new TypeError("fetch failed");
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    const error = await failure(create(client));
    expect(calls).toBe(1);
    expect(error).toBeInstanceOf(TypeError);
  });
});

describe("refusals", () => {
  it("a 409 idempotency_in_progress on an honoured origin is retried; a plain 409 is final", async () => {
    const { client, sent } = clientOver([
      { status: 200, headers: HONOURED },
      refusal(409, "idempotency_in_progress", { ...HONOURED, "Retry-After": "1" }),
      {},
      { status: 409, headers: HONOURED, body: { error: "Conflict" } },
    ]);
    await client.projects.get(1);
    await create(client);
    expect(sent[1]!.headers.get("Idempotency-Key")).toBe(sent[2]!.headers.get("Idempotency-Key"));
    const error = await failure(create(client));
    expect((error as BasecampError).httpStatus).toBe(409);
    expect(error).not.toBeInstanceOf(OutcomeUnknownError);
    expect(sent).toHaveLength(4);
  }, 10_000);

  for (const [status, code] of [[409, "idempotency_outcome_unknown"], [409, "idempotency_unreplayable"], [410, "idempotency_key_expired"]] as const) {
    it(`a ${status} ${code} is the outcome-unknown error, carrying the key it sent`, async () => {
      const { client, sent } = clientOver([{ status: 200, headers: HONOURED }, refusal(status, code), {}]);
      await client.projects.get(1);
      const error = await failure(create(client));
      expect(error).toBeInstanceOf(OutcomeUnknownError);
      expect(error).toBeInstanceOf(BasecampError);
      const unknown = error as OutcomeUnknownError;
      expect(unknown.idempotencyKey).toBe(sent[1]!.headers.get("Idempotency-Key"));
      expect(unknown.idempotencyKey).toMatch(UUID_V7);
      expect(unknown.httpStatus).toBe(status);
      expect(unknown.retryable).toBe(false);
      expect(unknown.exitCode).toBe(7);
      expect(unknown.code).toBe("api_error");
      expect(unknown.name).toBe("OutcomeUnknownError");
      expect(sent).toHaveLength(2);
    });
  }

  it("a refusal code on a request that carried no key maps as any status", async () => {
    const { client } = clientOver([refusal(410, "idempotency_key_expired")]);
    const error = await failure(client.projects.get(1));
    expect(error).not.toBeInstanceOf(OutcomeUnknownError);
    expect((error as BasecampError).idempotencyKey).toBeUndefined();
  });

  it("a 400 idempotency_unsupported resends a minted key's create once without it, never retried", async () => {
    const { client, sent } = clientOver([refusal(400, "idempotency_unsupported"), { status: 503 }, {}]);
    const error = await failure(create(client));
    expect(paths(sent)).toEqual([CREATE, CREATE]);
    expect(sent[0]!.headers.get("Idempotency-Key")).toMatch(UUID_V7);
    expect(sent[1]!.headers.has("Idempotency-Key")).toBe(false);
    expect(await sent[1]!.text()).toBe(JSON.stringify({ content: "t" }));
    // The resend's 503 is its answer, though the origin honours keys: it is not retried.
    expect((error as BasecampError).httpStatus).toBe(503);
    expect((error as BasecampError).idempotencyKey).toBeUndefined();
  });

  it("the keyless resend happens with retry disabled too", async () => {
    const { client, sent } = clientOver([refusal(400, "idempotency_unsupported"), {}], { enableRetry: false });
    await create(client);
    expect(sent.map((r) => r.headers.has("Idempotency-Key"))).toEqual([true, false]);
  });

  it("a caller's key refused as unsupported fails as any 400", async () => {
    const { client, sent } = clientOver([refusal(400, "idempotency_unsupported"), {}]);
    const error = await failure(create(client, { "Idempotency-Key": '"mine"' }));
    expect((error as BasecampError).code).toBe("validation");
    expect((error as BasecampError).idempotencyKey).toBe('"mine"');
    expect(sent).toHaveLength(1);
  });
});

describe("the key on other errors", () => {
  it("a create's status error keeps its code and gains the key; other requests' errors carry none", async () => {
    const { client, sent } = clientOver([{ status: 200 }, { status: 422, body: { error: "bad" } }, { status: 404, body: { error: "nope" } }]);
    await client.projects.get(1);
    const error = await failure(create(client, { "Idempotency-Key": '"k-1"' }));
    expect((error as BasecampError).code).toBe("validation");
    expect((error as BasecampError).idempotencyKey).toBe('"k-1"');
    expect((error as BasecampError).toJSON()).toMatchObject({ idempotencyKey: '"k-1"' });
    const read = await failure(client.projects.get(2));
    expect((read as BasecampError).code).toBe("not_found");
    expect((read as BasecampError).idempotencyKey).toBeUndefined();
    expect(sent).toHaveLength(3);
  });

  it("a create's lost answer is the network error carrying the key, its cause kept, not retryable", async () => {
    const { client, sent } = clientOver([{ status: 200 }, "network"]);
    await client.projects.get(1);
    const error = await failure(create(client));
    expect(error).toBeInstanceOf(BasecampError);
    const network = error as BasecampError;
    expect(network.code).toBe("network");
    expect(network.retryable).toBe(false);
    expect(network.idempotencyKey).toBe(sent[1]!.headers.get("Idempotency-Key"));
    expect(network.cause).toBeInstanceOf(TypeError);
  });

  it("retries exhausted on an honoured origin: the last 503 carries the key", async () => {
    const { client, sent } = clientOver([{ status: 200, headers: HONOURED }, { status: 503 }, { status: 503 }, { status: 503 }]);
    await client.projects.get(1);
    const error = await failure(create(client));
    expect(sent).toHaveLength(4);
    expect((error as BasecampError).httpStatus).toBe(503);
    expect((error as BasecampError).idempotencyKey).toBe(sent[3]!.headers.get("Idempotency-Key"));
  }, 20_000);

  it("the client's timeout is a lost answer carrying the key; the caller's cancellation passes as it is", async () => {
    const timed = clientOver([{ status: 200 }, "hang"], { requestTimeoutMs: 50 });
    await timed.client.projects.get(1);
    const error = await failure(create(timed.client));
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).idempotencyKey).toBe(timed.sent[1]!.headers.get("Idempotency-Key"));

    // The caller cancels once the create is in flight, from the transport.
    const controller = new AbortController();
    const cancelledSent: Request[] = [];
    const cancelled = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: BASE,
      fetch: (request) => {
        cancelledSent.push(request);
        const pending = new Promise<Response>((_, reject) => {
          request.signal.addEventListener("abort", () => reject(request.signal.reason), { once: true });
        });
        controller.abort(new Error("stop"));
        return pending;
      },
    });
    const reason = await failure(cancelled.todos.create(1, { content: "t" }, { signal: controller.signal }));
    expect(reason).not.toBeInstanceOf(BasecampError);
    expect(cancelledSent).toHaveLength(1);
  });
});

describe("under an app executor", () => {
  it("a create is idempotent only when built while the origin honours keys, then carries its declared retry block", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      return Response.json(TODO, { status: 201, headers: HONOURED });
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await create(client);
    expect(seen[0]!.headers.get("Idempotency-Key")).toMatch(UUID_V7);
    expect(seen[0]!.idempotent).toBe(false);
    expect(seen[0]!.retryPolicy.maxAttempts).toBe(1);
    expect(seen[1]!.idempotent).toBe(true);
    expect(seen[1]!.retryPolicy).toMatchObject({ maxAttempts: 3, retryOn: [429, 503] });
    expect(seen[1]!.headers.get("Idempotency-Key")).not.toBe(seen[0]!.headers.get("Idempotency-Key"));
  });

  it("a refused minted key is handed to the executor once more without it; its error carries the key", async () => {
    const seen: ExecutorRequest[] = [];
    const replies: Response[] = [
      Response.json({ error: "Idempotency refusal", code: "idempotency_unsupported" }, { status: 400 }),
      Response.json(TODO, { status: 201 }),
      Response.json({ error: "bad" }, { status: 422 }),
    ];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      return replies.shift()!;
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    expect(seen).toHaveLength(2);
    expect(seen[1]!.headers.has("Idempotency-Key")).toBe(false);
    expect(seen[1]!.idempotent).toBe(false);
    expect(seen[1]!.retryPolicy.maxAttempts).toBe(1);
    const error = await failure(create(client));
    expect((error as BasecampError).idempotencyKey).toBe(seen[2]!.headers.get("Idempotency-Key"));
  });

  it("the default executor retries a 409 idempotency_in_progress of a create built honoured, and not a plain one", async () => {
    const server = fakeServer([
      { headers: HONOURED },
      refusal(409, "idempotency_in_progress", { ...HONOURED, "Retry-After": "1" }),
      {},
      { status: 409, headers: HONOURED, body: { error: "Conflict" } },
    ]);
    const executor = defaultExecutor({ accessToken: "tok", fetch: server.fetch, baseUrl: BASE });
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await create(client);
    expect(server.sent).toHaveLength(3);
    expect(server.sent[1]!.headers.get("Idempotency-Key")).toBe(server.sent[2]!.headers.get("Idempotency-Key"));
    const error = await failure(create(client));
    expect((error as BasecampError).httpStatus).toBe(409);
    expect(server.sent).toHaveLength(4);
  }, 10_000);
});
