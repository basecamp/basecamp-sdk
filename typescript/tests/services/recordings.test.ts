/**
 * Tests for the Recordings service (generated from OpenAPI spec)
 *
 * Tests pagination (ListResult return type), bucket array ergonomics,
 * and all CRUD operations.
 */
import { describe, it, expect, vi, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import type { RecordingsService } from "../../src/generated/services/recordings.js";
import { BasecampError } from "../../src/errors.js";
import { ListResult } from "../../src/pagination.js";
import { createBasecampClient } from "../../src/client.js";
import recordingFixture from "../../../spec/fixtures/recordings/get.json" with { type: "json" };
import toolFixture from "../../../spec/fixtures/recordings/get_tool.json" with { type: "json" };
import backlinksFixture from "../../../spec/fixtures/recordings/backlinks.json" with { type: "json" };

const BASE_URL = "https://3.basecampapi.com/12345";

describe("RecordingsService", () => {
  let service: RecordingsService;

  beforeEach(() => {
    vi.clearAllMocks();
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
    });
    service = client.recordings;
  });

  describe("list", () => {
    it("should list recordings by type and return ListResult", async () => {
      const recordings = [
        {
          id: 1001,
          type: "Todo",
          title: "Task 1",
          status: "active",
          // The generic recording projection carries the matching type's
          // rich-text companion array; a Todo recording surfaces
          // description_attachments (empty here — the Todo has no inline files).
          description_attachments: [],
        },
        { id: 1002, type: "Todo", title: "Task 2", status: "active" },
      ];

      server.use(
        http.get(`${BASE_URL}/projects/recordings.json`, ({ request }) => {
          const url = new URL(request.url);
          expect(url.searchParams.get("type")).toBe("Todo");
          return HttpResponse.json(recordings, {
            headers: { "X-Total-Count": "2" },
          });
        }),
      );

      const result = await service.list("Todo");

      expect(result).toBeInstanceOf(ListResult);
      expect(result).toHaveLength(2);
      expect(result[0].type).toBe("Todo");
      // The optional projection array surfaces on the matching-type recording.
      expect(result[0].description_attachments).toEqual([]);
      expect(result.meta.totalCount).toBe(2);
    });

    it("should include optional filters in query", async () => {
      // Held in an object, not a `let`: control-flow analysis cannot see the
      // assignment inside the handler closure, so a `let ... = null` binding
      // narrows to `null`, so reading `.searchParams` off it is a `never`. The
      // optional chaining still makes an unrun handler fail the assertions.
      const captured: { url?: URL } = {};

      server.use(
        http.get(`${BASE_URL}/projects/recordings.json`, ({ request }) => {
          captured.url = new URL(request.url);
          return HttpResponse.json([]);
        }),
      );

      // bucket is number[] → joined as CSV string in the query
      await service.list("Document", {
        bucket: [123],
        status: "archived",
        sort: "updated_at",
        direction: "asc",
      });

      expect(captured.url?.searchParams.get("type")).toBe("Document");
      expect(captured.url?.searchParams.get("bucket")).toBe("123");
      expect(captured.url?.searchParams.get("status")).toBe("archived");
      expect(captured.url?.searchParams.get("sort")).toBe("updated_at");
      expect(captured.url?.searchParams.get("direction")).toBe("asc");
    });

    it("should join multiple bucket IDs as CSV", async () => {
      // Object-held for the same reason as above.
      const captured: { url?: URL } = {};

      server.use(
        http.get(`${BASE_URL}/projects/recordings.json`, ({ request }) => {
          captured.url = new URL(request.url);
          return HttpResponse.json([]);
        }),
      );

      await service.list("Todo", { bucket: [1, 2, 3] });

      expect(captured.url?.searchParams.get("bucket")).toBe("1,2,3");
    });

    it("should return empty ListResult when no recordings", async () => {
      server.use(
        http.get(`${BASE_URL}/projects/recordings.json`, () => {
          return HttpResponse.json([], {
            headers: { "X-Total-Count": "0" },
          });
        }),
      );

      const result = await service.list("Todo");

      expect(result).toHaveLength(0);
      expect(result.meta.totalCount).toBe(0);
    });
  });

  describe("spotlight", () => {
    it("should spotlight a recording on the canonical flat route", async () => {
      const recording = { id: 3001, type: "Message", title: "Launch", status: "active" };
      server.use(
        http.post(`${BASE_URL}/recordings/3001/spotlight.json`, () => {
          return HttpResponse.json(recording, { status: 201 });
        }),
      );

      await expect(service.spotlight(3001)).resolves.toEqual(recording);
    });

    it("should surface ineligible-recording errors", async () => {
      server.use(
        http.post(`${BASE_URL}/recordings/3001/spotlight.json`, () => {
          return HttpResponse.json({ errors: ["Recording cannot be spotlighted"] }, { status: 422 });
        }),
      );

      await expect(service.spotlight(3001)).rejects.toThrow(BasecampError);
    });
  });

  describe("unspotlight", () => {
    it("should remove a spotlight on the canonical flat route", async () => {
      server.use(
        http.delete(`${BASE_URL}/recordings/3001/spotlight.json`, () => {
          return new HttpResponse(null, { status: 204 });
        }),
      );

      await expect(service.unspotlight(3001)).resolves.toBeUndefined();
    });

    it("should surface permission errors", async () => {
      server.use(
        http.delete(`${BASE_URL}/recordings/3001/spotlight.json`, () => {
          return new HttpResponse(null, { status: 403 });
        }),
      );

      await expect(service.unspotlight(3001)).rejects.toThrow(BasecampError);
    });
  });

  describe("moveToVault", () => {
    it("should post the destination vault, and the position only when given", async () => {
      const bodies: unknown[] = [];
      server.use(
        http.post(`${BASE_URL}/recordings/3001/filing.json`, async ({ request }) => {
          bodies.push(await request.json());
          return new HttpResponse(null, { status: 204 });
        }),
      );

      await expect(service.moveToVault(3001, { parentId: 4001 })).resolves.toBeUndefined();
      await expect(service.moveToVault(3001, { parentId: 4001, position: 2 })).resolves.toBeUndefined();
      expect(bodies).toEqual([{ parent_id: 4001 }, { parent_id: 4001, position: 2 }]);
    });

    it("should surface the reason a refused move gives", async () => {
      server.use(
        http.post(`${BASE_URL}/recordings/3001/filing.json`, () => {
          return HttpResponse.json({ error: "Parent must not be self or descendant" }, { status: 422 });
        }),
      );

      const error = await service.moveToVault(3001, { parentId: 4001 }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(422);
      expect((error as BasecampError).message).toContain("Parent must not be self or descendant");
    });

    it("should surface a refusal without a body", async () => {
      server.use(
        http.post(`${BASE_URL}/recordings/3001/filing.json`, () => {
          return new HttpResponse(null, { status: 403 });
        }),
      );

      const error = await service.moveToVault(3001, { parentId: 4001 }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(403);
    });
  });

  describe("move", () => {
    it("should post the destination and return the pending filing", async () => {
      let body: unknown;
      server.use(
        http.post(`${BASE_URL}/recordings/3001/moves.json`, async ({ request }) => {
          body = await request.json();
          return HttpResponse.json(
            { id: 4, status: "pending", type: "Move", source_recording_id: 3001, url: `${BASE_URL}/filings/4.json` },
            { status: 201, headers: { Location: `${BASE_URL}/filings/4.json` } },
          );
        }),
      );

      const filing = await service.move(3001, { filingDestinationId: 4001 });

      expect(body).toEqual({ filing_destination_id: 4001 });
      expect(filing).toEqual({
        id: 4,
        status: "pending",
        type: "Move",
        source_recording_id: 3001,
        url: `${BASE_URL}/filings/4.json`,
      });
    });

    it("should surface a refused move", async () => {
      server.use(
        http.post(`${BASE_URL}/recordings/3001/moves.json`, () => {
          return HttpResponse.json({ status: 422, error: "Unprocessable Entity" }, { status: 422 });
        }),
      );

      const error = await service.move(3001, { filingDestinationId: 4001 }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(422);
    });
  });

  describe("copy", () => {
    it("should post the destination and include_comments", async () => {
      let body: unknown;
      server.use(
        http.post(`${BASE_URL}/recordings/3001/copies.json`, async ({ request }) => {
          body = await request.json();
          return HttpResponse.json(
            { id: 5, status: "pending", type: "Copy", source_recording_id: 3001, url: `${BASE_URL}/filings/5.json` },
            { status: 201 },
          );
        }),
      );

      const filing = await service.copy(3001, { destinationProjectId: 2001, includeComments: true });

      expect(body).toEqual({ destination_project_id: 2001, include_comments: true });
      expect(filing.type).toBe("Copy");
      expect(filing.destination_recording).toBeUndefined();
    });

    it("should send a copy once, even on a 503", async () => {
      let attempts = 0;
      server.use(
        http.post(`${BASE_URL}/recordings/3001/copies.json`, () => {
          attempts++;
          return new HttpResponse(null, { status: 503 });
        }),
      );

      const error = await service.copy(3001, { filingDestinationId: 4001 }).catch((e: unknown) => e);
      expect(attempts).toBe(1);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(503);
    });
  });

  describe("get", () => {
    it("should read a recording without knowing its type", async () => {
      server.use(
        http.get(`${BASE_URL}/recordings/1069479351.json`, () => HttpResponse.json(recordingFixture)),
      );

      const recording = await service.get(1069479351);

      expect(recording.type).toBe("Message");
      expect(recording.parent).toMatchObject({ id: 1069479338, type: "Message::Board" });
      expect(recording.bucket).toEqual({ id: 2085958499, name: "The Leto Laptop", type: "Project" });
    });

    it("should read a dock tool, which has no parent", async () => {
      server.use(
        http.get(`${BASE_URL}/recordings/1069479338.json`, () => HttpResponse.json(toolFixture)),
      );

      const recording = await service.get(1069479338);

      expect(recording.type).toBe("Message::Board");
      expect(recording.parent).toBeUndefined();
      expect(recording.bucket.id).toBe(2085958499);
    });

    it("should surface a missing recording as not found", async () => {
      server.use(
        http.get(`${BASE_URL}/recordings/9999.json`, () => new HttpResponse(null, { status: 404 })),
      );

      const error = await service.get(9999).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("not_found");
    });
  });

  describe("getFiling", () => {
    it("should return a completed filing with the recording it made", async () => {
      const destination = {
        id: 1069480270,
        type: "Kanban::Card",
        url: `${BASE_URL}/buckets/2001/card_tables/cards/1069480270.json`,
        app_url: "https://3.basecamp.com/12345/buckets/2001/card_tables/cards/1069480270",
      };
      server.use(
        http.get(`${BASE_URL}/filings/4.json`, () => {
          return HttpResponse.json({
            id: 4,
            status: "completed",
            type: "Move",
            source_recording_id: 3001,
            url: `${BASE_URL}/filings/4.json`,
            destination_recording: destination,
          });
        }),
      );

      const filing = await service.getFiling(4);

      expect(filing.status).toBe("completed");
      expect(filing.destination_recording).toEqual(destination);
    });

    it("should surface another person's filing as not found", async () => {
      server.use(
        http.get(`${BASE_URL}/filings/4.json`, () => {
          return HttpResponse.json({ status: 404, error: "Not Found" }, { status: 404 });
        }),
      );

      const error = await service.getFiling(4).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("not_found");
    });
  });

  describe("trash", () => {
    it("should move a recording to trash", async () => {
      server.use(
        http.put(`${BASE_URL}/recordings/3001/status/trashed.json`, () => {
          return new HttpResponse(null, { status: 204 });
        }),
      );

      await expect(service.trash(3001)).resolves.toBeUndefined();
    });

    it("should throw error for non-existent recording", async () => {
      server.use(
        http.put(`${BASE_URL}/recordings/9999/status/trashed.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        }),
      );

      await expect(service.trash(9999)).rejects.toThrow(BasecampError);
    });
  });

  describe("archive", () => {
    it("should archive a recording", async () => {
      server.use(
        http.put(`${BASE_URL}/recordings/3001/status/archived.json`, () => {
          return new HttpResponse(null, { status: 204 });
        }),
      );

      await expect(service.archive(3001)).resolves.toBeUndefined();
    });

    it("should throw error for non-existent recording", async () => {
      server.use(
        http.put(`${BASE_URL}/recordings/9999/status/archived.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        }),
      );

      await expect(service.archive(9999)).rejects.toThrow(BasecampError);
    });
  });

  describe("unarchive", () => {
    it("should unarchive a recording", async () => {
      server.use(
        http.put(`${BASE_URL}/recordings/3001/status/active.json`, () => {
          return new HttpResponse(null, { status: 204 });
        }),
      );

      await expect(service.unarchive(3001)).resolves.toBeUndefined();
    });

    it("should throw error for non-existent recording", async () => {
      server.use(
        http.put(`${BASE_URL}/recordings/9999/status/active.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        }),
      );

      await expect(service.unarchive(9999)).rejects.toThrow(BasecampError);
    });
  });

  describe("listBacklinks", () => {
    it("lists the recordings that link to this one, with the text around the link", async () => {
      server.use(http.get(`${BASE_URL}/recordings/3001/backlinks.json`, () => HttpResponse.json(backlinksFixture)));

      const [todo, line] = await service.listBacklinks(3001);

      expect(todo).toMatchObject({ type: "Todo", referenced_at: "2026-07-19T14:22:11.000Z", excerpt_highlight: "Research findings" });
      expect(todo.excerpt).toContain(todo.excerpt_highlight);
      expect(todo.ping_title).toBeUndefined();
      expect(line).toMatchObject({ excerpt: null, excerpt_highlight: null, ping_title: "Annie B." });
    });

    it("should throw for a recording the caller can't see", async () => {
      server.use(http.get(`${BASE_URL}/recordings/9999/backlinks.json`, () => new HttpResponse(null, { status: 404 })));

      await expect(service.listBacklinks(9999)).rejects.toMatchObject({ code: "not_found" });
    });
  });

  // Note: setClientVisibility() is on ClientVisibilityService in generated services
  // Use client.clientVisibility.setVisibility(recordingId, { visibleToClients: true })
});
