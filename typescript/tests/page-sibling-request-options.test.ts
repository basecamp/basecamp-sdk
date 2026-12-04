/**
 * Page siblings take request options (SPEC section 13 "Per-Call Request
 * Options", section 8 "Single-Page Reads"): every generated page read takes
 * requestOptions last, as its walking method does, and its one request carries
 * them: caller headers, configure, values and the cache policy reach the
 * transport, and an app executor sees them on the ExecutorRequest.
 */
import { describe, it, expect } from "vitest";
import { BasecampError, CACHE_POLICY, createBasecampClient, type ExecutorRequest, type RequestOptions } from "../src/index.js";

const API = "https://3.basecampapi.com/999";

const project = (id: number) => ({
  id,
  name: `P${id}`,
  status: "active",
  created_at: "2025-01-01T00:00:00Z",
  updated_at: "2025-01-01T00:00:00Z",
});

const json = (body: unknown) =>
  new Response(JSON.stringify(body), { status: 200, headers: { "Content-Type": "application/json" } });

const options: RequestOptions = {
  headers: { "X-Trace": "t-1" },
  values: { [CACHE_POLICY]: "cache-only", app: "mine" },
};

function onExecutor(body: unknown): { client: ReturnType<typeof createBasecampClient>; seen: ExecutorRequest[] } {
  const seen: ExecutorRequest[] = [];
  const client = createBasecampClient({
    accountId: "999",
    baseUrl: API,
    executor: async (request) => {
      seen.push(request);
      return json(body);
    },
  });
  return { client, seen };
}

describe("page siblings under an app executor", () => {
  const reads = {
    "projects.listPage, first page": {
      body: [project(1)],
      read: (c: ReturnType<typeof createBasecampClient>, o: RequestOptions) => c.projects.listPage(undefined, o),
      operation: "ListProjects",
    },
    "projects.listPage, from a continuation": {
      body: [project(2)],
      read: (c: ReturnType<typeof createBasecampClient>, o: RequestOptions) =>
        c.projects.listPage({ continuation: `${API}/projects.json?page=2` }, o),
      operation: "ListProjects",
    },
    "reports.personProgressPage (wrapped)": {
      body: { person: { id: 7, name: "P" }, events: [] },
      read: (c: ReturnType<typeof createBasecampClient>, o: RequestOptions) => c.reports.personProgressPage(7, undefined, o),
      operation: "GetPersonProgress",
    },
  };

  for (const [name, { body, read, operation }] of Object.entries(reads)) {
    it(`${name}: the caller's header and cache-only policy reach the executor`, async () => {
      const { client, seen } = onExecutor(body);
      await read(client, options);

      expect(seen).toHaveLength(1);
      const request = seen[0]!;
      expect(request.operation.operation).toBe(operation);
      expect(request.headers.get("X-Trace")).toBe("t-1");
      expect(request.headers.get("Cache-Control")).toBe("only-if-cached");
      expect(request.requestOptions.values?.[CACHE_POLICY]).toBe("cache-only");
      expect(request.requestOptions.values?.app).toBe("mine");
    });
  }
});

describe("page siblings on the default stack", () => {
  it("send the caller's header and run configure on the one request", async () => {
    const sent: Request[] = [];
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      fetch: async (request) => {
        sent.push(request as Request);
        return json([project(1)]);
      },
    });

    await client.projects.listPage(undefined, {
      headers: { "X-Trace": "t-2" },
      configure: (request) => {
        request.headers.set("X-Configured", "yes");
      },
    });

    expect(sent).toHaveLength(1);
    expect(sent[0]!.headers.get("X-Trace")).toBe("t-2");
    expect(sent[0]!.headers.get("X-Configured")).toBe("yes");
  });

  it("answer a cache-only read from the empty ETag store as cache_miss, unsent", async () => {
    let sends = 0;
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      enableCache: true,
      fetch: async () => {
        sends++;
        return json([project(1)]);
      },
    });

    const err = await client.projects.listPage(undefined, { values: { [CACHE_POLICY]: "cache-only" } }).then(
      () => undefined,
      (e: unknown) => e,
    );

    expect(err).toBeInstanceOf(BasecampError);
    expect((err as BasecampError).code).toBe("cache_miss");
    expect(sends).toBe(0);
  });

  it("refuse an invalid option with usage before anything is sent", async () => {
    let sends = 0;
    const client = createBasecampClient({
      accountId: "999",
      accessToken: "tok",
      baseUrl: API,
      enableRetry: false,
      fetch: async () => {
        sends++;
        return json([]);
      },
    });

    const err = await client.projects.listPage(undefined, { headers: { Authorization: "x" } }).then(
      () => undefined,
      (e: unknown) => e,
    );

    expect((err as BasecampError).code).toBe("usage");
    expect(sends).toBe(0);
  });
});
