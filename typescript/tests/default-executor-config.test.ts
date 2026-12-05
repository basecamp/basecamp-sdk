/**
 * defaultExecutor refuses the configuration createBasecampClient refuses, at
 * construction and before any request: a non-HTTPS base URL off localhost
 * (it would send the credential in the clear), an unparseable one, and a
 * requestTimeoutMs AbortSignal.timeout cannot carry.
 */
import { describe, it, expect, vi } from "vitest";
import { BasecampError, defaultExecutor } from "../src/index.js";

function usage(build: () => unknown): BasecampError {
  try {
    build();
  } catch (error) {
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("usage");
    return error as BasecampError;
  }
  throw new Error("expected a usage error");
}

describe("defaultExecutor configuration", () => {
  it("refuses an http base URL off localhost before anything is sent", () => {
    const fetch = vi.fn();
    const error = usage(() => defaultExecutor({ accessToken: "tok", baseUrl: "http://api.example.com/1", fetch }));
    expect(error.message).toMatch(/HTTPS/);
    expect(fetch).not.toHaveBeenCalled();
  });

  it("accepts http on localhost", () => {
    expect(() => defaultExecutor({ accessToken: "tok", baseUrl: "http://localhost:3000/1" })).not.toThrow();
  });

  it("refuses an unparseable base URL", () => {
    usage(() => defaultExecutor({ accessToken: "tok", baseUrl: "not a url" }));
  });

  for (const requestTimeoutMs of [-1, 1.5, 2 ** 31, Number.NaN]) {
    it(`refuses requestTimeoutMs ${requestTimeoutMs}`, () => {
      usage(() => defaultExecutor({ accessToken: "tok", requestTimeoutMs }));
    });
  }
});
