/**
 * Idempotency keys (SPEC §13 "Idempotency Keys", §7 Gate 2): what is minted
 * and when, the caller's key, confirmation, and the retries a confirmed
 * create earns, on the SDK's own stack and under an app executor.
 */
import { describe, it, expect } from "vitest";
import {
  BasecampError,
  createBasecampClient,
  defaultExecutor,
  type ExecutorRequest,
} from "../src/index.js";
import { isCarriableIdempotencyKey } from "../src/fresh-after.js";

const BASE = "https://3.basecampapi.com/999";
const TODO = { id: 7, content: "t" };
const KEY = /^"[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"$/;

type Reply = { status?: number; headers?: Record<string, string> } | "network";

function fakeServer(replies: Reply[]) {
  const sent: Request[] = [];
  const fetch = async (request: Request): Promise<Response> => {
    sent.push(request);
    const reply = replies.shift() ?? {};
    if (reply === "network") throw new TypeError("fetch failed");
    const status = reply.status ?? 201;
    return new Response(status === 204 ? null : JSON.stringify(TODO), {
      status,
      headers: { "Content-Type": "application/json", ...reply.headers },
    });
  };
  return { fetch, sent };
}

function clientOver(replies: Reply[]) {
  const server = fakeServer(replies);
  const client = createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, fetch: server.fetch });
  return { client, sent: server.sent };
}

const create = (client: ReturnType<typeof clientOver>["client"], headers?: Record<string, string>) =>
  client.todos.create(1, { content: "t" }, headers ? { headers } : undefined);

describe("minted keys", () => {
  it("a create carries a quoted lowercase UUIDv4, new on every call", async () => {
    const { client, sent } = clientOver([{}, {}]);
    await create(client);
    await create(client);
    const keys = sent.map((r) => r.headers.get("Idempotency-Key"));
    expect(keys[0]).toMatch(KEY);
    expect(keys[1]).toMatch(KEY);
    expect(keys[0]).not.toBe(keys[1]);
  });

  it("no key on a GET, a PUT, or a POST the operation declares idempotent", async () => {
    const { client, sent } = clientOver([{ status: 200 }, { status: 200 }, { status: 204 }]);
    await client.todos.get(7);
    await client.projects.update(1, { name: "P" });
    await client.todos.complete(7);
    expect(sent.map((r) => r.headers.has("Idempotency-Key"))).toEqual([false, false, false]);
  });

  it("an unconfirmed create is attempted once, even on a 503", async () => {
    const { client, sent } = clientOver([{ status: 503 }, {}]);
    await expect(create(client)).rejects.toBeInstanceOf(BasecampError);
    expect(sent).toHaveLength(1);
  });
});

describe("a caller's key", () => {
  it("is sent exactly as given, quoted or bare", async () => {
    const { client, sent } = clientOver([{}, {}]);
    await create(client, { "Idempotency-Key": '"persisted-1"' });
    await create(client, { "Idempotency-Key": "8c1f2a4e-1b2c-4d5e-8f90-123456789abc" });
    expect(sent[0]!.headers.get("Idempotency-Key")).toBe('"persisted-1"');
    expect(sent[1]!.headers.get("Idempotency-Key")).toBe("8c1f2a4e-1b2c-4d5e-8f90-123456789abc");
  });

  it("no header can carry is refused as usage before anything is sent, on any request", async () => {
    const { client, sent } = clientOver([{}, {}]);
    for (const bad of ["", "x".repeat(258), "tab\tin", "café", "del\u007f"]) {
      const error = await create(client, { "Idempotency-Key": bad }).catch((e: unknown) => e);
      expect(error, JSON.stringify(bad)).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("usage");
    }
    const onRead = await client.todos.get(7, { headers: { "Idempotency-Key": "x".repeat(258) } }).catch((e: unknown) => e);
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

describe("confirmation and Gate 2", () => {
  it("a confirmed create retries a network error with one key; an echo of another key confirms nothing", async () => {
    const { client, sent } = clientOver([
      { headers: { "Idempotency-Key-Honored": "?1" } },
      "network",
      {},
    ]);
    await create(client);
    await create(client);
    expect(sent).toHaveLength(3);
    expect(sent[1]!.headers.get("Idempotency-Key")).toBe(sent[2]!.headers.get("Idempotency-Key"));
    expect(sent[1]!.headers.get("Idempotency-Key")).not.toBe(sent[0]!.headers.get("Idempotency-Key"));

    const other = clientOver([{ headers: { "Idempotency-Key": '"not-mine"' } }, { status: 503 }]);
    await create(other.client);
    await expect(create(other.client)).rejects.toBeInstanceOf(BasecampError);
    expect(other.sent).toHaveLength(2);
  }, 10_000);

  it("an error status confirms too, and confirmation is per operation", async () => {
    const { client, sent } = clientOver([
      { status: 422, headers: { "Idempotency-Key-Honored": "?1" } },
      { status: 503 },
    ]);
    await expect(create(client)).rejects.toBeInstanceOf(BasecampError);
    // CreateTodo is confirmed; CreateProject is not, so its 503 is final.
    await expect(client.projects.create({ name: "P" })).rejects.toBeInstanceOf(BasecampError);
    expect(sent).toHaveLength(2);
  });

  it("a plain 409 on a confirmed create is final", async () => {
    const { client, sent } = clientOver([{ headers: { "Idempotency-Key-Honored": "?1" } }, { status: 409 }]);
    await create(client);
    const error = await create(client).catch((e: unknown) => e);
    expect((error as BasecampError).httpStatus).toBe(409);
    expect(sent).toHaveLength(2);
  });
});

describe("under an app executor", () => {
  it("a create is idempotent only once confirmed, and then carries its declared retry block", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      return Response.json(TODO, { status: 201, headers: { "Idempotency-Key-Honored": "?1" } });
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await create(client);
    expect(seen[0]!.headers.get("Idempotency-Key")).toMatch(KEY);
    expect(seen[0]!.idempotent).toBe(false);
    expect(seen[0]!.retryPolicy.maxAttempts).toBe(1);
    expect(seen[1]!.idempotent).toBe(true);
    expect(seen[1]!.retryPolicy).toMatchObject({ maxAttempts: 3, retryOn: [429, 503] });
    expect(seen[1]!.headers.get("Idempotency-Key")).not.toBe(seen[0]!.headers.get("Idempotency-Key"));
  });

  it("the default executor retries a confirmed create's 409 that confirms its key, and not a plain one", async () => {
    const server = fakeServer([
      { headers: { "Idempotency-Key-Honored": "?1" } },
      { status: 409, headers: { "Idempotency-Key-Honored": "?1" } },
      {},
      { status: 409 },
    ]);
    const executor = defaultExecutor({ accessToken: "tok", fetch: server.fetch });
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await create(client);
    expect(server.sent).toHaveLength(3);
    expect(server.sent[1]!.headers.get("Idempotency-Key")).toBe(server.sent[2]!.headers.get("Idempotency-Key"));
    const error = await create(client).catch((e: unknown) => e);
    expect((error as BasecampError).httpStatus).toBe(409);
    expect(server.sent).toHaveLength(4);
  }, 10_000);
});

describe("confirmation comes only from the API origin", () => {
  it("an answer from another origin, echoing the key, confirms nothing", async () => {
    const seen: ExecutorRequest[] = [];
    const executor = async (request: ExecutorRequest) => {
      seen.push(request);
      const response = Response.json(TODO, {
        status: 201,
        headers: { "Idempotency-Key": request.headers.get("Idempotency-Key") ?? "", "Idempotency-Key-Honored": "?1" },
      });
      Object.defineProperty(response, "url", { value: "https://elsewhere.example.com/todos.json" });
      return response;
    };
    const client = createBasecampClient({ accountId: "999", baseUrl: BASE, executor });
    await create(client);
    await create(client);
    expect(seen[1]!.idempotent).toBe(false);
    expect(seen[1]!.retryPolicy.maxAttempts).toBe(1);
  });
});
