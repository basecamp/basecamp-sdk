/**
 * How an upload is framed on the wire by Node's real fetch (SPEC §18
 * "Attachment Uploads"): bc3 needs the PUT's Content-Length, so a body whose
 * length is known must not go out chunked, on any attempt.
 */
import { afterAll, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { createServer, type IncomingHttpHeaders, type Server } from "node:http";
import type { AddressInfo } from "node:net";
import { http, passthrough } from "msw";
import { server as msw } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";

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
          status === 503 ? { "Retry-After": "0" } : status === 307 ? { Location: `/999/attachments/direct_uploads/${SGID}?moved=1` } : {};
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
    ["a Blob", () => new Blob([bytes()], { type: "image/png" })],
  ])("sends %s with Content-Length and no Transfer-Encoding", async (_label, source) => {
    await client().attachments.upload(source(), { filename: "logo.png" });
    expect(seen.map((s) => s.method)).toEqual(["POST", "PUT"]);
    const put = seen[1]!;
    expect(put.path).toBe(`/999/attachments/direct_uploads/${SGID}`);
    expect(put.body).toBe("hello upload");
    expectKnownLength(put, 12);
  });

  it.each([
    ["a Uint8Array", () => bytes()],
    ["a Blob", () => new Blob([bytes()], { type: "image/png" })],
  ])("resends %s, with the same bytes and Content-Length, after a 503", async (_label, source) => {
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
    ["a Blob", () => new Blob([bytes()], { type: "image/png" })],
  ])("resends %s, with the same bytes and Content-Length, across a 307", async (_label, source) => {
    putStatuses = [307];
    await client().attachments.upload(source(), { filename: "logo.png" });
    expect(seen.map((s) => s.method)).toEqual(["POST", "PUT", "PUT"]);
    expect(seen[2]!.path).toContain("?moved=1");
    for (const put of seen.slice(1)) {
      expect(put.body).toBe("hello upload");
      expectKnownLength(put, 12);
    }
  });

  it("sends the create's JSON with Content-Length", async () => {
    await client().attachments.upload(bytes(), { filename: "logo.png" });
    expect(seen[0]!.method).toBe("POST");
    expectKnownLength(seen[0]!, Buffer.byteLength(seen[0]!.body));
  });

  it("sends the generated uploadDirectUpload's bytes with Content-Length", async () => {
    await client().attachments.uploadDirectUpload(SGID, bytes(), "image/png");
    expect(seen.map((s) => s.method)).toEqual(["PUT"]);
    expect(seen[0]!.body).toBe("hello upload");
    expectKnownLength(seen[0]!, 12);
  });

  it("sends a known-length stream as the stream it is", async () => {
    await client().attachments.upload(
      { stream: () => new ReadableStream<Uint8Array>({ start: (c) => { c.enqueue(bytes()); c.close(); } }), size: 12 },
      { filename: "logo.png" },
    );
    expect(seen[1]!.body).toBe("hello upload");
  });
});
