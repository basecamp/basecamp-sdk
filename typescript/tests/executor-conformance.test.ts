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
    ["sends-as-given", (r) => {
      // An interceptor that appends rather than sets doubles the header.
      const headers = new Headers(r.headers);
      headers.append("User-Agent", "my-app/1.0");
      return base({ ...r, headers });
    }],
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

  it("an executor that replaces User-Agent with the app's own passes sends-as-given", async () => {
    const replacing: RequestExecutor = (r) => {
      const headers = new Headers(r.headers);
      headers.set("User-Agent", `my-app/1.0 ${r.headers.get("User-Agent")}`);
      return base({ ...r, headers });
    };
    const report = await runExecutorConformance(replacing, { only: ["sends-as-given"] });
    expect(report.failed).toEqual([]);
  });

  it("progress is checked only when the executor declares it", async () => {
    const silent = (r: Parameters<RequestExecutor>[0]) => base({ ...r, body: r.body && { ...r.body, onProgress: undefined } });
    const undeclared: RequestExecutor = silent;
    expect((await runExecutorConformance(undeclared, { only: ["streaming-body"] })).failed).toEqual([]);
    const declared: RequestExecutor = Object.assign(silent, { supportsUploadProgress: true });
    const report = await runExecutorConformance(declared, { only: ["streaming-body"] });
    expect(report.failed).toEqual(["streaming-body"]);
    expect(report.cases[0]?.detail).toMatch(/never called onProgress/);
  });

  it("the default executor declares upload progress", () => {
    expect(base.supportsUploadProgress).toBe(true);
  });

  for (const [index, [name, executor]] of broken.entries()) {
    it(`broken executor ${index + 1} fails ${name}`, async () => {
      const report = await runExecutorConformance(executor, { only: [name], caseTimeoutMs: 20_000 });
      expect(report.failed).toEqual([name]);
      expect(report.cases[0]?.detail).toBeTruthy();
    }, 60_000);
  }
});
