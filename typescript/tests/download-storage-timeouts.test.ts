/**
 * SPEC §14 "Hop Transports": hop 2 (the signed storage URL) is bounded where
 * no bytes move, and not as a whole. Run on Node's real fetch over loopback
 * sockets, so what is pinned is the transport the SDK uses by default, not a
 * stand-in for it:
 *
 *  - a storage host that takes the request and never answers fails within
 *    about `requestTimeoutMs`, as the SDK's network error, rendering no part
 *    of the signed URL;
 *  - a body that keeps arriving, each chunk well inside `requestTimeoutMs`,
 *    completes even though the whole transfer takes several times longer:
 *    the bound is on waiting, not on the download.
 *
 * A body that stalls after headers is bounded by undici's own `bodyTimeout`
 * (an idle timer re-armed per chunk, 300 s by default), which the platform
 * fetch offers no way to shorten without a dispatcher, so it is not timed here.
 */
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { createServer, type IncomingMessage, type Server, type ServerResponse } from "node:http";
import type { AddressInfo } from "node:net";
import { http, passthrough } from "msw";
import { server as msw } from "./setup.js";
import { BasecampError, createBasecampClient } from "../src/index.js";

const BOUND_MS = 200;
const CHUNKS = 8;
const CHUNK_EVERY_MS = BOUND_MS / 2;

type Handler = (req: IncomingMessage, res: ServerResponse) => void;

function listen(handler: Handler): Promise<{ server: Server; origin: string }> {
  const server = createServer((req, res) => handler(req, res));
  return new Promise((resolve) =>
    server.listen(0, "127.0.0.1", () =>
      resolve({ server, origin: `http://127.0.0.1:${(server.address() as AddressInfo).port}` })),
  );
}

function close(server: Server): Promise<void> {
  // The silent storage host holds its socket open: drop it so close() returns.
  server.closeAllConnections();
  return new Promise((resolve) => server.close(() => resolve()));
}

describe("download hop 2 on the platform fetch: bounded while idle, not as a whole", () => {
  let api: Server;
  let storage: Server;
  let apiOrigin: string;
  let storageOrigin: string;
  let storageHandler: Handler;
  let storageRequests = 0;
  const timers: ReturnType<typeof setInterval>[] = [];

  beforeAll(async () => {
    ({ server: storage, origin: storageOrigin } = await listen((req, res) => {
      storageRequests++;
      storageHandler(req, res);
    }));
    ({ server: api, origin: apiOrigin } = await listen((req, res) => {
      res.writeHead(302, { Location: `${storageOrigin}/blob/file.bin?X-Amz-Signature=SECRET` });
      res.end();
    }));
  });

  afterAll(async () => {
    for (const t of timers) clearInterval(t);
    await Promise.all([close(api), close(storage)]);
  });

  beforeEach(() => {
    storageRequests = 0;
    msw.use(http.all(/^http:\/\/127\.0\.0\.1:\d+\//, () => passthrough()));
  });

  const client = () => createBasecampClient({
    accountId: "999", accessToken: "tok", baseUrl: `${apiOrigin}/999`, requestTimeoutMs: BOUND_MS,
  });
  const downloadURL = () => `${apiOrigin}/999/buckets/1/uploads/2/download/file.bin`;

  it("fails a storage host that reads the request and never answers within the bound, rendering no signed URL", async () => {
    storageHandler = (req) => { req.resume(); };
    const started = performance.now();
    const error = await client().downloadURL(downloadURL()).catch((e: unknown) => e);
    const elapsed = performance.now() - started;

    expect(storageRequests).toBe(1);
    expect(error).toBeInstanceOf(BasecampError);
    expect((error as BasecampError).code).toBe("network");
    expect(elapsed).toBeGreaterThanOrEqual(BOUND_MS * 0.9);
    expect(elapsed).toBeLessThan(BOUND_MS * 10);
    const rendered = [
      (error as BasecampError).message,
      String(error),
      String((error as BasecampError).cause),
      JSON.stringify(error),
    ].join("\n");
    expect(rendered).not.toContain("SECRET");
    expect(rendered).not.toContain("/blob/");
  });

  it("completes a body that keeps arriving inside the bound, though the whole takes several bounds", async () => {
    const chunk = "x".repeat(1024);
    storageHandler = (req, res) => {
      req.resume();
      res.writeHead(200, { "Content-Type": "application/octet-stream", "Content-Length": String(chunk.length * CHUNKS) });
      res.flushHeaders();
      let sent = 0;
      const t = setInterval(() => {
        res.write(chunk);
        if (++sent === CHUNKS) { clearInterval(t); res.end(); }
      }, CHUNK_EVERY_MS);
      timers.push(t);
    };
    const started = performance.now();
    const result = await client().downloadURL(downloadURL());
    const body = await new Response(result.body).text();
    const elapsed = performance.now() - started;

    expect(storageRequests).toBe(1);
    expect(body).toBe(chunk.repeat(CHUNKS));
    expect(result.contentLength).toBe(chunk.length * CHUNKS);
    // What separates a bound on waiting from a cap on the whole request.
    expect(elapsed).toBeGreaterThan(BOUND_MS * 3);
  });
});
