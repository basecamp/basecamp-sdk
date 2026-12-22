/**
 * Tests for the Documents service.
 *
 * Notes:
 * - Client-side check: create() rejects a missing title; the API validates the rest
 * - No domain-specific trash() (use recordings.trash())
 * - The write surface is a triad: `replace` is the generated PUT of the whole
 *   writable state (an unset field is sent cleared), `update` is one PUT of the
 *   fields set, and `edit` is a GET and a PUT of the fields its callback
 *   assigned (`services/documents-extensions.ts`). Basecamp keeps every field
 *   an update leaves out (bc3#15113).
 */
import { describe, it, expect, vi, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import type { JsonBodyType } from "msw";
import { server } from "../setup.js";
import type { DocumentsService } from "../../src/services/documents-extensions.js";
import { BasecampError, ContentVersionConflictError } from "../../src/errors.js";
import { createBasecampClient } from "../../src/client.js";

const BASE_URL = "https://3.basecampapi.com/12345";

/** A GET-shaped Document, with the two writable fields the triad round-trips. */
const sampleDocument = (id = 5001, overrides: Record<string, unknown> = {}) => ({
  id,
  title: "Project Overview",
  content: "<div>The plan so far.</div>",
  content_attachments: [],
  status: "active",
  created_at: "2022-11-22T08:30:00.000Z",
  updated_at: "2022-11-22T08:30:00.000Z",
  ...overrides,
});

describe("DocumentsService", () => {
  let service: DocumentsService;

  beforeEach(() => {
    vi.clearAllMocks();
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
    });
    service = client.documents;
  });

  describe("get", () => {
    it("should return a document by ID", async () => {
      const document = {
        id: 5001,
        title: "Meeting Notes",
        content: "<p>Notes from the meeting...</p>",
        content_attachments: [],
        status: "active",
        comments_count: 3,
      };

      server.use(
        http.get(`${BASE_URL}/documents/5001.json`, () => {
          return HttpResponse.json(document);
        }),
      );

      const result = await service.get(5001);

      expect(result.id).toBe(5001);
      expect(result.title).toBe("Meeting Notes");
      expect(result.content).toContain("Notes from the meeting");
    });

    it("should throw not_found error for 404 response", async () => {
      server.use(
        http.get(`${BASE_URL}/documents/9999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        }),
      );

      await expect(service.get(9999)).rejects.toThrow(BasecampError);

      try {
        await service.get(9999);
      } catch (err) {
        expect((err as BasecampError).code).toBe("not_found");
      }
    });
  });

  describe("list", () => {
    it("should return documents in a vault", async () => {
      const documents = [
        { id: 5001, title: "Document 1", status: "active" },
        { id: 5002, title: "Document 2", status: "active" },
      ];

      server.use(
        http.get(`${BASE_URL}/vaults/1001/documents.json`, () => {
          return HttpResponse.json(documents);
        }),
      );

      const result = await service.list(1001);

      expect(result).toHaveLength(2);
      expect(result[0].title).toBe("Document 1");
      expect(result[1].title).toBe("Document 2");
    });

    it("should return empty array when no documents", async () => {
      server.use(
        http.get(`${BASE_URL}/vaults/1001/documents.json`, () => {
          return HttpResponse.json([]);
        }),
      );

      const result = await service.list(1001);

      expect(result).toHaveLength(0);
    });
  });

  describe("create", () => {
    it("should create a new document", async () => {
      const newDocument = {
        id: 6001,
        title: "New Document",
        content: "<p>Content here</p>",
        content_attachments: [],
        status: "active",
      };

      server.use(
        http.post(`${BASE_URL}/vaults/1001/documents.json`, () => {
          return HttpResponse.json(newDocument);
        }),
      );

      const result = await service.create(1001, {
        title: "New Document",
        content: "<p>Content here</p>",
      });

      expect(result.id).toBe(6001);
      expect(result.title).toBe("New Document");
    });

    it("should pass subscriptions in request body", async () => {
      server.use(
        http.post(
          `${BASE_URL}/vaults/1001/documents.json`,
          async ({ request }) => {
            const body = (await request.json()) as Record<string, unknown>;
            expect(body.subscriptions).toEqual([111, 222]);
            return HttpResponse.json({ id: 6002, title: "Test" });
          },
        ),
      );

      const result = await service.create(1001, {
        title: "Quiet Doc",
        subscriptions: [111, 222],
      });
      expect(result.id).toBe(6002);
    });

    it("should send all fields in request body", async () => {
      // Held in an object rather than a bare `let`: TS's control-flow analysis
      // cannot see the assignment inside the MSW handler closure, so a
      // `let x: T | null = null` narrows to `null` at the assertions below and
      // every property read becomes an error on `never`. A property of a const
      // object is not narrowed that way.
      const captured: {
        body?: { title?: string; content?: string; status?: string };
      } = {};

      server.use(
        http.post(
          `${BASE_URL}/vaults/1001/documents.json`,
          async ({ request }) => {
            captured.body = (await request.json()) as {
              title?: string;
              content?: string;
              status?: string;
            };
            return HttpResponse.json({ id: 1, title: "Test" });
          },
        ),
      );

      await service.create(1001, {
        title: "Test Doc",
        content: "<h1>Hello</h1>",
        status: "drafted",
      });

      expect(captured.body?.title).toBe("Test Doc");
      expect(captured.body?.content).toBe("<h1>Hello</h1>");
      expect(captured.body?.status).toBe("drafted");
    });

    // Client-side validation short-circuits before any HTTP call. No MSW handler
    // is registered here, so a leaked request fails via onUnhandledRequest: "error".
    it("rejects a missing title", async () => {
      await expect(
        service.create(1001, { title: "" })
      ).rejects.toMatchObject({ code: "validation", message: "Title is required" });
    });
  });

  describe("replace", () => {
    it("sends every unset clearable field as cleared, with no GET", async () => {
      const requests: string[] = [];
      let putBody: Record<string, unknown> = {};

      server.use(
        http.get(`${BASE_URL}/documents/5001.json`, () => {
          requests.push("GET");
          return HttpResponse.json(sampleDocument());
        }),
        http.put(`${BASE_URL}/documents/5001.json`, async ({ request }) => {
          requests.push("PUT");
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleDocument(5001, { title: "the whole new document" }));
        }),
      );

      const result = await service.replace(5001, { title: "the whole new document" });

      expect(result.id).toBe(5001);
      // replace is the deliberate overwrite — it reads nothing first.
      expect(requests).toEqual(["PUT"]);
      // The unset field is sent as "" (explicitClears), so the replace clears
      // it whether or not the server clears what a body omits. That is the
      // whole reason `update`/`edit` exist.
      expect(putBody).toEqual({ title: "the whole new document", content: "" });
    });

    it("fills an unset title too, and keeps a caller's own empty content", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.put(`${BASE_URL}/documents/5001.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleDocument(5001));
        }),
      );

      await service.replace(5001, { content: "" });
      expect(putBody).toEqual({ title: "", content: "" });
    });

    it("sends a request that sets no member as it is: an empty body, not a clear of both", async () => {
      let raw = "unset";
      server.use(
        http.put(`${BASE_URL}/documents/5001.json`, async ({ request }) => {
          raw = await request.text();
          return HttpResponse.json(sampleDocument(5001));
        }),
      );

      await service.replace(5001, {});
      expect(JSON.parse(raw)).toEqual({});
    });

    it("sends both fields when both are given", async () => {
      let putBody: Record<string, unknown> = {};

      server.use(
        http.put(`${BASE_URL}/documents/5001.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(
            sampleDocument(5001, { title: "Updated Title", content: "<p>Updated content</p>" }),
          );
        }),
      );

      const result = await service.replace(5001, {
        title: "Updated Title",
        content: "<p>Updated content</p>",
      });

      expect(result.title).toBe("Updated Title");
      expect(result.content).toContain("Updated content");
      expect(putBody.title).toBe("Updated Title");
      expect(putBody.content).toBe("<p>Updated content</p>");
    });

    it("surfaces a 404 as BasecampError", async () => {
      server.use(
        http.put(`${BASE_URL}/documents/9999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        }),
      );

      await expect(service.replace(9999, { title: "gone" })).rejects.toThrow(BasecampError);
    });
  });

  // update and edit go through the generated protected replacePartial, which
  // sends exactly the members it is given. Basecamp keeps every field an update
  // leaves out (bc3#15113).
  function capture(document = sampleDocument()) {
    const requests: string[] = [];
    const bodies: Record<string, unknown>[] = [];
    server.use(
      http.get(`${BASE_URL}/documents/5001.json`, () => {
        requests.push("GET");
        return HttpResponse.json(document as JsonBodyType);
      }),
      http.put(`${BASE_URL}/documents/5001.json`, async ({ request }) => {
        requests.push("PUT");
        bodies.push((await request.json()) as Record<string, unknown>);
        return HttpResponse.json(document as JsonBodyType);
      }),
    );
    return { requests, bodies };
  }

  describe("update", () => {
    it("is one PUT of exactly the fields set, with no GET", async () => {
      const { requests, bodies } = capture();
      const document = await service.update(5001, { title: "Q3 Plan" });
      expect(document.id).toBe(5001);
      expect(requests).toEqual(["PUT"]);
      expect(bodies).toEqual([{ title: "Q3 Plan" }]);
    });

    it("sends an explicit empty string as a clear", async () => {
      const { bodies } = capture();
      await service.update(5001, { content: "" });
      await service.update(5001, { title: "" });
      expect(bodies).toEqual([{ content: "" }, { title: "" }]);
    });

    it("sends a request that sets nothing as an empty body, and null as unset", async () => {
      const { bodies } = capture();
      await service.update(5001, {});
      await service.update(5001, { title: null } as never);
      expect(bodies).toEqual([{}, {}]);
    });

    it("hooks observe the one wire operation, ReplaceDocument", async () => {
      const operations: string[] = [];
      const hooked = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        hooks: { onOperationStart: (info) => { operations.push(info.operation); } },
      });
      capture();
      await hooked.documents.update(5001, { title: "observed" });
      expect(operations).toEqual(["ReplaceDocument"]);
    });
  });

  describe("content_version", () => {
    /** A read at one version, and a PUT refused because someone saved another since. */
    const stale = () => {
      const seen: unknown[] = [];
      server.use(
        http.get(`${BASE_URL}/documents/5001.json`, () => {
          seen.push("GET");
          return HttpResponse.json(sampleDocument(5001, { content_version: "1069479400" }));
        }),
        http.put(`${BASE_URL}/documents/5001.json`, async ({ request }) => {
          seen.push(await request.json());
          return HttpResponse.json({ error: "It changed.", content_version: "1069479412" }, { status: 409 });
        }),
      );
      return seen;
    };

    it("update and replace send the version given, and none when none is given", async () => {
      const { requests, bodies } = capture();
      await service.update(5001, { content: "new", contentVersion: "1" });
      await service.update(5001, { content: "new" });
      await service.replace(5001, { title: "T", contentVersion: "1" });
      expect(requests).toEqual(["PUT", "PUT", "PUT"]);
      expect(bodies).toEqual([
        { content: "new", content_version: "1" },
        { content: "new" },
        { title: "T", content: "", content_version: "1" },
      ]);
    });

    it("replace given only a version clears nothing", async () => {
      const { bodies } = capture();
      await service.replace(5001, { contentVersion: "1" });
      expect(bodies).toEqual([{ content_version: "1" }]);
    });

    it("a stale update rejects with the version Basecamp holds now, after one request", async () => {
      const seen = stale();
      const error = await service.update(5001, { content: "new", contentVersion: "1" }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(ContentVersionConflictError);
      expect(error).toMatchObject({ contentVersion: "1069479412", code: "api_error", httpStatus: 409, retryable: false });
      expect(seen).toEqual([{ content: "new", content_version: "1" }]);
    });

    it("an edit saved between edit's read and its write is not overwritten", async () => {
      const seen = stale();
      await expect(service.edit(5001, (d) => { d.title = "New"; })).rejects.toBeInstanceOf(ContentVersionConflictError);
      expect(seen).toEqual(["GET", { title: "New", content_version: "1069479400" }]);
    });

    it("a 409 that names no version stays a plain api_error", async () => {
      server.use(http.put(`${BASE_URL}/documents/5001.json`, () => HttpResponse.json({ error: "Someone is editing" }, { status: 409 })));
      const error = await service.update(5001, { content: "new" }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect(error).not.toBeInstanceOf(ContentVersionConflictError);
      expect(error).toMatchObject({ code: "api_error", httpStatus: 409 });
    });
  });

  describe("edit", () => {
    it("seeds the callback from the read and PUTs only the fields it assigned", async () => {
      const { requests, bodies } = capture();
      let seen: unknown;
      await service.edit(5001, (d) => {
        seen = { ...d };
        d.title = `🚨 ${d.title}`;
      });
      expect(seen).toEqual({ title: "Project Overview", content: "<div>The plan so far.</div>" });
      expect(requests).toEqual(["GET", "PUT"]);
      expect(bodies).toEqual([{ title: "🚨 Project Overview" }]);
    });

    it("sends an assignment of the value the read already holds, and clears by assigning \"\"", async () => {
      const { bodies } = capture();
      await service.edit(5001, (d) => {
        d.title = d.title;
        d.content = "";
      });
      expect(bodies).toEqual([{ title: "Project Overview", content: "" }]);
    });

    it("sends no PUT when the callback assigns nothing, and returns the document it read", async () => {
      const { requests } = capture();
      const document = await service.edit(5001, () => {});
      expect(requests).toEqual(["GET"]);
      expect(document.title).toBe("Project Overview");
    });

    it("aborts without a PUT when the callback throws", async () => {
      const { requests } = capture();
      await expect(
        service.edit(5001, (d) => {
          d.title = "never sent";
          throw new Error("changed my mind");
        }),
      ).rejects.toThrow("changed my mind");
      expect(requests).toEqual(["GET"]);
    });

    it("supports async callbacks", async () => {
      const { bodies } = capture();
      await service.edit(5001, async (d) => {
        await Promise.resolve();
        d.content = "<div>Later.</div>";
      });
      expect(bodies).toEqual([{ content: "<div>Later.</div>" }]);
    });

    it("hooks observe the wire operations GetDocument then ReplaceDocument", async () => {
      const operations: string[] = [];
      const hooked = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        hooks: { onOperationStart: (info) => { operations.push(info.operation); } },
      });
      capture();
      await hooked.documents.edit(5001, (d) => { d.title = "observed"; });
      expect(operations).toEqual(["GetDocument", "ReplaceDocument"]);
    });
  });
});
