/**
 * SPEC.md §9 "Bearer Members Render Redacted".
 *
 * TypeScript's generated types are types only: an operation answers the
 * parsed JSON object, and console.log or util.inspect of a plain object shows
 * every value. Redacting one member would take a class or a non-enumerable
 * property, which would change what the object is to every caller that
 * spreads, compares or serializes it. What the SDK itself renders is held
 * here: no hook argument and no consoleHooks line carries a bearer value (a
 * push token, a stream ticket or its URL), on success or on failure.
 */
import { describe, it, expect } from "vitest";
import { inspect } from "node:util";
import { http, HttpResponse } from "msw";
import { server } from "./setup.js";
import { createBasecampClient } from "../src/client.js";
import { chainHooks, consoleHooks, type BasecampHooks } from "../src/hooks.js";
import { BasecampError } from "../src/errors.js";

const BASE_URL = "https://3.basecampapi.com/12345";
const TOKEN = "apns-7f3a-secret-push-token";
const TICKET = "tkt-7f3a-secret";
const device = {
  id: 1,
  user_id: 2,
  name: "phone",
  token: TOKEN,
  platform: "ios",
  uuid: "u-1",
  created_at: "2026-12-11T00:00:00Z",
  updated_at: "2026-12-11T00:00:00Z",
};

describe("bearer members", () => {
  it("never reach a hook or a consoleHooks line, on success or failure", async () => {
    const seen: string[] = [];
    const record = (...args: unknown[]) => {
      for (const a of args) seen.push(inspect(a, { depth: null }));
    };
    const recorder: BasecampHooks = {
      onOperationStart: record,
      onOperationEnd: record,
      onRequestStart: record,
      onRequestEnd: record,
      onRetry: record,
    };
    const lines: string[] = [];
    const line = (...a: unknown[]) => {
      lines.push(a.map(String).join(" "));
    };
    const logger: Pick<Console, "log" | "warn" | "error"> = {
      log: line,
      warn: line,
      error: line,
    };
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
      hooks: chainHooks(recorder, consoleHooks({ logRequests: true, logger })),
    });
    server.use(
      http.post(`${BASE_URL}/internal/devices.json`, () =>
        HttpResponse.json(device),
      ),
      // Failure: a 422 whose body carries the token.
      http.put(`${BASE_URL}/internal/devices/1.json`, () =>
        HttpResponse.json(
          { error: "Validation failed", device: { token: TOKEN } },
          { status: 422 },
        ),
      ),
      http.post(`${BASE_URL}/events/stream_ticket.json`, () =>
        HttpResponse.json({
          ticket: TICKET,
          expires_in: 120,
          url: `wss://example.com/cable?ticket=${TICKET}`,
        }),
      ),
    );

    // Success: the token goes out in the request body and comes back in the response.
    await client.internal.createDevice({
      name: "phone",
      token: TOKEN,
      platform: "ios",
      uuid: "u-1",
    });
    let failure: unknown;
    await client.internal
      .updateDevice(1, { token: TOKEN })
      .catch((e: unknown) => {
        failure = e;
      });
    expect(failure).toBeInstanceOf(BasecampError);
    expect((failure as BasecampError).httpStatus).toBe(422);
    // A stream ticket mint: the ticket and its URL come back in the response.
    await client.eventFeed.createStreamTicket();

    expect(seen.length).toBeGreaterThan(0);
    expect(lines.length).toBeGreaterThan(0);
    for (const secret of [TOKEN, TICKET]) {
      expect(seen.filter((s) => s.includes(secret))).toEqual([]);
      expect(lines.filter((s) => s.includes(secret))).toEqual([]);
    }
  });

  it("answer a plain object, rendered as plain objects render (the documented limit)", async () => {
    server.use(
      http.get(`${BASE_URL}/internal/devices/1.json`, () =>
        HttpResponse.json(device),
      ),
    );
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });

    const result = await client.internal.device(1);

    // If an operation ever answers a class instance here, give it a redacting
    // inspect and toJSON-preserving rendering, as the other SDKs' models have.
    expect(Object.getPrototypeOf(result)).toBe(Object.prototype);
    expect(result.token).toBe(TOKEN);
  });
});
