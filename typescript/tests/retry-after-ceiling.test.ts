/**
 * SPEC §6 RETRY_AFTER_CEILING_SECONDS: a Retry-After of at most 60 s is waited
 * out as before; a longer one is not. The request is not resent and the
 * response reaches the caller as the error its status maps to, carrying the
 * server's parsed value. onRetry does not fire, since no retry happens.
 *
 * Over-ceiling cases run under a short per-test timeout: a loop that waits the
 * value out fails by timing out rather than by hanging the suite.
 */
import { describe, it, expect, vi } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { createBasecampClient, defaultExecutor } from "../src/index.js";
import { BasecampError, MAX_RETRY_AFTER_SECONDS, RETRY_AFTER_CEILING_SECONDS } from "../src/errors.js";
import { executeWithRetry, type RetryConfig, type RetryEmit } from "../src/retry.js";

const BASE_URL = "https://3.basecampapi.com/12345";
const PROJECT_URL = `${BASE_URL}/projects/1.json`;
const FAST = 5_000;

const CONFIG: RetryConfig = {
  maxAttempts: 3,
  baseDelayMs: 1000,
  backoff: "exponential",
  retryOn: [429, 503],
};

/** Runs one status through the shared loop, capturing any wait it chooses without serving it. */
async function runLoop(status: number, retryAfter: string) {
  const controller = new AbortController();
  let attempts = 0;
  const delays: number[] = [];
  const emit: RetryEmit = {
    begin: () => {},
    finalize: () => {},
    retrying: (_failed, _error, delayMs) => {
      delays.push(delayMs);
      controller.abort(new Error("delay captured"));
    },
  };
  let outcome: Response | Error;
  try {
    outcome = await executeWithRetry(
      async () => {
        attempts++;
        return new Response(null, { status, headers: { "Retry-After": retryAfter } });
      },
      CONFIG,
      emit,
      controller.signal,
    );
  } catch (error) {
    outcome = error as Error;
  }
  return { attempts, delays, outcome };
}

function makeClient(onRetry = vi.fn()) {
  return createBasecampClient({ accountId: "12345", accessToken: "test-token", hooks: { onRetry } });
}

async function rejection(promise: Promise<unknown>): Promise<BasecampError> {
  const error = await promise.then(
    () => { throw new Error("expected a rejection"); },
    (e: unknown) => e,
  );
  expect(error).toBeInstanceOf(BasecampError);
  return error as BasecampError;
}

describe("Retry-After ceiling", () => {
  it("is 60 seconds", () => {
    expect(RETRY_AFTER_CEILING_SECONDS).toBe(60);
  });

  describe("the shared retry loop", () => {
    it("waits out a Retry-After of exactly 60", async () => {
      const { attempts, delays, outcome } = await runLoop(429, "60");
      expect(attempts).toBe(1);
      expect(delays).toEqual([60_000]);
      expect((outcome as Error).message).toBe("delay captured");
    });

    it("hands back a Retry-After of 61 without waiting or resending", async () => {
      const { attempts, delays, outcome } = await runLoop(429, "61");
      expect(attempts).toBe(1);
      expect(delays).toEqual([]);
      expect((outcome as Response).status).toBe(429);
    }, FAST);

    it("hands back saturating and far-future values without waiting", async () => {
      for (const header of ["86400", "99999999999", "9".repeat(25), "Fri, 31 Dec 9999 23:59:59 GMT"]) {
        const { attempts, delays, outcome } = await runLoop(503, header);
        expect(attempts, header).toBe(1);
        expect(delays, header).toEqual([]);
        expect((outcome as Response).status, header).toBe(503);
      }
    }, FAST);
  });

  describe("a client GET", () => {
    it("returns a 429 over the ceiling as rate_limit after one request", async () => {
      let hits = 0;
      server.use(http.get(PROJECT_URL, () => {
        hits++;
        return new HttpResponse(null, { status: 429, headers: { "Retry-After": "86400" } });
      }));
      const onRetry = vi.fn();
      const started = performance.now();
      const error = await rejection(makeClient(onRetry).projects.get(1));
      expect(performance.now() - started).toBeLessThan(FAST);
      expect(hits).toBe(1);
      expect(error.code).toBe("rate_limit");
      expect(error.httpStatus).toBe(429);
      expect(error.retryAfter).toBe(86400);
      expect(onRetry).not.toHaveBeenCalled();
    }, FAST);

    it("returns a 503 over the ceiling as api_error after one request", async () => {
      let hits = 0;
      server.use(http.get(PROJECT_URL, () => {
        hits++;
        return new HttpResponse(null, { status: 503, headers: { "Retry-After": "86400" } });
      }));
      const onRetry = vi.fn();
      const error = await rejection(makeClient(onRetry).projects.get(1));
      expect(hits).toBe(1);
      expect(error.code).toBe("api_error");
      expect(error.httpStatus).toBe(503);
      expect(error.retryAfter).toBe(86400);
      expect(onRetry).not.toHaveBeenCalled();
    }, FAST);

    it("reports a huge or 25-digit delta saturated, after one request", async () => {
      for (const header of ["99999999999", "9".repeat(25)]) {
        let hits = 0;
        server.use(http.get(PROJECT_URL, () => {
          hits++;
          return new HttpResponse(null, { status: 429, headers: { "Retry-After": header } });
        }));
        const error = await rejection(makeClient().projects.get(1));
        expect(hits, header).toBe(1);
        expect(error.code, header).toBe("rate_limit");
        expect(error.retryAfter, header).toBe(MAX_RETRY_AFTER_SECONDS);
      }
    }, FAST);

    it("does not wait out a far-future HTTP-date", async () => {
      let hits = 0;
      server.use(http.get(PROJECT_URL, () => {
        hits++;
        return new HttpResponse(null, { status: 429, headers: { "Retry-After": "Fri, 31 Dec 9999 23:59:59 GMT" } });
      }));
      const error = await rejection(makeClient().projects.get(1));
      expect(hits).toBe(1);
      expect(error.code).toBe("rate_limit");
      expect(error.retryAfter).toBe(MAX_RETRY_AFTER_SECONDS);
    }, FAST);
  });

  it("DownloadURL hop 1 returns a 429 over the ceiling after one request", async () => {
    const raw = `${BASE_URL}/blobs/abc/download/report.pdf`;
    let hits = 0;
    server.use(http.get(raw, () => {
      hits++;
      return new HttpResponse(null, { status: 429, headers: { "Retry-After": "86400" } });
    }));
    const onRetry = vi.fn();
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      baseUrl: BASE_URL,
      hooks: { onRetry },
    });
    const error = await rejection(client.downloadURL(raw));
    expect(hits).toBe(1);
    expect(error.code).toBe("rate_limit");
    expect(error.retryAfter).toBe(86400);
    expect(onRetry).not.toHaveBeenCalled();
  }, FAST);

  it("the default executor returns a 429 over the ceiling after one request", async () => {
    let hits = 0;
    const fetch = async (request: Request) => {
      hits++;
      const response = new Response("{}", {
        status: 429,
        headers: { "Content-Type": "application/json", "Retry-After": "86400" },
      });
      Object.defineProperty(response, "url", { value: request.url });
      return response;
    };
    const client = createBasecampClient({
      accountId: "12345",
      executor: defaultExecutor({ accessToken: "tok", fetch }),
    });
    const error = await rejection(client.projects.get(1));
    expect(hits).toBe(1);
    expect(error.code).toBe("rate_limit");
    expect(error.retryAfter).toBe(86400);
  }, FAST);

  it("an upload returns a 429 over the ceiling after one request", async () => {
    let hits = 0;
    server.use(http.put(`${BASE_URL}/account/logo.json`, () => {
      hits++;
      return new HttpResponse(null, { status: 429, headers: { "Retry-After": "86400" } });
    }));
    const onRetry = vi.fn();
    const blob = new Blob(["data"], { type: "image/png" });
    const error = await rejection(makeClient(onRetry).account.updateAccountLogo(blob, "logo.png"));
    expect(hits).toBe(1);
    expect(error.code).toBe("rate_limit");
    expect(error.retryAfter).toBe(86400);
    expect(onRetry).not.toHaveBeenCalled();
  }, FAST);
});
