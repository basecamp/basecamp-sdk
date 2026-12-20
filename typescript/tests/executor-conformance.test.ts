/**
 * runExecutorConformance: the default executor passes every case, and an
 * executor that breaks one promise fails that case by name.
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, passthrough } from "msw";
import { server } from "./setup.js";
import { BasecampError, CACHE_POLICY, createBasecampClient, CacheMissError, defaultExecutor, isNotModified, markNotModified, type RequestExecutor } from "../src/index.js";
import { walkingStore, type WalkingStoreOptions } from "./helpers/walking-executor.js";
import { runExecutorConformance, EXECUTOR_CONFORMANCE_CASES, EXECUTOR_CONFORMANCE_CASE_TIMEOUT_MS, type ExecutorConformanceCaseName } from "../src/executor-conformance/index.js";

beforeEach(() => {
  // The cases talk to their own loopback server; let those requests through.
  server.use(http.all(/^http:\/\/127\.0\.0\.1:\d+\//, () => passthrough()));
});

const base = defaultExecutor({ accessToken: "tok" });

describe("runExecutorConformance", () => {
  it("the default executor passes all sixteen cases", async () => {
    const report = await runExecutorConformance(base);
    expect(report.cases.map((c) => c.name)).toEqual([...EXECUTOR_CONFORMANCE_CASES]);
    expect(report.cases.filter((c) => !c.passed)).toEqual([]);
    expect(report.passed).toHaveLength(16);
  }, 60_000);

  it("runs the cases in order, the three redirect and store cases among them", () => {
    expect([...EXECUTOR_CONFORMANCE_CASES]).toEqual([
      "sends-as-given",
      "statuses-pass-through",
      "non-idempotent-once",
      "write-redirect-not-followed",
      "cache-miss",
      "revalidation",
      "error-keeps-stored",
      "redirected-read-whole",
      "streaming-body",
      "cancellation",
      "page-walk-tag",
      "page-walk-staging",
      "read-your-writes",
      "fresh-after-store",
      "late-304",
      "errors-pass-through",
    ]);
  });

  describe("write-redirect-not-followed, error-keeps-stored, redirected-read-whole", () => {
    const STORED_PATH = "/1/projects/9.json";

    it("an executor that follows a write's redirect fails write-redirect-not-followed", async () => {
      const report = await runExecutorConformance(followsRedirects, { only: ["write-redirect-not-followed"] });
      expect(report.failed).toEqual(["write-redirect-not-followed"]);
      const failures = report.cases[0]?.detail?.split("\n") ?? [];
      expect(failures.some((f) => f.startsWith("PUT answered 302") && f.includes("was followed")), report.cases[0]?.detail).toBe(true);
      expect(failures.some((f) => f.startsWith("POST answered 307") && f.includes("was followed")), report.cases[0]?.detail).toBe(true);
      expect(failures.some((f) => f.startsWith("client:") && f.includes("was followed")), report.cases[0]?.detail).toBe(true);
    });

    it("an executor that rejects a write's redirect with an error other than the SDK's api_error carrying it fails", async () => {
      const throwing: RequestExecutor = async (r) => {
        const response = await followsRedirectsOnce(r);
        if (r.method !== "GET" && response.status >= 300 && response.status <= 399) throw new Error(`HTTP ${response.status}`);
        return response;
      };
      const report = await runExecutorConformance(throwing, { only: ["write-redirect-not-followed"] });
      expect(report.failed).toEqual(["write-redirect-not-followed"]);
      expect(report.cases[0]?.detail).toBe([
        "PUT answered 302: executor threw Error: HTTP 302 instead of returning the 302",
        "POST answered 307: executor threw Error: HTTP 307 instead of returning the 307",
        "client: a project update answered 302 threw Error: HTTP 302, not api_error 302",
      ].join("\n"));
    });

    it("an executor that rejects a write's redirect with the SDK's api_error carrying its status passes", async () => {
      const rejecting: RequestExecutor = async (r) => {
        const response = await followsRedirectsOnce(r);
        if (r.method !== "GET" && response.status >= 300 && response.status <= 399) {
          throw new BasecampError("api_error", "not followed", { httpStatus: response.status });
        }
        return response;
      };
      expect((await runExecutorConformance(rejecting, { only: ["write-redirect-not-followed"] })).failed).toEqual([]);
    });

    it("a storing executor passes from its store", async () => {
      const storing = storingExecutor("keepsWhatTheOriginSent");
      const report = await runExecutorConformance(storing.executor, {
        only: ["write-redirect-not-followed", "error-keeps-stored", "redirected-read-whole"],
      });
      expect(report.cases.filter((c) => !c.passed)).toEqual([]);
      expect(report.passed).toEqual(["write-redirect-not-followed", "error-keeps-stored", "redirected-read-whole"]);
      // The cache-only reads before and after each 5xx came from the store.
      expect(storing.storeAnswers(STORED_PATH)).toBe(3);
      // Reads 2 and 3 were the stored 302.
      expect(storing.storeAnswers("/download/hop1")).toBe(2);
    }, 30_000);

    it("an executor that stores a 5xx fails error-keeps-stored", async () => {
      const report = await runExecutorConformance(storingExecutor("storesEveryStatus").executor, { only: ["error-keeps-stored"] });
      expect(report.failed).toEqual(["error-keeps-stored"]);
      expect(report.cases[0]?.detail).toBe([
        "503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy",
        "500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy",
      ].join("\n"));
    }, 30_000);

    it("an executor that drops its entry on a 5xx fails error-keeps-stored", async () => {
      const report = await runExecutorConformance(storingExecutor("dropsOnError").executor, { only: ["error-keeps-stored"] });
      expect(report.failed).toEqual(["error-keeps-stored"]);
      expect(report.cases[0]?.detail).toBe([
        "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone",
        "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
      ].join("\n"));
    }, 30_000);

    describe("under an executor that retries a read's 5xx with real waits", () => {
      it("the budget is 60 s by default", () => {
        expect(EXECUTOR_CONFORMANCE_CASE_TIMEOUT_MS).toBe(60_000);
      });

      it("a storing executor passes every case it passes bare, error-keeps-stored from its store, within the default budget", async () => {
        const bare = await runExecutorConformance(storingExecutor("keepsWhatTheOriginSent").executor);
        expect(bare.passed).toContain("error-keeps-stored");
        const storing = storingExecutor("keepsWhatTheOriginSent");
        const slow = slowRetrying(storing.executor);
        // No caseTimeoutMs: the default budget.
        const report = await runExecutorConformance(slow.executor);
        await slow.settled();
        expect(report.passed).toEqual(bare.passed);
        // statuses-pass-through and non-idempotent-once read a 5xx through a client too, and pay a retry sequence.
        expect(report.failed).toEqual(bare.failed);
        // The hit path: every cache-only read in the case came from the store.
        expect(storing.storeAnswers(STORED_PATH)).toBe(3);
        // 1 first read + 4 sends of each of the 503 and the 500 (and the 3 cache-only reads).
        expect(slow.attemptsAt(STORED_PATH)).toBeGreaterThanOrEqual(9);
        expect(slow.resendsAt(STORED_PATH)).toBe(6);
      }, 30_000);

      for (const [mode, detail] of [
        ["storesEveryStatus", "the 503 replaced the stored copy"],
        ["dropsOnError", "the 503 removed the stored copy"],
      ] as const) {
        it(`an executor that ${mode === "storesEveryStatus" ? "stores a 5xx" : "drops its entry on a 5xx"} still fails error-keeps-stored, as it does bare`, async () => {
          const bare = await runExecutorConformance(storingExecutor(mode).executor, { only: ["error-keeps-stored"] });
          const slow = slowRetrying(storingExecutor(mode).executor);
          const report = await runExecutorConformance(slow.executor, { only: ["error-keeps-stored"] });
          await slow.settled();
          expect(report.failed).toEqual(["error-keeps-stored"]);
          expect(report.cases[0]?.detail).toBe(bare.cases[0]?.detail);
          expect(report.cases[0]?.detail).toContain(detail);
          // At least the 503's and the 500's three each (a stored 5xx answering a cache-only read is resent too).
          expect(slow.resendsAt(STORED_PATH)).toBeGreaterThanOrEqual(6);
        }, 30_000);
      }

      it("statuses-pass-through and non-idempotent-once pass, their client reads of a 500 and 503 resent", async () => {
        // A pass-through executor: the storing double answers these from its store, so it never resends here.
        const only = ["statuses-pass-through", "non-idempotent-once"] as const;
        const bare = await runExecutorConformance(followsRedirectsOnce, { only });
        expect(bare.failed).toEqual([]);
        const slow = slowRetrying(followsRedirectsOnce);
        const report = await runExecutorConformance(slow.executor, { only });
        await slow.settled();
        expect(report.cases.filter((c) => !c.passed)).toEqual([]);
        // The 500 and 503 of statuses-pass-through and the 503 of non-idempotent-once, three resends each.
        expect(slow.resendsAt("/999/projects/1.json")).toBe(9);
      }, 30_000);

      it("fails error-keeps-stored on the budget when the budget is shorter than its waits", async () => {
        // Each failing read waits 100 + 200 + 400 ms; the case reads two.
        const slow = slowRetrying(storingExecutor("keepsWhatTheOriginSent").executor);
        const report = await runExecutorConformance(slow.executor, { only: ["error-keeps-stored"], caseTimeoutMs: 500 });
        // The case runs on past its verdict; let its retries finish before the next test.
        await slow.settled();
        expect(report.failed).toEqual(["error-keeps-stored"]);
        expect(report.cases[0]?.detail).toBe("the case did not finish within 500ms");
      }, 30_000);
    });

    it("an executor whose cache-only hit carries the right name in another body fails error-keeps-stored", async () => {
      // Re-serializes what it stored: the decoded project is the same, the bytes are not.
      const inner = storingExecutor("keepsWhatTheOriginSent").executor;
      const reserializing: RequestExecutor = async (r) => {
        const response = await inner(r);
        const cacheOnly = r.requestOptions.values?.[CACHE_POLICY] === "cache-only";
        if (!cacheOnly || !r.url.endsWith(STORED_PATH)) return response;
        return new Response(JSON.stringify(await response.json()), { status: response.status, headers: response.headers });
      };
      const report = await runExecutorConformance(reserializing, { only: ["error-keeps-stored"] });
      expect(report.failed).toEqual(["error-keeps-stored"]);
      const lines = report.cases[0]?.detail?.split("\n") ?? [];
      expect(lines.map((l) => l.replace(/ came back with .*, not/, " came back with …, not"))).toEqual([
        "the cache-only read after the first read came back with …, not the stored body the server sent",
        "503: the cache-only read after it came back with …, not the stored body the server sent",
        "500: the cache-only read after it came back with …, not the stored body the server sent",
      ]);
    });

    it("an executor that keeps a redirect as an empty 200 fails redirected-read-whole", async () => {
      const report = await runExecutorConformance(storingExecutor("keepsRedirectsAs200").executor, { only: ["redirected-read-whole"] });
      expect(report.failed).toEqual(["redirected-read-whole"]);
      expect(report.cases[0]?.detail).toBe([
        "read 2: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
        "read 3: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
      ].join("\n"));
    });

    for (const [label, status, location] of [
      ["a 302 whose Location is another path", 302, "/elsewhere/download/file"],
      ["a 307 with the right Location", 307, "/download/file?sig=conformance"],
      ["a 302 whose Location drops the query", 302, "/download/file"],
    ] as const) {
      it(`an executor that answers hop 1 with ${label} fails redirected-read-whole`, async () => {
        const rewriting: RequestExecutor = async (r) => {
          const response = await followsRedirectsOnce(r);
          if (!r.url.endsWith("/download/hop1")) return response;
          await response.arrayBuffer();
          return new Response(null, { status, headers: { Location: location } });
        };
        const report = await runExecutorConformance(rewriting, { only: ["redirected-read-whole"] });
        expect(report.failed).toEqual(["redirected-read-whole"]);
        expect(report.cases[0]?.detail).toBe([1, 2, 3].map((n) =>
          `read ${n}: returned ${status} with Location ${location}, not the redirect the server sent`).join("\n"));
      });
    }

    it("an executor that answers hop 1 with a Location that adds userinfo fails redirected-read-whole", async () => {
      let location = "";
      const rewriting: RequestExecutor = async (r) => {
        const response = await followsRedirectsOnce(r);
        if (!r.url.endsWith("/download/hop1")) return response;
        await response.arrayBuffer();
        const target = new URL("/download/file?sig=conformance", r.url);
        target.username = "user";
        location = target.href;
        return new Response(null, { status: 302, headers: { Location: location } });
      };
      const report = await runExecutorConformance(rewriting, { only: ["redirected-read-whole"] });
      expect(report.failed).toEqual(["redirected-read-whole"]);
      expect(location).toMatch(/^http:\/\/user@127\.0\.0\.1:\d+\/download\/file\?sig=conformance$/);
      expect(report.cases[0]?.detail).toBe([1, 2, 3].map((n) =>
        `read ${n}: returned 302 with Location ${location}, not the redirect the server sent`).join("\n"));
    });

    it("the hop-1 probe is the request the client's downloadURL hands an executor", async () => {
      const seen: Array<Parameters<RequestExecutor>[0]> = [];
      const recording = (inner: RequestExecutor): RequestExecutor => async (r) => {
        seen.push(r);
        return inner(r);
      };
      await runExecutorConformance(recording(followsRedirectsOnce), { only: ["redirected-read-whole"] });
      const probe = seen[0]!;
      const recorded: Array<Parameters<RequestExecutor>[0]> = [];
      const origin = new URL(probe.url).origin;
      const client = createBasecampClient({
        accountId: "1",
        baseUrl: `${origin}/1`,
        executor: async (r) => {
          recorded.push(r);
          return new Response(null, { status: 404 });
        },
      });
      await client.downloadURL(probe.url).catch(() => undefined);
      const real = recorded[0]!;
      const shape = (r: Parameters<RequestExecutor>[0]) => ({
        operation: r.operation,
        method: r.method,
        url: r.url,
        headerNames: [...r.headers.keys()].sort(),
        body: r.body,
        idempotent: r.idempotent,
        retryPolicy: r.retryPolicy,
        requestOptions: { ...r.requestOptions },
        signal: r.signal,
      });
      expect(shape(probe)).toEqual(shape(real));
      expect(real.retryPolicy.retryOn).toEqual([429, 502, 503, 504]);
    });

    it("the default executor holds no store: its cache-only reads miss before and after each 5xx", async () => {
      // defaultExecutor keeps no ETag cache, and a client refuses enableCache
      // with an executor, so there is no SDK store to check here.
      const report = await runExecutorConformance(base, { only: ["error-keeps-stored"] });
      expect(report.cases.filter((c) => !c.passed)).toEqual([]);
    }, 30_000);
  });

  it("errors-pass-through comes last and checks the SDK, never calling the given executor", async () => {
    expect(EXECUTOR_CONFORMANCE_CASES.slice(-2)).toEqual(["late-304", "errors-pass-through"]);
    let calls = 0;
    const counted: RequestExecutor = (r) => { calls++; return base(r); };
    const report = await runExecutorConformance(counted, { only: ["errors-pass-through"] });
    expect(report.failed).toEqual([]);
    expect(report.passed).toEqual(["errors-pass-through"]);
    expect(calls).toBe(0);
  });

  describe("page-walk-tag and page-walk-staging", () => {
    const WALK_CASES = ["page-walk-tag", "page-walk-staging"] as const;
    const model = (options: WalkingStoreOptions = {}) => walkingStore((r) => sendUnfollowed(r), options).executor;

    it("run after cancellation, before read-your-writes, fresh-after-store, late-304 and errors-pass-through", () => {
      expect(EXECUTOR_CONFORMANCE_CASES.slice(-7)).toEqual(["cancellation", "page-walk-tag", "page-walk-staging", "read-your-writes", "fresh-after-store", "late-304", "errors-pass-through"]);
    });

    it("a store that keeps tags and stages walks passes both", async () => {
      const report = await runExecutorConformance(model(), { only: WALK_CASES });
      expect(report.cases.filter((c) => !c.passed)).toEqual([]);
      expect(report.passed).toEqual([...WALK_CASES]);
    });

    it("a store that keeps tags but doesn't stage passes both (staging is not applicable)", async () => {
      expect((await runExecutorConformance(model({ stages: false }), { only: WALK_CASES })).failed).toEqual([]);
    });

    it("a store that keeps no tags passes page-walk-tag", async () => {
      expect((await runExecutorConformance(model({ tags: false, stages: false }), { only: WALK_CASES })).failed).toEqual([]);
    });

    it("a store that returns another request's tag fails page-walk-tag", async () => {
      const report = await runExecutorConformance(model({ fixedTag: "stale/1" }), { only: ["page-walk-tag"] });
      expect(report.failed).toEqual(["page-walk-tag"]);
      expect(report.cases[0]?.detail?.split("\n")).toHaveLength(3);
      expect(report.cases[0]?.detail).toContain('after a 200 carrying no walk, the cache-only read\'s walkTag was "stale/1", not null');
    });

    it("a store that revalidates and retags on a bare 304 passes page-walk-tag, its walk B answered 304", async () => {
      const store = walkingStore((r) => sendUnfollowed(r), { validates: true });
      const report = await runExecutorConformance(store.executor, { only: ["page-walk-tag"] });
      expect(report.failed).toEqual([]);
      expect(store.revalidated.count).toBe(1);
    });

    it("a store that keeps the old tag on a 304 under a walk fails page-walk-tag", async () => {
      const store = walkingStore((r) => sendUnfollowed(r), { validates: true, retagKeepsOld: true });
      const report = await runExecutorConformance(store.executor, { only: ["page-walk-tag"] });
      expect(report.failed).toEqual(["page-walk-tag"]);
      expect(store.revalidated.count).toBe(1);
      expect(report.cases[0]?.detail).toMatch(/^after a 304 under walk B, the cache-only read's walkTag was "[^"]+\/1", not "[^"]+\/1"$/);
    });

    it("a store that commits in finish order fails page-walk-staging", async () => {
      const report = await runExecutorConformance(model({ commitInFinishOrder: true }), { only: ["page-walk-staging"] });
      expect(report.failed).toEqual(["page-walk-staging"]);
      expect(report.cases[0]?.detail).toBe(
        "two overlapping walks committed in the opposite order to their begins: the cache-only read answered fetch 4, not fetch 5",
      );
    });

    it("a store whose commit brings back an entry a 404 removed fails page-walk-staging", async () => {
      const report = await runExecutorConformance(model({ commitResurrects: true }), { only: ["page-walk-staging"] });
      expect(report.failed).toEqual(["page-walk-staging"]);
      expect(report.cases[0]?.detail).toBe("a walk that stored the entry before a 404 removed it brought it back when it committed");
    });

    it("a store that shows a begun walk's writes before it finishes fails page-walk-staging", async () => {
      const report = await runExecutorConformance(model({ writesThrough: true }), { only: ["page-walk-staging"] });
      expect(report.failed).toEqual(["page-walk-staging"]);
      expect(report.cases[0]?.detail?.split("\n")).toContain(
        "a begun walk's 200, before it finished: the cache-only read answered fetch 2, not fetch 1",
      );
    });

    it("the default executor passes both: it stores nothing and doesn't stage", async () => {
      expect((await runExecutorConformance(base, { only: WALK_CASES })).failed).toEqual([]);
    });
  });

  describe("late-304", () => {
    const store = (options: WalkingStoreOptions = {}) => walkingStore((r) => sendUnfollowed(r), { validates: true, ...options });

    it("a store that refreshes only the entry its 304 validated passes, outside a walk and in a staged one", async () => {
      const model = store();
      const report = await runExecutorConformance(model.executor, { only: ["late-304"] });
      expect(report.cases.filter((c) => !c.passed)).toEqual([]);
      // Both halves reached the late 304: the plain read's and the walk's page.
      expect(model.revalidated.count).toBe(2);
      expect(model.calls).toEqual([expect.stringMatching(/^begin /), expect.stringMatching(/ true$/)]);
    });

    it("a store that writes a late 304's refresh back over the newer entry fails, outside a walk and after the walk commits", async () => {
      const report = await runExecutorConformance(store({ late304Unconditional: true }).executor, { only: ["late-304"] });
      expect(report.failed).toEqual(["late-304"]);
      expect(report.cases[0]?.detail?.split("\n")).toEqual([
        "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2",
        "a begun walk's page: after the walk committed, the cache-only read answered version 1, not version 2",
      ]);
    });

    it("the same store that doesn't stage fails outside a walk alone", async () => {
      const report = await runExecutorConformance(store({ late304Unconditional: true, stages: false }).executor, { only: ["late-304"] });
      expect(report.failed).toEqual(["late-304"]);
      expect(report.cases[0]?.detail).toBe(
        "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2",
      );
    });

    it("a store that sends no validators passes: no 304 comes back late", async () => {
      const model = walkingStore((r) => sendUnfollowed(r), { late304Unconditional: true });
      expect((await runExecutorConformance(model.executor, { only: ["late-304"] })).failed).toEqual([]);
      expect(model.revalidated.count).toBe(0);
    });

    it("a store that ends its in-flight read when the next request comes passes: read A ended before its reply was released", async () => {
      // One connection: a new send aborts the one still in flight. B's send ends
      // the held A, B then stores version 2, and A never sees the 304, so even
      // the store that writes a late refresh back unconditionally passes.
      const model = store({ late304Unconditional: true });
      let inFlight: AbortController | undefined;
      let aborted = 0;
      const oneConnection: RequestExecutor = (r) => {
        if (inFlight) { aborted++; inFlight.abort(); }
        const controller = new AbortController();
        inFlight = controller;
        return model.executor({ ...r, signal: controller.signal, requestOptions: { ...r.requestOptions, signal: controller.signal } })
          .finally(() => { if (inFlight === controller) inFlight = undefined; });
      };
      const report = await runExecutorConformance(Object.assign(oneConnection, { beginWalk: () => {}, finishWalk: () => {} }), { only: ["late-304"] });
      expect(report.cases.filter((c) => !c.passed)).toEqual([]);
      expect(aborted).toBeGreaterThan(0);
      expect(model.revalidated.count).toBe(0);
    });

    it("a store that refuses a request while another is in flight passes: B failed, so nothing newer was stored", async () => {
      // One connection that will not queue: B is refused while A is held, as a
      // connection pool's acquisition timeout would, and stores no version 2.
      const model = store({ late304Unconditional: true });
      let busy = false;
      let refused = 0;
      const oneConnection: RequestExecutor = async (r) => {
        if (busy) { refused++; throw new Error("no connection available"); }
        busy = true;
        try { return await model.executor(r); } finally { busy = false; }
      };
      const report = await runExecutorConformance(Object.assign(oneConnection, { beginWalk: () => {}, finishWalk: () => {} }), { only: ["late-304"] });
      expect(report.cases.filter((c) => !c.passed)).toEqual([]);
      expect(refused).toBeGreaterThan(0);
    });

    it("the default executor passes: it stores nothing", async () => {
      expect((await runExecutorConformance(base, { only: ["late-304"] })).failed).toEqual([]);
    });
  });

  describe("revalidation", () => {
    // A cache keyed by URL that sends validators and answers its own 304.
    let revalidated = 0;
    beforeEach(() => { revalidated = 0; });
    const caching = (resolve304: boolean, flag = false): RequestExecutor => {
      const stored = new Map<string, { etag: string; status: number; headers: Headers; body: ArrayBuffer }>();
      return async (r) => {
        const entry = r.method === "GET" ? stored.get(r.url) : undefined;
        const headers = new Headers(r.headers);
        if (entry) headers.set("If-None-Match", entry.etag);
        const response = await base({ ...r, headers });
        if (response.status === 304) revalidated++;
        if (response.status === 304 && entry && resolve304) {
          const stored200 = new Response(entry.body.slice(0), { status: entry.status, headers: entry.headers });
          return flag ? markNotModified(stored200) : stored200;
        }
        const etag = response.headers.get("ETag");
        if (r.method === "GET" && response.status === 200 && etag) {
          stored.set(r.url, { etag, status: 200, headers: new Headers(response.headers), body: await response.clone().arrayBuffer() });
        }
        return response;
      };
    };

    it("the default executor passes", async () => {
      expect((await runExecutorConformance(base, { only: ["revalidation"] })).failed).toEqual([]);
    });

    it("a pass-through executor that sends no validators passes", async () => {
      const passThrough: RequestExecutor = (r) =>
        fetch(r.url, { method: r.method, headers: r.headers, signal: r.signal });
      expect((await runExecutorConformance(passThrough, { only: ["revalidation"] })).failed).toEqual([]);
    });

    it("a caching executor that resolves its 304 to the stored 200 passes", async () => {
      const seen: number[] = [];
      const inner = caching(true);
      const watched: RequestExecutor = async (r) => {
        const response = await inner(r);
        seen.push(response.status);
        return response;
      };
      expect((await runExecutorConformance(watched, { only: ["revalidation"] })).failed).toEqual([]);
      // Both reads and both probes came back 200, each second one from the
      // cache after a 304 on the wire.
      expect(seen).toEqual([200, 200, 200, 200]);
      expect(revalidated).toBe(2);
    });

    /** An executor's flag on each execute, as the case saw it. */
    const flagged = (inner: RequestExecutor) => {
      const flags: boolean[] = [];
      const executor: RequestExecutor = async (r) => {
        const response = await inner(r);
        flags.push(isNotModified(response));
        return response;
      };
      return { flags, executor };
    };

    it("the default executor passes and flags nothing: it holds no cache", async () => {
      const t = flagged(base);
      expect((await runExecutorConformance(t.executor, { only: ["revalidation"] })).failed).toEqual([]);
      expect(t.flags).toEqual([false, false, false, false]);
    });

    it("a caching executor that flags its revalidated 200 passes, and its second probe is flagged", async () => {
      const t = flagged(caching(true, true));
      expect((await runExecutorConformance(t.executor, { only: ["revalidation"] })).failed).toEqual([]);
      // The two client reads, then the two probes: each second one revalidated.
      expect(t.flags).toEqual([false, true, false, true]);
    });

    it("an executor that flags a fresh 200 fails", async () => {
      const lying: RequestExecutor = async (r) => markNotModified(await base(r));
      const report = await runExecutorConformance(lying, { only: ["revalidation"] });
      expect(report.failed).toEqual(["revalidation"]);
      expect(report.cases[0]?.detail).toMatch(/first probe.*If-None-Match/);
    });

    it("an executor that flags a stored 200 it never revalidated fails", async () => {
      // Serves its second GET of a URL from the store, without asking the origin.
      const stored = new Map<string, ArrayBuffer>();
      const fresh: RequestExecutor = async (r) => {
        const hit = r.method === "GET" ? stored.get(r.url) : undefined;
        if (hit) return markNotModified(new Response(hit.slice(0), { status: 200, headers: { "Content-Type": "application/json" } }));
        const response = await base(r);
        if (r.method === "GET" && response.status === 200) stored.set(r.url, await response.clone().arrayBuffer());
        return response;
      };
      const report = await runExecutorConformance(fresh, { only: ["revalidation"] });
      expect(report.failed).toEqual(["revalidation"]);
      expect(report.cases[0]?.detail).toMatch(/second probe.*no request reached the server/);
    });

    it("an executor that flags a revalidation but returns another body fails", async () => {
      const inner = caching(true, true);
      const altered: RequestExecutor = async (r) => {
        const response = await inner(r);
        return isNotModified(response) && r.url.includes("/projects/8")
          ? markNotModified(new Response(JSON.stringify({ id: 0 }), { status: 200, headers: response.headers }))
          : response;
      };
      const report = await runExecutorConformance(altered, { only: ["revalidation"] });
      expect(report.failed).toEqual(["revalidation"]);
      expect(report.cases[0]?.detail).toMatch(/second probe.*stored body/);
    });

    it("an executor whose last request sent the probe's ETag to another resource fails", async () => {
      // Answers the probe with its stored body, flagged, after a validator
      // that reached some other URL: the probe itself was never answered 304.
      let probes = 0;
      const elsewhere: RequestExecutor = async (r) => {
        if (!r.url.includes("/projects/8")) return base(r);
        if (++probes === 1) return base(r);
        const stored = await (await base(r)).arrayBuffer();
        const other = new URL(r.url);
        other.pathname = other.pathname.replace("/projects/8", "/projects/7");
        const headers = new Headers(r.headers);
        headers.set("If-None-Match", '"v8"');
        await base({ ...r, url: other.toString(), headers });
        return markNotModified(new Response(stored, { status: 200, headers: { "Content-Type": "application/json" } }));
      };
      const report = await runExecutorConformance(elsewhere, { only: ["revalidation"] });
      expect(report.failed).toEqual(["revalidation"]);
      expect(report.cases[0]?.detail).toMatch(/second probe.*If-None-Match/);
    });

    it("a caching executor that hands back the raw 304 fails, as api_error", async () => {
      const report = await runExecutorConformance(caching(false), { only: ["revalidation"] });
      expect(report.failed).toEqual(["revalidation"]);
      expect(report.cases[0]?.detail).toMatch(/second read failed with api_error \(http 304\)/);
    });
  });

  const broken: Array<[ExecutorConformanceCaseName, RequestExecutor]> = [
    ["sends-as-given", (r) => {
      // An interceptor that appends rather than sets doubles the header.
      const headers = new Headers(r.headers);
      headers.append("User-Agent", "my-app/1.0");
      return base({ ...r, headers });
    }],
    ["sends-as-given", (r) => base({ ...r, headers: new Headers({ Accept: "application/json" }) })],
    ["sends-as-given", async (r) => {
      // A body that still parses and still says ok: true, but is not what the server sent.
      const response = await base(r);
      return new Response(JSON.stringify({ ok: true }), { status: response.status, headers: response.headers });
    }],
    ["statuses-pass-through", async (r) => {
      const response = await base(r);
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      return response;
    }],
    ["statuses-pass-through", async (r) => {
      // Drops Retry-After on an idempotent request: the client's errors lose it.
      const response = await base(r);
      if (!r.idempotent) return response;
      const headers = new Headers(response.headers);
      headers.delete("Retry-After");
      return new Response(response.body, { status: response.status, headers });
    }],
    ["non-idempotent-once", async (r) => {
      // Throws on a POST 503 the server received: the client would surface the
      // executor's error, not the 503, for a write that reached the server.
      const response = await base(r);
      if (r.method === "POST" && response.status === 503) throw new Error("HTTP 503");
      return response;
    }],
    ["non-idempotent-once", async (r) => {
      const first = await base(r);
      return first.status >= 500 ? base(r) : first;
    }],
    ["non-idempotent-once", async (r) => {
      // Answers the client's GET with a 200 the server never sent, in one execute.
      const response = await base(r);
      if (r.method !== "GET" || response.status !== 503) return response;
      return new Response(JSON.stringify({ id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" }), { status: 200, headers: { "Content-Type": "application/json" } });
    }],
    ["cache-miss", async (r) => {
      const response = await base(r);
      if (response.status === 504) throw new Error("gateway timeout");
      return response;
    }],
    ["cache-miss", async (r) => {
      // Sends the client's only-if-cached read twice.
      if (r.operation.service !== "Projects") return base(r);
      await base(r);
      return base(r);
    }],
    ["cache-miss", async (r) => {
      // Reports the client's miss as a retryable one, inviting a resend of a cache-only read.
      if (r.operation.service !== "Projects") return base(r);
      await base(r);
      throw new BasecampError("cache_miss", "not cached", { retryable: true });
    }],
    ["cache-miss", (r) => {
      // Drops the only-if-cached directive and the policy: the server answers as for any read.
      const headers = new Headers(r.headers);
      headers.delete("Cache-Control");
      return base({ ...r, headers, requestOptions: { ...r.requestOptions, values: {} } });
    }],
    ["cancellation", async (r) => {
      // Resolves a call whose signal was already aborted, instead of rejecting.
      if (r.signal?.aborted) {
        return new Response(JSON.stringify({ id: 1, name: "P", status: "active", created_at: "2025-01-01T00:00:00Z", updated_at: "2025-01-01T00:00:00Z" }), { status: 200, headers: { "Content-Type": "application/json" } });
      }
      return base(r);
    }],
    ["streaming-body", (r) => base({ ...r, body: r.body && { ...r.body, source: new Uint8Array([1]) } })],
    ["cancellation", (r) => base({ ...r, signal: undefined, requestOptions: {} })],
  ];

  it("cache-miss fails an executor that sends the read without only-if-cached and then reports the miss", async () => {
    // Strips the directive, gets the server's 200 for a plain read, discards it
    // and reports the typed miss: the outcome is right, the wire is not.
    const stripping = (when: (r: Parameters<RequestExecutor>[0]) => boolean): RequestExecutor => async (r) => {
      if (!when(r)) return base(r);
      const headers = new Headers(r.headers);
      headers.delete("Cache-Control");
      const response = await base({ ...r, headers, requestOptions: {} });
      await response.arrayBuffer();
      throw new CacheMissError();
    };
    const direct = await runExecutorConformance(stripping(() => true), { only: ["cache-miss"] });
    expect(direct.failed).toEqual(["cache-miss"]);
    expect(direct.cases[0]?.detail).toMatch(/^\/conformance\/uncached\/\d+ reached the server without only-if-cached$/);
    // Only the client's read: the direct half passes, so the client half's check is the one that fails.
    const client = await runExecutorConformance(stripping((r) => r.operation.operation === "GetProject"), { only: ["cache-miss"] });
    expect(client.failed).toEqual(["cache-miss"]);
    expect(client.cases[0]?.detail).toMatch(/^\/999\/projects\/\d+(\.json)? reached the server without only-if-cached$/);
  });

  it("cache-miss passes an executor that answers the miss from its own store without sending", async () => {
    const storeOnly: RequestExecutor = async (r) => {
      if (/only-if-cached/i.test(r.headers.get("Cache-Control") ?? "")) throw new CacheMissError();
      return base(r);
    };
    expect((await runExecutorConformance(storeOnly, { only: ["cache-miss"] })).failed).toEqual([]);
  });

  it("cancellation fails an executor that rejects on abort but leaves its send open at the server", async () => {
    const detachedSends: Promise<unknown>[] = [];
    // Sends without the caller's signal, and surfaces the platform's
    // cancellation as soon as the caller aborts, while the send runs on.
    const detaching: RequestExecutor = (r) => {
      const signal = r.signal;
      if (!signal) return base(r);
      if (signal.aborted) return Promise.reject(signal.reason);
      const { signal: _dropped, ...requestOptions } = r.requestOptions;
      const send = base({ ...r, signal: undefined, requestOptions });
      detachedSends.push(send.then(async (response) => { await response.arrayBuffer(); return response.status; }, () => "failed"));
      return new Promise<Response>((resolve, reject) => {
        signal.addEventListener("abort", () => reject(signal.reason), { once: true });
        send.then(resolve, reject);
      });
    };
    const report = await runExecutorConformance(detaching, { only: ["cancellation"], caseTimeoutMs: 20_000 });
    expect(report.failed).toEqual(["cancellation"]);
    expect(report.cases[0]?.detail).toBe("executor: cancelling the call left the request open at the server");
    // The suite released the held reply after its verdict, so the detached send got its answer.
    expect(await Promise.all(detachedSends)).toEqual([200]);
  }, 30_000);

  it("cancellation fails an executor that sends the held request twice and cancels only the first", async () => {
    const detachedSends: Promise<unknown>[] = [];
    // The hedge's send is marked so the MSW handler, which every loopback
    // request passes through, can say when it is in flight.
    let hedgeInFlight!: () => void;
    const hedged = new Promise<void>((resolve) => { hedgeInFlight = resolve; });
    server.use(http.all(/^http:\/\/127\.0\.0\.1:\d+\//, ({ request }) => {
      if (request.headers.has("X-Conformance-Hedge")) hedgeInFlight();
      return passthrough();
    }));
    // Hedges: two sends of the same request. The hedge runs on its own and is
    // left open on abort; the caller's send, which carries its signal, goes
    // out only once the hedge is in flight, so the hedge reaches the server
    // before the call can be cancelled (no wall-clock lag).
    const hedging: RequestExecutor = async (r) => {
      const signal = r.signal;
      if (!signal || signal.aborted) return base(r);
      const { signal: _dropped, ...requestOptions } = r.requestOptions;
      const headers = new Headers(r.headers);
      headers.set("X-Conformance-Hedge", "1");
      const hedge = base({ ...r, headers, signal: undefined, requestOptions });
      detachedSends.push(hedge.then(async (response) => { await response.arrayBuffer(); return response.status; }, () => "failed"));
      await hedged;
      return base(r);
    };
    const report = await runExecutorConformance(hedging, { only: ["cancellation"], caseTimeoutMs: 20_000 });
    expect(report.failed).toEqual(["cancellation"]);
    expect(report.cases[0]?.detail).toBe("executor: cancelling the call left the request open at the server");
    // The suite released the held reply after its verdict, so the detached send got its answer.
    expect(await Promise.all(detachedSends)).toEqual([200]);
  }, 30_000);


  it("an executor that replaces User-Agent with the app's own passes sends-as-given", async () => {
    const replacing: RequestExecutor = (r) => {
      const headers = new Headers(r.headers);
      headers.set("User-Agent", `my-app/1.0 ${r.headers.get("User-Agent")}`);
      return base({ ...r, headers });
    };
    const report = await runExecutorConformance(replacing, { only: ["sends-as-given"] });
    expect(report.failed).toEqual([]);
  });

  it("a comma inside a User-Agent comment is not a joined list", async () => {
    const commented: RequestExecutor = (r) => {
      const headers = new Headers(r.headers);
      headers.set("User-Agent", `my-app/1.0 (Macintosh; arm64, build 7) ${r.headers.get("User-Agent")}`);
      return base({ ...r, headers });
    };
    expect((await runExecutorConformance(commented, { only: ["sends-as-given"] })).failed).toEqual([]);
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


/** The request's body as something fetch sends, opened once. */
function sendable(body: Parameters<RequestExecutor>[0]["body"]): RequestInit["body"] | undefined {
  if (!body) return undefined;
  return typeof body.source === "function" ? body.source() : (body.source as RequestInit["body"]);
}

/** One send over fetch, following no redirect: a 3xx comes back as it is. */
function sendUnfollowed(r: Parameters<RequestExecutor>[0], url = r.url, body = sendable(r.body)): Promise<Response> {
  return fetch(url, {
    method: r.method,
    headers: r.headers,
    body,
    redirect: "manual",
    signal: r.signal,
    ...(body instanceof ReadableStream ? { duplex: "half" } : {}),
  } as RequestInit);
}

/** One send, its redirect returned unfollowed. */
const followsRedirectsOnce: RequestExecutor = (r) => sendUnfollowed(r);

/**
 * Follows every redirect, writes included, with the same method, headers and
 * body: what a stack that hands back every hop does to a PUT.
 */
const followsRedirects: RequestExecutor = async (r) => {
  // The body is bytes in these cases, so it can be sent again.
  const body = sendable(r.body);
  let url = r.url;
  let response = await sendUnfollowed(r, url, body);
  for (let hops = 0; response.status >= 300 && response.status <= 399 && hops < 5; hops++) {
    const location = response.headers.get("Location");
    if (!location) break;
    await response.arrayBuffer();
    url = new URL(location, url).toString();
    response = await sendUnfollowed(r, url, body);
  }
  return response;
};

type StoreMode =
  /** Keeps a 2xx or 3xx as the origin sent it; a 5xx leaves the entry. */
  | "keepsWhatTheOriginSent"
  /** Wrong: keeps whatever came back, a 5xx included. */
  | "storesEveryStatus"
  /** Wrong: removes the entry on any status but a 2xx or 3xx. */
  | "dropsOnError"
  /** Wrong: keeps a 3xx as a 200 with the 3xx's (empty) body. */
  | "keepsRedirectsAs200";

/**
 * An app executor with a store of its own, keyed by URL, over a fetch that
 * follows no redirect. A GET under cache-only is answered from the store or
 * misses; under network-only it goes to the origin; under the default policy
 * the store answers when it holds the URL. What it stores is its mode's.
 */
function storingExecutor(mode: StoreMode) {
  const store = new Map<string, { status: number; headers: [string, string][]; body: ArrayBuffer }>();
  const answered: string[] = [];
  const replay = (entry: { status: number; headers: [string, string][]; body: ArrayBuffer }) =>
    new Response(entry.status === 204 || entry.status === 304 ? null : entry.body.slice(0), { status: entry.status, headers: entry.headers });
  const executor: RequestExecutor = async (r) => {
    const policy = r.requestOptions.values?.[CACHE_POLICY] ?? "default";
    const hit = r.method === "GET" && policy !== "network-only" ? store.get(r.url) : undefined;
    if (hit) {
      answered.push(new URL(r.url).pathname);
      return replay(hit);
    }
    if (r.method === "GET" && policy === "cache-only") throw new CacheMissError();
    const response = await sendUnfollowed(r);
    if (r.method !== "GET") return response;
    const entry = { status: response.status, headers: [...response.headers], body: await response.arrayBuffer() };
    const kept = response.status >= 200 && response.status <= 399;
    if (mode === "keepsWhatTheOriginSent") {
      if (kept) store.set(r.url, entry);
    } else if (mode === "storesEveryStatus") {
      store.set(r.url, entry);
    } else if (mode === "dropsOnError") {
      if (kept) store.set(r.url, entry);
      else store.delete(r.url);
    } else if (response.status >= 200 && response.status <= 299) {
      store.set(r.url, entry);
    } else if (response.status >= 300 && response.status <= 399) {
      store.set(r.url, { ...entry, status: 200 });
    }
    return replay(entry);
  };
  return { executor, storeAnswers: (path: string) => answered.filter((p) => p === path).length };
}

/**
 * An app executor's read-retry policy over `inner`: an idempotent request
 * answered 500..599 is sent again up to three more times, after real waits of
 * 100, 200 and 400 ms (a scaled-down Ktor HttpRequestRetry). Counts the sends
 * at each path, and the resends among them.
 */
function slowRetrying(inner: RequestExecutor) {
  const waits = [100, 200, 400];
  const attempts: string[] = [];
  const resends: string[] = [];
  const inFlight = new Set<Promise<unknown>>();
  const send = async (r: Parameters<RequestExecutor>[0]): Promise<Response> => {
    const path = new URL(r.url).pathname;
    attempts.push(path);
    let response = await inner(r);
    for (const wait of waits) {
      if (!r.idempotent || response.status < 500 || response.status > 599 || r.signal?.aborted) break;
      await response.arrayBuffer();
      await new Promise((resolve) => setTimeout(resolve, wait));
      attempts.push(path);
      resends.push(path);
      response = await inner(r);
    }
    return response;
  };
  const executor: RequestExecutor = (r) => {
    const sent = send(r);
    const tracked = sent.catch(() => undefined);
    inFlight.add(tracked);
    void tracked.finally(() => inFlight.delete(tracked));
    return sent;
  };
  return {
    executor,
    attemptsAt: (path: string) => attempts.filter((p) => p === path).length,
    resendsAt: (path: string) => resends.filter((p) => p === path).length,
    /** Resolves once every send has finished, a timed-out case's included. */
    settled: async () => { while (inFlight.size > 0) await Promise.all([...inFlight]); },
  };
}

describe("read-your-writes", () => {
  /** An executor that stores every GET's 200 and answers cache-only reads from it, no-store and Freshness ignored. */
  function storesEverything(): RequestExecutor {
    const stored = new Map<string, { body: ArrayBuffer; headers: Headers }>();
    return async (r) => {
      if (r.method === "GET" && r.requestOptions?.values?.[CACHE_POLICY] === "cache-only") {
        const hit = stored.get(r.url);
        if (!hit) throw new CacheMissError();
        return new Response(hit.body, { status: 200, headers: hit.headers });
      }
      const response = await base(r);
      if (r.method === "GET" && response.ok) {
        stored.set(r.url, { body: await response.clone().arrayBuffer(), headers: new Headers(response.headers) });
      }
      return response;
    };
  }

  it("the default executor passes it", async () => {
    const report = await runExecutorConformance(base, { only: ["read-your-writes"] });
    expect(report.failed, report.cases[0]?.detail).toEqual([]);
  });

  it("an executor that stores the stale answer fails it by name", async () => {
    const report = await runExecutorConformance(storesEverything(), { only: ["read-your-writes"] });
    expect(report.failed).toEqual(["read-your-writes"]);
    expect(report.cases[0]?.detail).toMatch(/stored an answer that said Freshness: stale/);
  });

  it("an executor that drops the SDK's Fresh-After fails it by name", async () => {
    const dropping: RequestExecutor = async (r) => {
      const headers = new Headers(r.headers);
      headers.delete("Fresh-After");
      return base({ ...r, headers });
    };
    const report = await runExecutorConformance(dropping, { only: ["read-your-writes"] });
    expect(report.failed).toEqual(["read-your-writes"]);
    expect(report.cases[0]?.detail).toMatch(/not v1\.conformance-ryw exactly once/);
  });
});

describe("fresh-after-store", () => {
  const store = (options: WalkingStoreOptions = {}) => walkingStore((r) => sendUnfollowed(r), { validates: true, ...options });
  const run = async (executor: RequestExecutor) => {
    const report = await runExecutorConformance(executor, { only: ["fresh-after-store"] });
    return { failed: report.failed, detail: report.cases[0]?.detail?.split("\n") ?? [] };
  };

  it("runs after read-your-writes and before late-304", () => {
    const at = EXECUTOR_CONFORMANCE_CASES.indexOf("fresh-after-store");
    expect(EXECUTOR_CONFORMANCE_CASES.slice(at - 1, at + 2)).toEqual(["read-your-writes", "fresh-after-store", "late-304"]);
  });

  it("the default executor passes: it stores nothing", async () => {
    expect(await run(base)).toEqual({ failed: [], detail: [] });
  });

  it("a store that revalidates and stores a GET carrying Fresh-After, keeping no freshness claim, passes", async () => {
    const model = store();
    expect(await run(model.executor)).toEqual({ failed: [], detail: [] });
    // Step 6's bare 304 was answered from the entry step 4 stored.
    expect(model.revalidated.count).toBe(2);
  });

  it("a store that answers a fresh copy from storage, but sends a GET carrying Fresh-After to the origin, passes", async () => {
    expect(await run(store({ answersFresh: "conforming" }).executor)).toEqual({ failed: [], detail: [] });
  });

  it("a store that steps aside for a GET carrying Fresh-After fails: it keeps the body from before the write", async () => {
    const { failed, detail } = await run(store({ skipsFreshAfter: true }).executor);
    expect(failed).toEqual(["fresh-after-store"]);
    expect(detail).toEqual([
      'step 4: a GET carrying Fresh-After reached the server with If-None-Match none, not "fresh-after-store-1" as the networkOnly GET did: the store stepped aside for it',
      "step 5: the cache-only GET after a GET carrying Fresh-After answered version 1, not version 2: the store did not store that GET's answer",
    ]);
  });

  it("a store that keeps response headers whole fails: its stored answer and its 304's carry the old claims", async () => {
    const { failed, detail } = await run(store({ keepsFreshnessClaims: true }).executor);
    expect(failed).toEqual(["fresh-after-store"]);
    expect(detail).toEqual([
      "step 5: the cache-only GET carried Freshness: fresh and Fresh-After: v1.conformance-fas-minted: the store kept a freshness claim",
      "step 6: the answer to a GET carrying Fresh-After, answered by a bare 304, carried Freshness: fresh and Fresh-After: v1.conformance-fas-minted: the store carried a stored freshness claim into it",
    ]);
  });

  it("a store that strips the claims from the 200 it returns fails: capture and require read that answer", async () => {
    const { failed, detail } = await run(store({ stripsClaimsFromAnswer: true }).executor);
    expect(failed).toEqual(["fresh-after-store"]);
    expect(detail).toEqual([
      "step 4: the 200 for a GET carrying Fresh-After came back with Freshness absent and Fresh-After absent, not the server's fresh and v1.conformance-fas-minted: the store stripped them from the answer it returned",
    ]);
  });

  it("a store that answers a default-policy GET carrying Fresh-After from a fresh copy, blind to its no-cache, fails", async () => {
    const { failed, detail } = await run(store({ answersFresh: "ignoresFreshAfter" }).executor);
    expect(failed).toEqual(["fresh-after-store"]);
    expect(detail).toEqual([
      "step 4: a GET carrying Fresh-After never reached the server: it was answered from storage",
      "step 5: the cache-only GET after a GET carrying Fresh-After answered version 1, not version 2: the store did not store that GET's answer",
      "step 6: a GET carrying Fresh-After and Cache-Control: no-cache never reached the server",
    ]);
  });
});
