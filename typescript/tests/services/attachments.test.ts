/**
 * Tests for the Attachments service (generated from OpenAPI spec)
 *
 * Note: Generated services are spec-conformant:
 * - create() signature: create(data, contentType, name) - not create({ filename, contentType, data })
 * - This service performs no client-side validation; the API validates
 */
import { describe, it, expect, vi, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import type { AttachmentsService } from "../../src/services/attachments-extensions.js";
import {
  UploadedAttachment,
  UPLOAD_HINTS,
  contentTypeForFilename,
  type UploadSource,
} from "../../src/services/attachments-extensions.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import { requestOptionsFor } from "../../src/request-options.js";
import fullFixture from "../../../spec/fixtures/attachments/create_full.json" with { type: "json" };

const BASE_URL = "https://3.basecampapi.com/12345";

describe("AttachmentsService", () => {
  let service: AttachmentsService;

  beforeEach(() => {
    vi.clearAllMocks();
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
    });
    service = client.attachments;
  });

  describe("create", () => {
    it("should upload a file and return attachable_sgid", async () => {
      const sgid = "BAh7CEkiCGdpZAY6BkVUSSIxZ2lkOi8vYmM...";

      server.use(
        http.post(`${BASE_URL}/attachments.json`, () => {
          return HttpResponse.json({ attachable_sgid: sgid });
        })
      );

      // Generated signature: create(data, contentType, name)
      const result = await service.create(
        new Uint8Array([1, 2, 3, 4]),
        "application/pdf",
        "test.pdf"
      );

      expect(result.attachable_sgid).toBe(sgid);
    });

    it("returns the whole attachment", async () => {
      server.use(http.post(`${BASE_URL}/attachments.json`, () => HttpResponse.json(fullFixture, { status: 201 })));

      const result = await service.create(new Uint8Array([1]), "image/png", "company-logo.png");

      // Read by name: the generated type has to declare each one.
      const { sgid, key, content_type, previewable, preview_url, width, height, caption } = result;
      expect({ sgid, key, content_type, previewable, preview_url, width, height, caption }).toEqual({
        sgid: fullFixture.sgid,
        key: "c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff",
        content_type: "image/png",
        previewable: true,
        preview_url: fullFixture.preview_url,
        width: 164,
        height: 39,
        caption: null,
      });
    });

    it("should include filename in query params", async () => {
      let capturedUrl: string | null = null;

      server.use(
        http.post(`${BASE_URL}/attachments.json`, ({ request }) => {
          capturedUrl = request.url;
          return HttpResponse.json({ attachable_sgid: "test-sgid" });
        })
      );

      await service.create(
        new Uint8Array([1, 2, 3]),
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "report.xlsx"
      );

      expect(capturedUrl).toContain("name=report.xlsx");
    });

    it("should set Content-Type header to the file's MIME type", async () => {
      let capturedContentType: string | null = null;

      server.use(
        http.post(`${BASE_URL}/attachments.json`, ({ request }) => {
          capturedContentType = request.headers.get("Content-Type");
          return HttpResponse.json({ attachable_sgid: "test-sgid" });
        })
      );

      await service.create(
        new Uint8Array([1, 2, 3, 4]),
        "image/png",
        "image.png"
      );

      expect(capturedContentType).toBe("image/png");
    });


    it("should work with ArrayBuffer data", async () => {
      server.use(
        http.post(`${BASE_URL}/attachments.json`, () => {
          return HttpResponse.json({ attachable_sgid: "buffer-sgid" });
        })
      );

      const buffer = new ArrayBuffer(4);
      new Uint8Array(buffer).set([1, 2, 3, 4]);

      const result = await service.create(
        buffer,
        "application/octet-stream",
        "test.bin"
      );

      expect(result.attachable_sgid).toBe("buffer-sgid");
    });
  });
});

describe("AttachmentsService.upload", () => {
  const SGID = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMQ--abc";
  const CREATE_URL = `${BASE_URL}/attachments/direct_uploads.json`;
  // bc3 renders direct_upload.url without .json; the SDK PUTs to the .json path.
  const DIRECT_UPLOAD_URL = `${BASE_URL}/attachments/direct_uploads/${SGID}`;
  const PUT_URL = `${DIRECT_UPLOAD_URL}.json`;
  const bytes = new TextEncoder().encode("hello upload");

  function createAnswer(overrides: Record<string, unknown> = {}) {
    return {
      id: 1,
      attachable_sgid: SGID,
      filename: "logo.png",
      content_type: "image/png",
      byte_size: 12,
      previewable: true,
      preview_status_url: `${BASE_URL}/attachments/${SGID}.json`,
      direct_upload: { url: DIRECT_UPLOAD_URL, headers: { "Content-type": "image/png" } },
      // The rest of the browser JSON bc3 answers the create with.
      created_at: null,
      updated_at: null,
      processed_at: null,
      image_representation_id: null,
      metadata: {},
      signed_id: SGID,
      url: `${BASE_URL}/blobs/${SGID}/previews/full`,
      caption: null,
      ...overrides,
    };
  }

  let service: AttachmentsService;
  beforeEach(() => {
    service = createBasecampClient({ accountId: "12345", accessToken: "test-token" }).attachments;
  });

  it("creates a direct upload, then PUTs the bytes to its sgid route", async () => {
    const seen: { method: string; url: string; body: unknown; contentType: string | null }[] = [];
    server.use(
      http.post(CREATE_URL, async ({ request }) => {
        seen.push({ method: request.method, url: request.url, body: await request.json(), contentType: null });
        return HttpResponse.json(createAnswer());
      }),
      http.put(PUT_URL, async ({ request }) => {
        seen.push({
          method: request.method,
          url: request.url,
          body: new TextDecoder().decode(await request.arrayBuffer()),
          contentType: request.headers.get("Content-Type"),
        });
        return new HttpResponse(null, { status: 204 });
      }),
    );

    const progress: [number, number][] = [];
    const result = await service.upload(bytes, {
      filename: "logo.png",
      onProgress: (sent, total) => progress.push([sent, total]),
    });

    expect(seen).toHaveLength(2);
    expect(seen[0]).toMatchObject({
      method: "POST",
      url: CREATE_URL,
      body: { blob: { filename: "logo.png", byte_size: 12, content_type: "image/png" } },
    });
    expect(seen[1]).toEqual({ method: "PUT", url: PUT_URL, body: "hello upload", contentType: "image/png" });
    expect(result).toBeInstanceOf(UploadedAttachment);
    expect(result.attachableSgid).toBe(SGID);
    expect(result.filename).toBe("logo.png");
    expect(result.contentType).toBe("image/png");
    expect(result.byteSize).toBe(12);
    expect(result.previewable).toBe(true);
    expect(result.previewStatusUrl).toBe(`${BASE_URL}/attachments/${SGID}.json`);
    expect(progress.at(-1)).toEqual([12, 12]);
  });

  it("ignores a foreign direct_upload.url and PUTs to the sgid route on its own origin", async () => {
    const urls: string[] = [];
    server.use(
      http.post(CREATE_URL, ({ request }) => {
        urls.push(request.url);
        return HttpResponse.json(
          createAnswer({ direct_upload: { url: `https://uploads.example.net/elsewhere/${SGID}`, headers: {} } }),
        );
      }),
      http.put(PUT_URL, ({ request }) => {
        urls.push(request.url);
        return new HttpResponse(null, { status: 204 });
      }),
      http.all("https://uploads.example.net/*", ({ request }) => {
        urls.push(request.url);
        return new HttpResponse(null, { status: 500 });
      }),
    );

    await service.upload(bytes, { filename: "logo.png" });
    expect(urls).toEqual([CREATE_URL, PUT_URL]);
  });

  it("takes a File's name and an ArrayBuffer's length, and falls back to what it sent", async () => {
    const blobs: unknown[] = [];
    server.use(
      http.post(CREATE_URL, async ({ request }) => {
        blobs.push(((await request.json()) as { blob: unknown }).blob);
        return HttpResponse.json({ id: 1, attachable_sgid: SGID, direct_upload: { url: DIRECT_UPLOAD_URL, headers: {} } });
      }),
      http.put(PUT_URL, () => new HttpResponse(null, { status: 204 })),
    );

    const fromFile = await service.upload(new File([bytes], "report.pdf"));
    const buffer = bytes.slice().buffer;
    const fromBuffer = await service.upload(buffer, { filename: "notes.unknownext" });

    expect(blobs).toEqual([
      { filename: "report.pdf", byte_size: 12, content_type: "application/pdf" },
      { filename: "notes.unknownext", byte_size: 12, content_type: "application/octet-stream" },
    ]);
    expect(fromFile.filename).toBe("report.pdf");
    expect(fromFile.contentType).toBe("application/pdf");
    expect(fromBuffer.byteSize).toBe(12);
    expect(fromFile.previewable).toBeUndefined();
  });

  it("prefers a Blob's own type to the filename's extension", async () => {
    const sent: { create?: unknown; put?: string | null } = {};
    server.use(
      http.post(CREATE_URL, async ({ request }) => {
        sent.create = ((await request.json()) as { blob: unknown }).blob;
        return HttpResponse.json({ id: 1, attachable_sgid: SGID, direct_upload: { url: DIRECT_UPLOAD_URL, headers: {} } });
      }),
      http.put(PUT_URL, ({ request }) => {
        sent.put = request.headers.get("Content-Type");
        return new HttpResponse(null, { status: 204 });
      }),
    );

    const result = await service.upload(new Blob(["a,b\n"], { type: "text/csv" }), { filename: "export.txt" });

    expect(sent.create).toEqual({ filename: "export.txt", byte_size: 4, content_type: "text/csv" });
    expect(sent.put).toBe("text/csv");
    expect(result.contentType).toBe("text/csv");
  });

  it("carries the caller's request options to both the create and the PUT", async () => {
    const probes: (string | null)[] = [];
    server.use(
      http.post(CREATE_URL, ({ request }) => {
        probes.push(request.headers.get("X-Caller-Probe"));
        return HttpResponse.json(createAnswer());
      }),
      http.put(PUT_URL, ({ request }) => {
        probes.push(request.headers.get("X-Caller-Probe"));
        return new HttpResponse(null, { status: 204 });
      }),
    );

    await service.upload(bytes, { filename: "logo.png" }, { headers: { "X-Caller-Probe": "both" } });

    expect(probes).toEqual(["both", "both"]);
  });

  it("streams a { stream, size } source and reports its progress", async () => {
    let putBody = "";
    let blob: unknown;
    server.use(
      http.post(CREATE_URL, async ({ request }) => {
        blob = ((await request.json()) as { blob: unknown }).blob;
        return HttpResponse.json(createAnswer());
      }),
      http.put(PUT_URL, async ({ request }) => {
        putBody = new TextDecoder().decode(await request.arrayBuffer());
        return new HttpResponse(null, { status: 204 });
      }),
    );

    const progress: [number, number][] = [];
    await service.upload(
      {
        stream: () =>
          new ReadableStream<Uint8Array>({
            start(controller) {
              controller.enqueue(bytes.slice(0, 5));
              controller.enqueue(bytes.slice(5));
              controller.close();
            },
          }),
        size: 12,
      },
      { filename: "logo.png", onProgress: (sent, total) => progress.push([sent, total]) },
    );

    expect(blob).toEqual({ filename: "logo.png", byte_size: 12, content_type: "image/png" });
    expect(putBody).toBe("hello upload");
    expect(progress).toEqual([
      [5, 12],
      [12, 12],
    ]);
  });

  it("refuses a stream without a size, before any request", async () => {
    let requests = 0;
    server.use(
      http.all(`${BASE_URL}/*`, () => {
        requests++;
        return HttpResponse.json(createAnswer());
      }),
    );
    const stream = new ReadableStream<Uint8Array>();

    for (const source of [{ stream } as unknown as UploadSource, stream as unknown as UploadSource]) {
      const err = await service.upload(source, { filename: "logo.png" }).catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");
    }
    expect(requests).toBe(0);
  });

  it.each([
    ["null", null],
    ["array", []],
    ["number", 42],
  ])("refuses a create answer of JSON %s as api_error, sending no PUT", async (_label, answer) => {
    let requests = 0;
    server.use(
      http.all(`${BASE_URL}/*`, () => {
        requests++;
        return HttpResponse.json(answer);
      }),
    );
    const err = (await service.upload(bytes, { filename: "logo.png" }).catch((e: unknown) => e)) as BasecampError;
    expect(err).toBeInstanceOf(BasecampError);
    expect(err.code).toBe("api_error");
    expect(requests).toBe(1);
  });

  it("forwards completion once when the PUT is retried after a 503", async () => {
    const methods: string[] = [];
    const putBodies: string[] = [];
    let puts = 0;
    server.use(
      http.post(CREATE_URL, () => {
        methods.push("POST");
        return HttpResponse.json(createAnswer());
      }),
      http.put(PUT_URL, async ({ request }) => {
        methods.push("PUT");
        putBodies.push(new TextDecoder().decode(await request.arrayBuffer()));
        puts++;
        return puts === 1
          ? new HttpResponse(null, { status: 503, headers: { "Retry-After": "0" } })
          : new HttpResponse(null, { status: 204 });
      }),
    );
    const progress: [number, number][] = [];
    await service.upload(bytes, { filename: "logo.png", onProgress: (sent, total) => progress.push([sent, total]) });
    expect(methods).toEqual(["POST", "PUT", "PUT"]);
    expect(putBodies).toEqual(["hello upload", "hello upload"]);
    expect(progress).toEqual([[12, 12]]);
  });

  it.each([
    ["missing", {}],
    ["empty", { attachable_sgid: "" }],
    ["numeric", { attachable_sgid: 123 }],
  ])("refuses a create answer with a %s attachable_sgid as api_error, sending no PUT", async (_label, answer) => {
    let requests = 0;
    server.use(
      http.all(`${BASE_URL}/*`, () => {
        requests++;
        return HttpResponse.json({ id: 1, direct_upload: { url: DIRECT_UPLOAD_URL, headers: {} }, ...answer });
      }),
    );
    const err = (await service.upload(bytes, { filename: "logo.png" }).catch((e: unknown) => e)) as BasecampError;
    expect(err).toBeInstanceOf(BasecampError);
    expect(err.code).toBe("api_error");
    expect(requests).toBe(1);
  });

  it("refuses a stream source whose stream is neither a function nor a ReadableStream, before any request", async () => {
    let requests = 0;
    server.use(
      http.all(`${BASE_URL}/*`, () => {
        requests++;
        return HttpResponse.json(createAnswer());
      }),
    );
    for (const stream of [undefined, null, "bytes", 42, {}]) {
      const source = { stream, size: 12 } as unknown as UploadSource;
      const err = (await service.upload(source, { filename: "logo.png" }).catch((e: unknown) => e)) as BasecampError;
      expect(err).toBeInstanceOf(BasecampError);
      expect(err.code).toBe("usage");
    }
    expect(requests).toBe(0);
  });

  it("treats an empty contentType as unset", async () => {
    let blob: unknown;
    server.use(
      http.post(CREATE_URL, async ({ request }) => {
        blob = ((await request.json()) as { blob: unknown }).blob;
        return HttpResponse.json(createAnswer());
      }),
      http.put(PUT_URL, () => new HttpResponse(null, { status: 204 })),
    );
    await service.upload(bytes, { filename: "logo.png", contentType: "" });
    expect(blob).toEqual({ filename: "logo.png", byte_size: 12, content_type: "image/png" });
  });

  it("reports progress exactly once for whole bytes", async () => {
    server.use(
      http.post(CREATE_URL, () => HttpResponse.json(createAnswer())),
      http.put(PUT_URL, () => new HttpResponse(null, { status: 204 })),
    );
    const progress: [number, number][] = [];
    await service.upload(bytes, { filename: "logo.png", onProgress: (sent, total) => progress.push([sent, total]) });
    expect(progress).toEqual([[12, 12]]);
  });

  it("reports (0, 0) for a zero-byte stream", async () => {
    server.use(
      http.post(CREATE_URL, () => HttpResponse.json(createAnswer({ byte_size: 0 }))),
      http.put(PUT_URL, () => new HttpResponse(null, { status: 204 })),
    );
    const progress: [number, number][] = [];
    await service.upload(
      { stream: () => new ReadableStream<Uint8Array>({ start: (c) => c.close() }), size: 0 },
      { filename: "empty.txt", onProgress: (sent, total) => progress.push([sent, total]) },
    );
    expect(progress).toEqual([[0, 0]]);
  });

  it("reports completion once under an app executor that never reports progress", async () => {
    const methods: string[] = [];
    const executorClient = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      executor: async (request) => {
        methods.push(request.method);
        return request.method === "POST"
          ? new Response(JSON.stringify(createAnswer()), { status: 200, headers: { "Content-Type": "application/json" } })
          : new Response(null, { status: 204 });
      },
    });
    const progress: [number, number][] = [];
    await executorClient.attachments.upload(
      { stream: () => new ReadableStream<Uint8Array>({ start: (c) => { c.enqueue(bytes); c.close(); } }), size: 12 },
      { filename: "logo.png", onProgress: (sent, total) => progress.push([sent, total]) },
    );
    expect(methods).toEqual(["POST", "PUT"]);
    expect(progress).toEqual([[12, 12]]);
  });

  it("refuses bytes without a filename, before any request", async () => {
    let requests = 0;
    server.use(
      http.all(`${BASE_URL}/*`, () => {
        requests++;
        return HttpResponse.json(createAnswer());
      }),
    );
    const err = await service.upload(bytes).catch((e: unknown) => e);
    expect((err as BasecampError).code).toBe("usage");
    expect(requests).toBe(0);
  });

  it("supplies the storage hint to a 507 on the create, and sends no PUT", async () => {
    let puts = 0;
    server.use(
      http.post(CREATE_URL, () => HttpResponse.json({}, { status: 507 })),
      http.put(PUT_URL, () => {
        puts++;
        return new HttpResponse(null, { status: 204 });
      }),
    );
    const err = (await service.upload(bytes, { filename: "logo.png" }).catch((e: unknown) => e)) as BasecampError;
    expect(err).toBeInstanceOf(BasecampError);
    expect(err.code).toBe("limit_exceeded");
    expect(err.httpStatus).toBe(507);
    expect(err.hint).toBe(UPLOAD_HINTS.storageFull);
    expect(err.hint).toBe("The account has reached its storage limit. Free up space or upgrade before uploading.");
    expect(puts).toBe(0);
  });

  it.each([
    [404, "not_found", "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload."],
    [403, "forbidden", "This direct upload already holds a file, or you can't upload to it. Start a new upload."],
  ])("supplies the hint to a %i on the PUT", async (status, code, hint) => {
    server.use(
      http.post(CREATE_URL, () => HttpResponse.json(createAnswer())),
      http.put(PUT_URL, () => new HttpResponse(null, { status })),
    );
    const err = (await service.upload(bytes, { filename: "logo.png" }).catch((e: unknown) => e)) as BasecampError;
    expect(err).toBeInstanceOf(BasecampError);
    expect(err.code).toBe(code);
    expect(err.httpStatus).toBe(status);
    expect(err.hint).toBe(hint);
  });

  describe("Content-MD5", () => {
    // The base64 MD5 of "hello upload" (conformance/vectors/content-md5.json).
    const MD5 = "u5DT3gEmPtJ7lZyy7/An+Q==";

    interface Seen {
      method: string;
      md5: string | null;
      body: string;
      headers: Record<string, string>;
    }

    function recordBoth(putStatuses: number[] = []) {
      const seen: Seen[] = [];
      const record = async (request: Request) => {
        const headers: Record<string, string> = {};
        request.headers.forEach((value, name) => { headers[name] = value; });
        seen.push({
          method: request.method,
          md5: request.headers.get("Content-MD5"),
          body: new TextDecoder().decode(await request.arrayBuffer()),
          headers,
        });
      };
      server.use(
        http.post(CREATE_URL, async ({ request }) => {
          await record(request);
          return HttpResponse.json(createAnswer());
        }),
        http.put(PUT_URL, async ({ request }) => {
          await record(request);
          const status = putStatuses.shift() ?? 204;
          return new HttpResponse(null, { status, headers: status === 503 ? { "Retry-After": "0" } : {} });
        }),
      );
      return seen;
    }

    function factory(opens: { count: number }) {
      return () => {
        opens.count++;
        return new ReadableStream<Uint8Array>({
          start(controller) {
            controller.enqueue(bytes.slice(0, 7));
            controller.enqueue(bytes.slice(7));
            controller.close();
          },
        });
      };
    }

    it.each<[string, () => UploadSource]>([
      ["a Uint8Array view into a larger buffer", () => new TextEncoder().encode("xxhello uploadyy").subarray(2, 14)],
      ["an ArrayBuffer", () => bytes.slice().buffer],
      ["a Blob", () => new Blob([bytes], { type: "image/png" })],
      ["a File", () => new File([bytes.slice(0, 5), bytes.slice(5)], "logo.png")],
      ["a stream factory", () => ({ stream: factory({ count: 0 }), size: 12 })],
    ])("sends the bytes' Content-MD5 on the PUT for %s, and none on the create", async (_label, source) => {
      const seen = recordBoth();
      await service.upload(source(), { filename: "logo.png" });
      expect(seen.map((s) => [s.method, s.md5, s.method === "PUT" ? s.body : ""])).toEqual([
        ["POST", null, ""],
        ["PUT", MD5, "hello upload"],
      ]);
    });

    it("resends the same Content-MD5 when the PUT is retried after a 503", async () => {
      const seen = recordBoth([503]);
      await service.upload(bytes, { filename: "logo.png" });
      expect(seen.map((s) => [s.method, s.md5])).toEqual([
        ["POST", null],
        ["PUT", MD5],
        ["PUT", MD5],
      ]);
    });

    it("opens a stream factory once to hash it and once per PUT attempt, reporting no progress for the hash", async () => {
      const seen = recordBoth([503]);
      const opens = { count: 0 };
      const progress: [number, number][] = [];
      await service.upload(
        { stream: factory(opens), size: 12 },
        { filename: "logo.png", onProgress: (sent, total) => progress.push([sent, total]) },
      );
      expect(opens.count).toBe(3);
      expect(seen.map((s) => [s.method, s.md5, s.method === "PUT" ? s.body : ""])).toEqual([
        ["POST", null, ""],
        ["PUT", MD5, "hello upload"],
        ["PUT", MD5, "hello upload"],
      ]);
      // The first PUT's chunks, then nothing once completion is forwarded; the
      // hash, read before either, reports none.
      expect(progress).toEqual([
        [7, 12],
        [12, 12],
      ]);
    });

    it("sends a one-shot ReadableStream without Content-MD5", async () => {
      const seen = recordBoth();
      const stream = new ReadableStream<Uint8Array>({
        start(controller) {
          controller.enqueue(bytes);
          controller.close();
        },
      });
      await service.upload({ stream, size: 12 }, { filename: "logo.png" });
      expect(seen.map((s) => [s.method, s.md5, s.method === "PUT" ? s.body : ""])).toEqual([
        ["POST", null, ""],
        ["PUT", null, "hello upload"],
      ]);
    });

    it("replaces a caller's own Content-MD5 on the PUT, leaves the create's options as given, and mutates nothing", async () => {
      const seen = recordBoth();
      const key = Symbol("probe");
      let configured = 0;
      const options = Object.freeze({
        headers: Object.freeze({ "cOnTeNt-Md5": "d3JvbmcgZGlnZXN0IGhlcmU=", "X-Caller-Probe": "kept" }),
        values: Object.freeze({ [key]: "value" }),
        configure: (request: Request) => {
          configured++;
          request.headers.set("X-Configured", "yes");
        },
      });
      const before = { headers: { ...options.headers }, values: { ...options.values }, configure: options.configure };

      await service.upload(bytes, { filename: "logo.png" }, options);

      const [create, put] = seen;
      // The create carries the caller's options unchanged; the PUT the SDK's digest alone.
      expect(create!.md5).toBe("d3JvbmcgZGlnZXN0IGhlcmU=");
      expect(put!.md5).toBe(MD5);
      expect(Object.keys(put!.headers).filter((name) => name === "content-md5")).toHaveLength(1);
      expect([create!.headers["x-caller-probe"], put!.headers["x-caller-probe"]]).toEqual(["kept", "kept"]);
      expect([create!.headers["x-configured"], put!.headers["x-configured"]]).toEqual(["yes", "yes"]);
      expect(configured).toBe(2);
      expect({ headers: { ...options.headers }, values: { ...options.values }, configure: options.configure }).toEqual(before);
    });

    it("never adds Content-MD5 to the create's options", async () => {
      const seen = recordBoth();
      const options = { headers: { "X-Caller-Probe": "only" } };
      await service.upload(bytes, { filename: "logo.png" }, options);
      expect(seen.map((s) => [s.method, s.md5, s.headers["x-caller-probe"]])).toEqual([
        ["POST", null, "only"],
        ["PUT", MD5, "only"],
      ]);
      expect(options).toEqual({ headers: { "X-Caller-Probe": "only" } });
    });

    it.each<[string, () => ReadableStream<Uint8Array>]>([
      ["errors", () => new ReadableStream<Uint8Array>({ pull: (c) => c.error(new Error("disk gone")) })],
      ["throws on open", () => { throw new Error("disk gone"); }],
    ])("fails before anything is staged when a stream factory %s", async (_label, stream) => {
      let requests = 0;
      server.use(
        http.all(`${BASE_URL}/*`, () => {
          requests++;
          return HttpResponse.json(createAnswer());
        }),
      );
      const err = await service.upload({ stream, size: 12 }, { filename: "logo.png" }).catch((e: unknown) => e);
      expect((err as Error).message).toBe("disk gone");
      expect(requests).toBe(0);
    });
  });

  it("sends both requests with the options as they stood at the call, whatever the caller changes while hashing", async () => {
    const key = Symbol("probe");
    const seen: { method: string; probe: string | null; value: unknown; md5: string | null }[] = [];
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      fetch: async (request: Request) => {
        seen.push({
          method: request.method,
          probe: request.headers.get("X-Caller-Probe"),
          value: requestOptionsFor(request)?.values?.[key],
          md5: request.headers.get("Content-MD5"),
        });
        return request.method === "POST"
          ? new Response(JSON.stringify(createAnswer()), { status: 200, headers: { "Content-Type": "application/json" } })
          : new Response(null, { status: 204 });
      },
    });
    // The first open is the hash's: it waits for the gate.
    let release!: () => void;
    const gate = new Promise<void>((resolve) => { release = resolve; });
    let hashing!: () => void;
    const hashStarted = new Promise<void>((resolve) => { hashing = resolve; });
    let opens = 0;
    const stream = () => {
      const first = opens++ === 0;
      return new ReadableStream<Uint8Array>({
        async pull(controller) {
          if (first) {
            hashing();
            await gate;
          }
          controller.enqueue(bytes);
          controller.close();
        },
      });
    };
    const headers: Record<string, string> = { "X-Caller-Probe": "at-call" };
    const values: Record<symbol, unknown> = { [key]: "at-call" };
    const options = { headers, values };

    const upload = client.attachments.upload({ stream, size: 12 }, { filename: "logo.png" }, options);
    await hashStarted;
    headers["X-Caller-Probe"] = "changed";
    headers["Content-MD5"] = "Y2hhbmdlZA==";
    values[key] = "changed";
    release();
    await upload;

    expect(seen).toEqual([
      { method: "POST", probe: "at-call", value: "at-call", md5: null },
      { method: "PUT", probe: "at-call", value: "at-call", md5: "u5DT3gEmPtJ7lZyy7/An+Q==" },
    ]);
  });

  it("refuses an empty filename or a size that is not a non-negative integer, before any request", async () => {
    let requests = 0;
    server.use(
      http.all(`${BASE_URL}/*`, () => {
        requests++;
        return HttpResponse.json(createAnswer());
      }),
    );
    const stream = () => new ReadableStream<Uint8Array>();
    const attempts = [
      service.upload(bytes, { filename: "" }),
      service.upload(new Blob([bytes]), { filename: "" }),
      ...[-1, 1.5, Number.NaN, Infinity].map((size) => service.upload({ stream, size }, { filename: "logo.png" })),
    ];
    for (const attempt of attempts) {
      const err = await attempt.catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");
    }
    expect(requests).toBe(0);
  });

  it("keeps a hint the server sent", async () => {
    server.use(
      http.post(CREATE_URL, () => HttpResponse.json(createAnswer())),
      http.put(PUT_URL, () => HttpResponse.json({ error: "gone", error_description: "Server says why" }, { status: 404 })),
    );
    const err = (await service.upload(bytes, { filename: "logo.png" }).catch((e: unknown) => e)) as BasecampError;
    expect(err.code).toBe("not_found");
    expect(err.hint).toBe("Server says why");
  });

  describe("contentTypeForFilename", () => {
    it("names a type only for the table's own extensions", () => {
      expect(contentTypeForFilename("logo.PNG")).toBe("image/png");
      for (const name of ["notes.constructor", "x.__proto__", "x.toString", "x.hasOwnProperty", "x.valueOf"]) {
        expect(contentTypeForFilename(name), name).toBeUndefined();
      }
    });

    it("sends application/octet-stream for an extension named like an Object property", async () => {
      const types: unknown[] = [];
      server.use(
        http.post(CREATE_URL, async ({ request }) => {
          types.push(((await request.json()) as { blob: { content_type: unknown } }).blob.content_type);
          return HttpResponse.json(createAnswer());
        }),
        http.put(PUT_URL, () => new HttpResponse(null, { status: 204 })),
      );
      for (const filename of ["notes.constructor", "x.__proto__", "x.toString"]) {
        await service.upload(bytes, { filename });
      }
      expect(types).toEqual(["application/octet-stream", "application/octet-stream", "application/octet-stream"]);
    });
  });

  describe("richTextTag", () => {
    const attachment = new UploadedAttachment(`a&b<c>"d'e`, "logo.png", "image/png", 12);

    it("renders the sgid alone without a caption", () => {
      expect(new UploadedAttachment(SGID, "logo.png", "image/png", 12).richTextTag()).toBe(
        `<bc-attachment sgid="${SGID}"></bc-attachment>`,
      );
    });

    it("escapes the sgid and the caption for an HTML attribute", () => {
      expect(attachment.richTextTag()).toBe(`<bc-attachment sgid="a&amp;b&lt;c&gt;&quot;d&#39;e"></bc-attachment>`);
      expect(attachment.richTextTag(`Tom & Jerry's <"logo">`)).toBe(
        `<bc-attachment sgid="a&amp;b&lt;c&gt;&quot;d&#39;e" caption="Tom &amp; Jerry&#39;s &lt;&quot;logo&quot;&gt;"></bc-attachment>`,
      );
    });
  });
});
