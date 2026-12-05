/**
 * SPEC §13: a caller's signal cancels a download's hop 1 and the backoff
 * between its attempts. On the default stack, as under an executor, the
 * cancellation surfaces as the abort itself, never as a retryable network
 * error inviting the caller to try again.
 */
import { afterEach, describe, it, expect, vi } from "vitest";
import { BasecampError, createBasecampClient } from "../src/index.js";

const API = "https://3.basecampapi.com/999";
const URL_ = `${API}/buckets/1/uploads/2/download/file.png`;

// Downloads go out through the platform fetch.
function client(fetch: (request: Request) => Promise<Response>, onRetry?: () => void) {
  vi.spyOn(globalThis, "fetch").mockImplementation((input, init) => fetch(new Request(input as Request, init)));
  return createBasecampClient({ accountId: "999", accessToken: "tok", baseUrl: API, ...(onRetry ? { hooks: { onRetry } } : {}) });
}

afterEach(() => {
  vi.restoreAllMocks();
});

function expectCallerAbort(error: unknown, reason: unknown) {
  expect(error instanceof BasecampError && error.code === "network").toBe(false);
  expect(error).toBe(reason);
}

describe("download caller abort on the default stack", () => {
  it("an abort during hop 1 surfaces as the abort", async () => {
    const controller = new AbortController();
    const c = client((request) => new Promise((_, reject) => {
      request.signal.addEventListener("abort", () => reject(request.signal.reason), { once: true });
      queueMicrotask(() => controller.abort());
    }));
    const error = await c.downloadURL(URL_, { signal: controller.signal }).catch((e: unknown) => e);
    expectCallerAbort(error, controller.signal.reason);
  });

  it("an abort during the backoff surfaces as the abort", async () => {
    const controller = new AbortController();
    let sends = 0;
    // Aborted from the retry hook, which fires just before the backoff sleep.
    const c = client(async () => {
      sends++;
      return new Response(null, { status: 503, headers: { "Retry-After": "5" } });
    }, () => controller.abort());
    const error = await c.downloadURL(URL_, { signal: controller.signal }).catch((e: unknown) => e);
    expect(sends).toBe(1);
    expectCallerAbort(error, controller.signal.reason);
  });
});
