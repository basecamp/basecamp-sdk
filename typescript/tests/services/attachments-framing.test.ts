/**
 * How an upload is framed on the wire by Node's real fetch (SPEC §18
 * "Attachment Uploads"): bc3's docs list the PUT's Content-Length as
 * required, so a body whose length the platform knows (bytes, an ArrayBuffer,
 * a Blob or File) goes out with it on every attempt and across a 307, never
 * chunked. A caller's stream goes out as the stream it is.
 *
 * And a stream that can be read once is sent once (SPEC §18): the server's
 * answer to it reaches the caller as §6 maps it.
 */
import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from "vitest";
import { createServer, type IncomingHttpHeaders, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { http, passthrough } from "msw";
import { server as msw } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { ExecutorRequest, RequestExecutor } from "../../src/executor.js";

const SGID = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMQ--abc";

interface Seen {
  method: string;
  path: string;
  headers: IncomingHttpHeaders;
  body: string;
}

describe("AttachmentsService.upload framing on Node's fetch", () => {
  let api: Server;
  let origin: string;
  let seen: Seen[] = [];
  let putStatuses: number[] = [];
  let retryAfter = 0;

  beforeAll(async () => {
    api = createServer((req, res) => {
      const chunks: Buffer[] = [];
      req.on("data", (c: Buffer) => chunks.push(c));
      req.on("end", () => {
        seen.push({ method: req.method!, path: req.url!, headers: req.headers, body: Buffer.concat(chunks).toString() });
        if (req.method === "POST") {
          res.writeHead(200, { "Content-Type": "application/json" });
          res.end(JSON.stringify({ id: 1, attachable_sgid: SGID, direct_upload: { url: "https://elsewhere.example/x", headers: {} } }));
          return;
        }
        const status = putStatuses.shift() ?? 204;
        const headers: Record<string, string> =
          status === 503 ? { "Retry-After": String(retryAfter) } : status === 307 ? { Location: `/999/attachments/direct_uploads/${SGID}.json?moved=1` } : {};
        res.writeHead(status, headers);
        res.end();
      });
    });
    origin = await new Promise<string>((resolve) =>
      api.listen(0, "127.0.0.1", () => resolve(`http://127.0.0.1:${(api.address() as AddressInfo).port}`)),
    );
  });

  afterAll(async () => {
    await new Promise<void>((resolve) => api.close(() => resolve()));
  });

  beforeEach(() => {
    seen = [];
    putStatuses = [];
    retryAfter = 0;
    msw.use(http.all(/^http:\/\/127\.0\.0\.1:\d+\//, () => passthrough()));
  });

  const client = () => createBasecampClient({ accountId: "999", accessToken: "test-token", baseUrl: `${origin}/999` });
  const bytes = () => new TextEncoder().encode("hello upload");

  function expectKnownLength(request: Seen, length: number) {
    expect(request.headers["content-length"], `${request.method} ${request.path} Content-Length`).toBe(String(length));
    expect(request.headers["transfer-encoding"], `${request.method} ${request.path} Transfer-Encoding`).toBeUndefined();
  }

  it.each([
    ["a Uint8Array", () => bytes()],
    ["an ArrayBuffer", () => bytes().buffer],
    ["a Blob", () => new Blob([bytes()], { type: "image/png" })],
    ["a File", () => new File([bytes()], "logo.png", { type: "image/png" })],
  ] as const)("sends %s with Content-Length and no Transfer-Encoding", async (_label, source) => {
    await client().attachments.upload(source(), { filename: "logo.png" });
    expect(seen.map((s) => s.method)).toEqual(["POST", "PUT"]);
    const put = seen[1]!;
    expect(put.path).toBe(`/999/attachments/direct_uploads/${SGID}.json`);
    expect(put.body).toBe("hello upload");
    expectKnownLength(put, 12);
  });

  it.each([
    ["a Uint8Array", () => bytes()],
    ["an ArrayBuffer", () => bytes().buffer],
    ["a Blob", () => new Blob([bytes()], { type: "image/png" })],
    ["a File", () => new File([bytes()], "logo.png", { type: "image/png" })],
  ] as const)("resends %s, with the same bytes and Content-Length, after a 503", async (_label, source) => {
    putStatuses = [503];
    await client().attachments.upload(source(), { filename: "logo.png" });
    expect(seen.map((s) => s.method)).toEqual(["POST", "PUT", "PUT"]);
    for (const put of seen.slice(1)) {
      expect(put.body).toBe("hello upload");
      expectKnownLength(put, 12);
    }
  });

  it.each([
    ["a Uint8Array", () => bytes()],
    ["an ArrayBuffer", () => bytes().buffer],
    ["a Blob", () => new Blob([bytes()], { type: "image/png" })],
    ["a File", () => new File([bytes()], "logo.png", { type: "image/png" })],
  ] as const)("resends %s, with the same bytes and Content-Length, across a 307", async (_label, source) => {
    putStatuses = [307];
    await client().attachments.upload(source(), { filename: "logo.png" });
    expect(seen.map((s) => s.method)).toEqual(["POST", "PUT", "PUT"]);
    expect(seen[2]!.path).toContain("?moved=1");
    for (const put of seen.slice(1)) {
      expect(put.body).toBe("hello upload");
      expectKnownLength(put, 12);
    }
  });

  it.each([
    ["a Uint8Array", () => bytes()],
    ["a Blob", () => new Blob([bytes()], { type: "image/png" })],
  ] as const)("reopens %s for a 307 resend, never teeing the PUT, which would hold the whole body in memory", async (_label, source) => {
    putStatuses = [307];
    // Only the SDK's own clones count: MSW, which this suite runs under, clones
    // every request it sees.
    const original = Request.prototype.clone;
    const sdkClones: string[] = [];
    const clone = vi.spyOn(Request.prototype, "clone").mockImplementation(function (this: Request) {
      // A clone the SDK made runs synchronously under one of its frames; one
      // MSW made shows the SDK only as an async frame, the fetch it awaits.
      const caller = new Error().stack?.split("\n").find((frame) => /^\s*at (?!async )[^(]*\(.*\/src\/[^)]*\.ts/.test(frame)) ?? "";
      if (this.method === "PUT" && caller !== "") sdkClones.push(caller.trim());
      return original.call(this);
    });
    try {
      await client().attachments.upload(source(), { filename: "logo.png" });
      expect(sdkClones).toEqual([]);
    } finally {
      clone.mockRestore();
    }
    expect(seen.map((s) => s.method)).toEqual(["POST", "PUT", "PUT"]);
    expect(seen[2]!.body).toBe("hello upload");
  });

  it("sends a known-length stream chunked: the platform frames a stream itself", async () => {
    await client().attachments.upload(
      { stream: () => new ReadableStream<Uint8Array>({ start: (c) => { c.enqueue(bytes()); c.close(); } }), size: 12 },
      { filename: "logo.png" },
    );
    expect(seen[1]!.body).toBe("hello upload");
    expect(seen[1]!.headers["transfer-encoding"]).toBe("chunked");
  });

  it("sends the body an onRequest middleware chose on the first attempt, with its Content-Length", async () => {
    const c = client();
    c.raw.use({
      onRequest: ({ request }) =>
        request.method === "PUT" ? new Request(request, { body: "transformed upload" }) : undefined,
    });
    await c.attachments.upload(bytes(), { filename: "logo.png" });
    expect(seen[1]!.body).toBe("transformed upload");
    expectKnownLength(seen[1]!, 18);
  });

  it("resends the body an onRequest middleware chose across a 307, not the caller's", async () => {
    putStatuses = [307];
    const c = client();
    c.raw.use({
      onRequest: ({ request }) =>
        request.method === "PUT" ? new Request(request, { body: "transformed upload" }) : undefined,
    });
    await c.attachments.upload(bytes(), { filename: "logo.png" });
    expect(seen.map((s) => s.method)).toEqual(["POST", "PUT", "PUT"]);
    expect(seen.slice(1).map((s) => s.body)).toEqual(["transformed upload", "transformed upload"]);
  });

  describe("a ReadableStream, which can be read once", () => {
    const once = () => ({
      stream: new ReadableStream<Uint8Array>({ start: (c) => { c.enqueue(bytes()); c.close(); } }),
      size: 12,
    });

    it("is sent once, and a 503 reaches the caller as the retryable 503 it is, with its Retry-After", async () => {
      putStatuses = [503, 204];
      retryAfter = 7;
      const error = await client().attachments.upload(once(), { filename: "logo.png" }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      const err = error as BasecampError;
      expect(err.code).not.toBe("usage");
      expect(err.code).not.toBe("network");
      expect(err.httpStatus).toBe(503);
      expect(err.retryable).toBe(true);
      expect(err.retryAfter).toBe(7);
      expect(seen.map((s) => s.method)).toEqual(["POST", "PUT"]);
      expect(seen[1]!.body).toBe("hello upload");
    });

    it("is not resent across a 307: the redirect is refused, naming why", async () => {
      putStatuses = [307, 204];
      const error = await client().attachments.upload(once(), { filename: "logo.png" }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      const err = error as BasecampError;
      expect(err.code).toBe("api_error");
      expect(err.httpStatus).toBe(307);
      expect(err.message).toMatch(/read only once/);
      expect(seen.map((s) => s.method)).toEqual(["POST", "PUT"]);
    });

    it("a stream factory is still resent after a 503", async () => {
      putStatuses = [503, 204];
      await client().attachments.upload(
        { stream: () => new ReadableStream<Uint8Array>({ start: (c) => { c.enqueue(bytes()); c.close(); } }), size: 12 },
        { filename: "logo.png" },
      );
      expect(seen.map((s) => s.method)).toEqual(["POST", "PUT", "PUT"]);
      expect(seen[2]!.body).toBe("hello upload");
    });

    it("tells an app executor the PUT may be sent once", async () => {
      const seenRequests: ExecutorRequest[] = [];
      const executor: RequestExecutor = async (request) => {
        seenRequests.push(request);
        if (request.operation.operation === "CreateDirectUpload") {
          return new Response(JSON.stringify({ attachable_sgid: SGID }), { status: 200, headers: { "Content-Type": "application/json" } });
        }
        return new Response(null, { status: 204 });
      };
      const viaExecutor = createBasecampClient({ accountId: "999", accessToken: "test-token", baseUrl: `${origin}/999`, executor });
      await viaExecutor.attachments.upload(once(), { filename: "logo.png" });
      await viaExecutor.attachments.upload(
        { stream: () => new ReadableStream<Uint8Array>({ start: (c) => { c.enqueue(bytes()); c.close(); } }), size: 12 },
        { filename: "logo.png" },
      );
      const puts = seenRequests.filter((r) => r.operation.operation === "UploadDirectUpload");
      expect(puts.map((r) => r.retryPolicy?.maxAttempts)).toEqual([1, 3]);
    });
  });
});
