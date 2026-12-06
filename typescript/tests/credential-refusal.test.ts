/**
 * A credential the transport cannot send must not reach the error. Headers.set
 * refuses a value carrying CR, LF or NUL (or a character above U+00FF) with a
 * TypeError that quotes the whole value, so a token or a strategy's cookie
 * read with a stray line break reached the caller and the hooks whole. The SDK
 * refuses it first, as an auth error that names no value, keeps no cause and
 * sends nothing (SPEC §12, "The secrets are a closed set").
 */
import { inspect } from "node:util";
import { describe, expect, it } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { createBasecampClient } from "../src/client.js";
import type { AuthStrategy } from "../src/auth-strategy.js";
import { BasecampError } from "../src/errors.js";
import { defaultExecutor } from "../src/executor.js";

const SECRET = "SECRETVALUE";
const BASE_URL = "https://3.basecampapi.com/12345";
const MESSAGE = "auth strategy set a header that is not a valid header value";

const REFUSED: Record<string, string> = {
  LF: `x\n${SECRET}`,
  CR: `x\r${SECRET}`,
  NUL: `x\0${SECRET}`,
  "above U+00FF": `x\u0100${SECRET}`,
};

function renderings(value: unknown): string {
  const parts: string[] = [];
  for (let e = value, depth = 0; e && depth < 8; e = (e as { cause?: unknown }).cause, depth++) {
    parts.push(String(e), inspect(e, { depth: Infinity, showHidden: true }));
    if (e instanceof Error) parts.push(e.message, e.stack ?? "");
  }
  return parts.join("\n");
}

function counting(status = 200): { requests: () => number } {
  let requests = 0;
  server.use(http.all(`${BASE_URL}/*`, () => {
    requests++;
    return status === 200 ? HttpResponse.json([]) : new HttpResponse("{}", { status, headers: { "Retry-After": "0" } });
  }));
  return { requests: () => requests };
}

function cookie(value: () => string): AuthStrategy {
  return { async authenticate(headers) { headers.set("Cookie", value()); } };
}

function assertRefused(error: unknown): void {
  expect(error).toBeInstanceOf(BasecampError);
  expect((error as BasecampError).code).toBe("auth_required");
  expect((error as BasecampError).message).toBe(MESSAGE);
  expect((error as BasecampError).cause).toBeUndefined();
  expect(renderings(error)).not.toContain(SECRET);
}

describe("a credential the transport refuses", () => {
  for (const [name, value] of Object.entries(REFUSED)) {
    for (const [kind, auth] of Object.entries({
      bearer: { accessToken: value },
      cookie: { auth: cookie(() => `session=${value}`) },
    })) {
      it(`is refused without its value (${kind}, ${name})`, async () => {
        const api = counting();
        const seen: unknown[] = [];
        const client = createBasecampClient({
          accountId: "12345",
          ...auth,
          hooks: {
            onRequestEnd: (_info, result) => { seen.push(result.error); },
            onOperationEnd: (_info, result) => { seen.push(result.error); },
          },
        });

        const error = await client.projects.list().then(() => null, (e: unknown) => e);
        assertRefused(error);
        for (const e of seen) expect(renderings(e)).not.toContain(SECRET);

        const download = await client.downloadURL(`${BASE_URL}/blobs/abc/download/f.pdf`).then(() => null, (e: unknown) => e);
        assertRefused(download);

        expect(api.requests()).toBe(0);
      });
    }
  }

  // The strategy holds only the guarded Headers: neither a forEach callback's
  // third argument nor valueOf() hands it an unguarded one to write through.
  const throughOtherReferences: Record<string, AuthStrategy> = {
    "forEach's third argument": {
      async authenticate(headers) {
        headers.set("Cookie", "a=b");
        headers.forEach((_value, _name, parent) => parent.set("Cookie", `x\n${SECRET}`));
      },
    },
    "valueOf()": {
      async authenticate(headers) { (headers.valueOf() as Headers).set("Cookie", `x\n${SECRET}`); },
    },
  };
  for (const [name, auth] of Object.entries(throughOtherReferences)) {
    it(`is refused when written through ${name}`, async () => {
      const api = counting();
      const client = createBasecampClient({ accountId: "12345", auth });
      assertRefused(await client.projects.list().then(() => null, (e: unknown) => e));
      expect(api.requests()).toBe(0);
    });
  }

  for (const [kind, options] of Object.entries({
    bearer: { accessToken: `x\n${SECRET}` },
    cookie: { auth: cookie(() => `session=x\r\n${SECRET}`) },
  })) {
    it(`is refused through defaultExecutor (${kind})`, async () => {
      const api = counting();
      const seen: unknown[] = [];
      const client = createBasecampClient({
        accountId: "12345",
        executor: defaultExecutor(options),
        hooks: { onOperationEnd: (_info, result) => { seen.push(result.error); } },
      });

      const error = await client.projects.list().then(() => null, (e: unknown) => e);
      expect(renderings(error)).not.toContain(SECRET);
      expect((error as BasecampError).code).toBe("auth_required");
      for (const e of seen) expect(renderings(e)).not.toContain(SECRET);
      expect(api.requests()).toBe(0);
    });
  }

  it("is refused on the retry that re-authenticates after a 503", async () => {
    const api = counting(503);
    const tokens = ["good", `x\n${SECRET}`];
    const client = createBasecampClient({ accountId: "12345", accessToken: async () => tokens.shift() ?? "good" });

    const error = await client.projects.list().then(() => null, (e: unknown) => e);
    assertRefused(error);
    expect(api.requests()).toBe(1);
  });

  // Only a header write the transport refuses becomes the auth error: a
  // provider's own TypeError (a failed fetch of the token, say) reaches the
  // caller as it was.
  it("passes a provider's own TypeError through", async () => {
    counting();
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: async () => { throw new TypeError("fetch failed"); },
      enableRetry: false,
    });

    const error = await client.projects.list().then(() => null, (e: unknown) => e);
    expect(error).toBeInstanceOf(TypeError);
    expect((error as Error).message).toBe("fetch failed");
  });
});
