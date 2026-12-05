/**
 * Tests for the TodosetsService (generated from OpenAPI spec)
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";
import todosetFixture from "../../../spec/fixtures/todosets/get.json" with { type: "json" };

const BASE_URL = "https://3.basecampapi.com/12345";

const sampleTodoset = (id = 1) => ({
  id,
  title: "To-dos",
  name: "To-dos",
  todolists_count: 3,
  todolists_url: `${BASE_URL}/buckets/100/todosets/${id}/todolists.json`,
  created_at: "2024-01-15T10:00:00Z",
  updated_at: "2024-01-15T10:00:00Z",
});

describe("TodosetsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("get", () => {
    it("should return a single todoset", async () => {
      const todosetId = 42;

      server.use(
        http.get(`${BASE_URL}/todosets/${todosetId}.json`, () => {
          return HttpResponse.json(sampleTodoset(todosetId));
        })
      );

      const todoset = await client.todosets.get(todosetId);
      expect(todoset.id).toBe(todosetId);
      expect(todoset.name).toBe("To-dos");
    });

    it("should throw not_found for missing todoset", async () => {
      server.use(
        http.get(`${BASE_URL}/todosets/999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.todosets.get(999)).rejects.toThrow(BasecampError);
    });

    it("reads the list previews, the hill chart URL and the app_todoslists_url Basecamp sends", async () => {
      server.use(
        http.get(`${BASE_URL}/todosets/1069479338.json`, () => {
          return HttpResponse.json(todosetFixture);
        })
      );

      const todoset = await client.todosets.get(1069479338);
      expect(todoset.todolists?.map((l) => l.id)).toEqual([1069479519, 1069479530]);
      expect(todoset.todolists?.[0]?.completed_ratio).toBe("0/3");
      expect(todoset.todolists?.[0]?.description).toBe("<div>Parts and wiring for the locator.</div>");
      expect(todoset.todolists?.[1]?.description).toBeNull();
      expect(todoset.hill_chart_url).toBe(
        "https://3.basecampapi.com/195539477/buckets/2085958500/todosets/1069479338/hill.json"
      );
      expect(todoset.app_todoslists_url).toBe(
        "https://3.basecamp.com/195539477/buckets/2085958500/todosets/1069479338/todolists"
      );
      expect(todoset.app_todolists_url).toBeUndefined();
    });
  });
});
