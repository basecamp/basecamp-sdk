/**
 * onOperationStart and onOperationEnd fire exactly once per call, whatever
 * the outcome (success, an HTTP error, a transport error, cancellation), on
 * the default stack and over an app executor.
 */
import { describe, it, expect } from "vitest";
import {
  createBasecampClient,
  type BasecampHooks,
  type OperationInfo,
  type OperationResult,
  type RequestInfo,
  type RequestResult,
} from "../src/index.js";

const BASE = "https://3.basecampapi.com/999";
const project = { id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" };

type Send = (request: Request) => Promise<Response>;

const outcomes: Record<string, { send: Send; signal?: () => AbortSignal; fails: boolean }> = {
  success: { send: async () => Response.json(project), fails: false },
  "an HTTP error (404)": { send: async () => Response.json({ error: "gone" }, { status: 404 }), fails: true },
  "a transport error": { send: async () => { throw new TypeError("fetch failed"); }, fails: true },
  cancellation: {
    send: (request) => new Promise((_resolve, reject) => {
      request.signal.addEventListener("abort", () => reject(request.signal.reason), { once: true });
    }),
    signal: () => AbortSignal.timeout(20),
    fails: true,
  },
  "cancellation before the send": {
    send: (request) => Promise.reject(request.signal.reason),
    signal: () => AbortSignal.abort(new Error("cancelled first")),
    fails: true,
  },
};

function counting() {
  const starts: OperationInfo[] = [];
  const ends: Array<[OperationInfo, OperationResult]> = [];
  const requestStarts: RequestInfo[] = [];
  const requestEnds: Array<[RequestInfo, RequestResult]> = [];
  const hooks: BasecampHooks = {
    onOperationStart: (info) => { starts.push(info); },
    onOperationEnd: (info, result) => { ends.push([info, result]); },
    onRequestStart: (info) => { requestStarts.push(info); },
    onRequestEnd: (info, result) => { requestEnds.push([info, result]); },
  };
  return { hooks, starts, ends, requestStarts, requestEnds };
}

for (const stack of ["default stack", "app executor"] as const) {
  describe(`operation hooks on the ${stack}`, () => {
    for (const [name, outcome] of Object.entries(outcomes)) {
      it(`fire once each on ${name}`, async () => {
        const { hooks, starts, ends, requestStarts, requestEnds } = counting();
        const client = stack === "default stack"
          ? createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: BASE, enableRetry: false, hooks, fetch: outcome.send })
          : createBasecampClient({ accountId: "999", baseUrl: BASE, hooks, executor: (r) => outcome.send(new Request(r.url, { signal: r.signal })) });
        const signal = outcome.signal?.();
        const settled = await client.projects.get(1, signal ? { signal } : undefined).then(() => "ok", () => "failed");
        expect(settled).toBe(outcome.fails ? "failed" : "ok");
        // A second end fired after the call settled would show up here.
        await new Promise((resolve) => setTimeout(resolve, 30));
        expect(starts.map((i) => i.operation)).toEqual(["GetProject"]);
        expect(ends.map(([i]) => i.operation)).toEqual(["GetProject"]);
        expect(ends[0]![1].error === undefined).toBe(!outcome.fails);
        // One attempt (retry is off, or the executor's own): one request start, one end.
        expect(requestStarts.map((i) => i.attempt)).toEqual([1]);
        expect(requestEnds.map(([i]) => i.attempt)).toEqual([1]);
        expect(requestEnds[0]![1].error === undefined).toBe(!outcome.fails || name === "an HTTP error (404)");
        expect(requestEnds[0]![1].durationMs).toBeGreaterThanOrEqual(0);
      });
    }
  });
}

describe("request hooks pair on cancellation during a retry's backoff (default stack)", () => {
  it("each attempt that started ends once, and no attempt starts after the cancel", async () => {
    const { hooks, starts, ends, requestStarts, requestEnds } = counting();
    const client = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: BASE, hooks,
      fetch: async () => Response.json({ error: "busy" }, { status: 503, headers: { "Retry-After": "5" } }),
    });
    const controller = new AbortController();
    const call = client.projects.get(1, { signal: controller.signal }).then(() => "ok", () => "failed");
    await new Promise((resolve) => setTimeout(resolve, 30));
    controller.abort();
    expect(await call).toBe("failed");
    await new Promise((resolve) => setTimeout(resolve, 30));
    expect(requestStarts.map((i) => i.attempt)).toEqual([1]);
    expect(requestEnds.map(([i]) => i.attempt)).toEqual([1]);
    expect(starts).toHaveLength(1);
    expect(ends).toHaveLength(1);
  });
});
