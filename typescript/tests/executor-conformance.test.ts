/**
 * runExecutorConformance: the default executor passes every case, and an
 * executor that breaks one promise fails that case by name.
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, passthrough } from "msw";
import { server } from "./setup.js";
import { defaultExecutor, type RequestExecutor } from "../src/index.js";
import { runExecutorConformance, EXECUTOR_CONFORMANCE_CASES, type ExecutorConformanceCaseName } from "../src/executor-conformance/index.js";

beforeEach(() => {
  // The cases talk to their own loopback server; let those requests through.
  server.use(http.all(/^http:\/\/127\.0\.0\.1:\d+\//, () => passthrough()));
});

const base = defaultExecutor({ accessToken: "tok" });

describe("runExecutorConformance", () => {
  it("the default executor passes all six cases", async () => {
    const report = await runExecutorConformance(base);
    expect(report.cases.map((c) => c.name)).toEqual([...EXECUTOR_CONFORMANCE_CASES]);
    expect(report.cases.filter((c) => !c.passed)).toEqual([]);
    expect(report.passed).toHaveLength(6);
  }, 60_000);

  const broken: Array<[ExecutorConformanceCaseName, RequestExecutor]> = [
    ["sends-as-given", (r) => base({ ...r, headers: new Headers({ Accept: "application/json" }) })],
    ["statuses-pass-through", async (r) => {
      const response = await base(r);
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      return response;
    }],
    ["non-idempotent-once", async (r) => {
      const first = await base(r);
      return first.status >= 500 ? base(r) : first;
    }],
    ["cache-miss", async (r) => {
      const response = await base(r);
      if (response.status === 504) throw new Error("gateway timeout");
      return response;
    }],
    ["streaming-body", (r) => base({ ...r, body: r.body && { ...r.body, source: new Uint8Array([1]) } })],
    ["cancellation", (r) => base({ ...r, signal: undefined, requestOptions: {} })],
  ];

  for (const [name, executor] of broken) {
    it(`an executor that breaks ${name} fails that case`, async () => {
      const report = await runExecutorConformance(executor, { only: [name], caseTimeoutMs: 20_000 });
      expect(report.failed).toEqual([name]);
      expect(report.cases[0]?.detail).toBeTruthy();
    }, 60_000);
  }
});
