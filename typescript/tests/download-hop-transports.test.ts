/**
 * SPEC §14 "Hop Transports": hop 1 is an API request and goes on the caller's
 * `fetch`; hop 2 (the signed storage URL) goes on `signedDownloadFetch`, or
 * the platform fetch, bare, bounded by `requestTimeoutMs` and the caller's
 * signal — never on the caller's `fetch`, never through an executor.
 */
import { afterEach, describe, it, expect, vi } from "vitest";
import { BasecampError, createBasecampClient, requestOptionsFor } from "../src/index.js";

const API = "https://3.basecampapi.com/999";
const URL_ = `${API}/buckets/1/uploads/2/download/file.png`;
const SIGNED = "https://storage.example.com/blob/file.png?sig=SECRET";

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const redirect = () => new Response(null, { status: 302, headers: { Location: SIGNED } });
const body = () => new Response("bytes", { status: 200, headers: { "Content-Type": "image/png" } });

/** Fails the test if the platform fetch is reached at all. */
function forbidGlobalFetch() {
  return vi.spyOn(globalThis, "fetch").mockImplementation(async () => {
    throw new Error("globalThis.fetch must not be called");
  });
}

function expectBare(request: Request) {
  expect(request.url).toBe(SIGNED);
  expect(request.method).toBe("GET");
  expect(request.redirect).toBe("manual");
  expect(request.credentials).toBe("omit");
  expect(request.headers.get("Authorization")).toBeNull();
  expect(request.headers.get("X-Caller")).toBeNull();
}

describe("download hop transports", () => {
  it("keeps hop 1 unfollowed when configure returns a following Request", async () => {
    const seen: Request[] = [];
    vi.spyOn(globalThis, "fetch").mockImplementation(async () => body());
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: API,
      fetch: async (request) => { seen.push(request); return redirect(); },
    });
    await c.downloadURL(URL_, {
      values: { tag: "t" },
      configure: (request) => new Request(request, { redirect: "follow" }),
    });
    expect(seen).toHaveLength(1);
    expect(seen[0]!.redirect).toBe("manual");
    expect(seen[0]!.headers.get("Authorization")).toBe("Bearer tok");
    expect(requestOptionsFor(seen[0]!)?.values).toEqual({ tag: "t" });
  });

  it("sends hop 1 through the caller's fetch, authenticated and unfollowed, and never hop 2", async () => {
    const seen: Request[] = [];
    const hop2: Request[] = [];
    vi.spyOn(globalThis, "fetch").mockImplementation(async (input, init) => {
      hop2.push(new Request(input as Request, init));
      return body();
    });
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: API,
      fetch: async (request) => { seen.push(request); return redirect(); },
    });
    const result = await c.downloadURL(URL_, { headers: { "X-Caller": "1" }, values: { tag: "t" } });
    expect(await new Response(result.body).text()).toBe("bytes");
    expect(seen).toHaveLength(1);
    expect(requestOptionsFor(seen[0]!)?.values).toEqual({ tag: "t" });
    expect(seen[0]!.url).toBe(URL_);
    expect(seen[0]!.redirect).toBe("manual");
    expect(seen[0]!.headers.get("Authorization")).toBe("Bearer tok");
    expect(seen[0]!.headers.get("X-Caller")).toBe("1");
    expect(hop2).toHaveLength(1);
    expectBare(hop2[0]!);
  });

  it("sends hop 2 bare through signedDownloadFetch, never the caller's fetch", async () => {
    forbidGlobalFetch();
    const seen: Request[] = [];
    const hop2: Request[] = [];
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: API,
      fetch: async (request) => { seen.push(request); return redirect(); },
      signedDownloadFetch: async (request) => { hop2.push(request); return body(); },
    });
    const result = await c.downloadURL(URL_, { headers: { "X-Caller": "1" } });
    expect(await new Response(result.body).text()).toBe("bytes");
    expect(seen.map((r) => r.url)).toEqual([URL_]);
    expect(hop2).toHaveLength(1);
    expectBare(hop2[0]!);
  });

  it("sends hop 2 through signedDownloadFetch under an executor, which sees hop 1 alone", async () => {
    forbidGlobalFetch();
    const executed: string[] = [];
    const hop2: Request[] = [];
    const c = createBasecampClient({
      accountId: "999", baseUrl: API,
      executor: async (request) => { executed.push(request.url); return redirect(); },
      signedDownloadFetch: async (request) => { hop2.push(request); return body(); },
    });
    const result = await c.downloadURL(URL_);
    expect(await new Response(result.body).text()).toBe("bytes");
    expect(executed).toEqual([URL_]);
    expect(hop2).toHaveLength(1);
    expectBare(hop2[0]!);
  });

  it("bounds hop 2 by requestTimeoutMs, as a network error rendering no URL", async () => {
    let hop2 = 0;
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: API, requestTimeoutMs: 50,
      fetch: async () => redirect(),
      signedDownloadFetch: (request) => new Promise((_, reject) => {
        hop2++;
        request.signal.addEventListener("abort", () => reject(request.signal.reason), { once: true });
      }),
    });
    const error = await c.downloadURL(URL_).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect(hop2).toBe(1);
    expect((error as BasecampError).code).toBe("network");
    expect((error as BasecampError).message).toBe("Download failed");
    expect((error as BasecampError).message).not.toContain("storage.example.com");
    expect((error as BasecampError).message).not.toContain("SECRET");
    const cause = (error as BasecampError).cause;
    expect(cause).toBeInstanceOf(DOMException);
    expect((cause as DOMException).name).toBe("AbortError");
  });

  it("stops the hop-2 timeout once headers arrive, so a slow body is not cut", async () => {
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: API, requestTimeoutMs: 30,
      fetch: async () => redirect(),
      signedDownloadFetch: async (request) => {
        const stream = new ReadableStream<Uint8Array>({
          start(controller) {
            setTimeout(() => {
              if (request.signal.aborted) controller.error(request.signal.reason);
              else { controller.enqueue(new TextEncoder().encode("late")); controller.close(); }
            }, 120);
          },
        });
        return new Response(stream, { status: 200 });
      },
    });
    const result = await c.downloadURL(URL_);
    expect(await new Response(result.body).text()).toBe("late");
  });

  it("cancels hop 2 on the caller's signal, surfacing the caller's reason", async () => {
    const controller = new AbortController();
    let hop2 = 0;
    const c = createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: API,
      fetch: async () => redirect(),
      signedDownloadFetch: (request) => new Promise((_, reject) => {
        hop2++;
        request.signal.addEventListener("abort", () => reject(request.signal.reason), { once: true });
        queueMicrotask(() => controller.abort());
      }),
    });
    const error = await c.downloadURL(URL_, { signal: controller.signal }).catch((e: unknown) => e);
    expect(hop2).toBe(1);
    expect(error).toBe(controller.signal.reason);
  });

  it("fails with usage before hop 2 when there is no transport to send it on", async () => {
    vi.stubGlobal("fetch", undefined);
    const executed: string[] = [];
    const c = createBasecampClient({
      accountId: "999", baseUrl: API,
      executor: async (request) => { executed.push(request.url); return redirect(); },
    });
    const error = await c.downloadURL(URL_).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("usage");
    expect(executed).toEqual([URL_]);
  });

  it("refuses a signedDownloadFetch that is not a function", () => {
    expect(() => createBasecampClient({
      accountId: "999", accessToken: "tok", baseUrl: API,
      signedDownloadFetch: "nope" as unknown as (request: Request) => Promise<Response>,
    })).toThrow(expect.objectContaining({ code: "usage" }));
  });
});

/**
 * A plain-http signed URL is refused, before hop 2 is sent, unless it is on
 * localhost, or hop 1 was itself plain http and it is on a listed development
 * host: an https hop 1 never downgrades to another host (parity with Rust).
 */
describe("download hop 2 scheme", () => {
  const cases: Array<[name: string, base: string, location: string, ok: boolean]> = [
    ["https to remote http", "https://3.basecampapi.com/999", "http://storage.example.com/blob/f.png?sig=SECRET", false],
    ["https to listed http", "https://3.basecampapi.com/999", "http://dev.test:3001/blob/f.png?sig=SECRET", false],
    ["https to local http", "https://3.basecampapi.com/999", "http://localhost/blob/f.png?sig=SECRET", true],
    ["https to https", "https://3.basecampapi.com/999", "https://storage.example.com/blob/f.png?sig=SECRET", true],
    ["http to listed http", "http://localhost:3000/999", "http://dev.test:3001/blob/f.png?sig=SECRET", true],
    ["http to local http", "http://localhost:3000/999", "http://127.0.0.1:9/blob/f.png?sig=SECRET", true],
    ["http to remote http", "http://localhost:3000/999", "http://storage.example.com/blob/f.png?sig=SECRET", false],
  ];
  for (const [name, base, location, ok] of cases) {
    it(name, async () => {
      forbidGlobalFetch();
      let hop1 = 0;
      const hop2: Request[] = [];
      const c = createBasecampClient({
        accountId: "999", accessToken: "tok", baseUrl: base, developmentHttpHosts: ["dev.test"],
        fetch: async () => { hop1++; return new Response(null, { status: 302, headers: { Location: location } }); },
        signedDownloadFetch: async (request) => { hop2.push(request); return body(); },
      });
      const outcome = c.downloadURL(`${base}/blobs/abc/download/f.png`);
      if (ok) {
        await outcome;
        expect(hop2).toHaveLength(1);
        return;
      }
      const err = await outcome.then(() => undefined, (e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");
      expect((err as BasecampError).message).not.toMatch(/SECRET|\/blob/);
      expect(hop1).toBe(1);
      expect(hop2).toHaveLength(0);
    });
  }
});
