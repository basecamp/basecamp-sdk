/**
 * Tests for the Vaults service (generated from OpenAPI spec)
 *
 * Note: Generated services are spec-conformant:
 * - Client-side check: create() rejects a missing title; the API validates the rest
 */
import { describe, it, expect, vi, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import type { VaultsService } from "../../src/generated/services/vaults.js";
import { BasecampError } from "../../src/errors.js";
import { createBasecampClient } from "../../src/client.js";

const BASE_URL = "https://3.basecampapi.com/12345";

describe("VaultsService", () => {
  let service: VaultsService;

  beforeEach(() => {
    vi.clearAllMocks();
    const client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
    });
    service = client.vaults;
  });

  describe("get", () => {
    it("should return a vault by ID", async () => {
      const vault = {
        id: 1001,
        title: "Documents Folder",
        status: "active",
        visible_to_clients: false,
        documents_count: 5,
        uploads_count: 10,
        vaults_count: 2,
      };

      server.use(
        http.get(`${BASE_URL}/vaults/1001.json`, () => {
          return HttpResponse.json(vault);
        })
      );

      const result = await service.get(1001);

      expect(result.id).toBe(1001);
      expect(result.title).toBe("Documents Folder");
      expect(result.documents_count).toBe(5);
    });

    it("should throw not_found error for 404 response", async () => {
      server.use(
        http.get(`${BASE_URL}/vaults/9999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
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
    it("should return child vaults", async () => {
      const vaults = [
        { id: 2001, title: "Subfolder 1", status: "active" },
        { id: 2002, title: "Subfolder 2", status: "active" },
      ];

      server.use(
        http.get(`${BASE_URL}/vaults/1001/vaults.json`, () => {
          return HttpResponse.json(vaults);
        })
      );

      const result = await service.list(1001);

      expect(result).toHaveLength(2);
      expect(result[0].title).toBe("Subfolder 1");
      expect(result[1].title).toBe("Subfolder 2");
    });

    it("should return empty array when no child vaults", async () => {
      server.use(
        http.get(`${BASE_URL}/vaults/1001/vaults.json`, () => {
          return HttpResponse.json([]);
        })
      );

      const result = await service.list(1001);

      expect(result).toHaveLength(0);
    });
  });

  describe("create", () => {
    it("should create a new vault", async () => {
      const newVault = {
        id: 3001,
        title: "New Folder",
        status: "active",
      };

      server.use(
        http.post(`${BASE_URL}/vaults/1001/vaults.json`, () => {
          return HttpResponse.json(newVault);
        })
      );

      const result = await service.create(1001, { title: "New Folder" });

      expect(result.id).toBe(3001);
      expect(result.title).toBe("New Folder");
    });

    it("should send title in request body", async () => {
      // Held in an object rather than a bare `let`: TS's control-flow analysis
      // cannot see the assignment inside the MSW handler closure, so a
      // `let x: T | null = null` narrows to `null` at the assertion below and
      // the property read becomes an error on `never`.
      const captured: { body?: { title?: string } } = {};

      server.use(
        http.post(`${BASE_URL}/vaults/1001/vaults.json`, async ({ request }) => {
          captured.body = (await request.json()) as { title?: string };
          return HttpResponse.json({ id: 1, title: "Test" });
        })
      );

      await service.create(1001, { title: "My New Folder" });

      expect(captured.body?.title).toBe("My New Folder");
    });

    // Client-side validation short-circuits before any HTTP call. No MSW handler
    // is registered here, so a leaked request fails via onUnhandledRequest: "error".
    it("rejects a missing title", async () => {
      await expect(
        service.create(1001, { title: "" })
      ).rejects.toMatchObject({ code: "validation", message: "Title is required" });
    });
  });

  describe("update", () => {
    it("should update an existing vault", async () => {
      const updatedVault = {
        id: 1001,
        title: "Renamed Folder",
        status: "active",
      };

      server.use(
        http.put(`${BASE_URL}/vaults/1001.json`, () => {
          return HttpResponse.json(updatedVault);
        })
      );

      const result = await service.update(1001, { title: "Renamed Folder" });

      expect(result.title).toBe("Renamed Folder");
    });

    it("should send title in request body", async () => {
      // See the note in `create` above: a `let` assigned only inside the MSW
      // handler closure narrows to `null` for the assertion.
      const captured: { body?: { title?: string } } = {};

      server.use(
        http.put(`${BASE_URL}/vaults/1001.json`, async ({ request }) => {
          captured.body = (await request.json()) as { title?: string };
          return HttpResponse.json({ id: 1001, title: "Updated" });
        })
      );

      await service.update(1001, { title: "Updated Title" });

      expect(captured.body?.title).toBe("Updated Title");
    });
  });
});
