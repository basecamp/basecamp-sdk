/**
 * Tests for the TodolistGroupsService (generated from OpenAPI spec)
 *
 * Note: Generated services are spec-conformant:
 * - No get() method (not in API spec)
 * - update() is the group's own route, the one that writes its color. A group's
 *   name and description go through todolists.update()
 * - No domain-specific trash() (use recordings.trash())
 * - Client-side check: create() rejects a missing name; the API validates the rest
 * - reposition() takes a request object, not bare number
 * - ungroupTodolistGroup() is a DELETE whose URI carries a literal ungroup=true
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";

const BASE_URL = "https://3.basecampapi.com/12345";

describe("TodolistGroupsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("list", () => {
    it("should list all groups in a todolist", async () => {
      const todolistId = 222;
      // color and comments_app_url are required on Todolist (#630), and a
      // group IS a Todolist. color is null on both: an uncolored group is the
      // ordinary case, and required-and-nullable means an absent key and an
      // explicit null are different wire facts.
      const mockGroups = [
        {
          id: 1, name: "Phase 1", completed: false, completed_ratio: "3/10",
          color: null,
          comments_app_url: "https://3.basecamp.com/12345/buckets/1/recordings/1/comments",
        },
        {
          id: 2, name: "Phase 2", completed: false, completed_ratio: "0/5",
          color: null,
          comments_app_url: "https://3.basecamp.com/12345/buckets/1/recordings/2/comments",
        },
      ];

      server.use(
        http.get(
          `${BASE_URL}/todolists/${todolistId}/groups.json`,
          () => {
            return HttpResponse.json(mockGroups);
          }
        )
      );

      const groups = await client.todolistGroups.list(todolistId);
      expect(groups).toHaveLength(2);
      expect(groups[0]!.name).toBe("Phase 1");
      expect(groups[1]!.completed_ratio).toBe("0/5");
    });

    it("should return empty array when no groups exist", async () => {
      const todolistId = 222;

      server.use(
        http.get(
          `${BASE_URL}/todolists/${todolistId}/groups.json`,
          () => {
            return HttpResponse.json([]);
          }
        )
      );

      const groups = await client.todolistGroups.list(todolistId);
      expect(groups).toHaveLength(0);
    });
  });

  // Note: get() is not in the API spec - groups can only be listed, created, or repositioned;

  describe("create", () => {
    it("should create a new group in a todolist", async () => {
      const todolistId = 222;
      // A group IS a to-do list on the wire: BC3's
      // todolists/groups/{index,show}.json.jbuilder render
      // todolists/_todolist.json.jbuilder, and the recording partial emits
      // `recordable_type`, which is "Todolist" for both variants. ("Todolist::Group"
      // is a *webhook* recording type — see ruby/lib/basecamp/webhooks/event.rb's
      // TODOLIST_GROUP and go/pkg/basecamp/webhook_event.go's
      // WebhookTypeTodolistGroup — and never appears in this payload.) So the
      // truthful stub carries a description and discriminates structurally:
      // group_position_url (parent is a Todolist), and no groups_url.
      // color and comments_app_url are required on Todolist (#630) — the
      // jbuilder emits color in both branches of its todolist_group?
      // conditional and comments_app_url from a route helper. color is null
      // here because an uncolored group is the ordinary case; the key is
      // still always emitted, and required-and-nullable means absent and null
      // are different wire facts.
      const mockGroup = {
        id: 444,
        name: "New Phase",
        type: "Todolist",
        completed: false,
        description: "<div>Second half of the build</div>",
        description_attachments: [],
        color: null,
        comments_app_url:
          "https://3.basecamp.com/12345/buckets/1/recordings/444/comments",
        group_position_url:
          "https://3.basecampapi.com/12345/buckets/1/todolists/groups/444/position.json",
      };

      server.use(
        http.post(
          `${BASE_URL}/todolists/${todolistId}/groups.json`,
          async ({ request }) => {
            const body = await request.json() as { name: string };
            expect(body.name).toBe("New Phase");
            return HttpResponse.json(mockGroup);
          }
        )
      );

      const group = await client.todolistGroups.create(todolistId, {
        name: "New Phase",
      });
      expect(group.id).toBe(444);
      expect(group.name).toBe("New Phase");
      // create carries the flat Todolist now (#544), description included — the
      // old group projection modelled none.
      expect(group.description).toBe("<div>Second half of the build</div>");
      expect(group.group_position_url).toBe(mockGroup.group_position_url);
    });

    // Client-side validation short-circuits before any HTTP call. No MSW handler
    // is registered here, so a leaked request fails via onUnhandledRequest: "error".
    it("sends a color", async () => {
      let body: unknown;
      server.use(
        http.post(`${BASE_URL}/todolists/222/groups.json`, async ({ request }) => {
          body = await request.json();
          return HttpResponse.json({ id: 333, name: "Phase 1", color: "green" }, { status: 201 });
        })
      );

      await client.todolistGroups.create(222, { name: "Phase 1", color: "green" });

      expect(body).toEqual({ name: "Phase 1", color: "green" });
    });

    it("rejects a missing name", async () => {
      await expect(
        client.todolistGroups.create(1, { name: "" })
      ).rejects.toMatchObject({ code: "validation", message: "Name is required" });
    });
  });

  // Note: update() is not in the API spec

  describe("reposition", () => {
    it("should change the position of a group", async () => {
      const groupId = 333;

      server.use(
        http.put(
          `${BASE_URL}/todolists/groups/${groupId}/position.json`,
          async ({ request }) => {
            const body = await request.json() as { position: number };
            expect(body.position).toBe(1);
            return new HttpResponse(null, { status: 204 });
          }
        )
      );

      // Generated service takes a request object, not bare number
      await expect(
        client.todolistGroups.reposition(groupId, { position: 1 })
      ).resolves.toBeUndefined();
    });

    it("moves the group to another list with parentId", async () => {
      let body: unknown;
      server.use(
        http.put(`${BASE_URL}/todolists/groups/333/position.json`, async ({ request }) => {
          body = await request.json();
          return new HttpResponse(null, { status: 204 });
        })
      );

      await client.todolistGroups.reposition(333, { position: 2, parentId: 444 });

      expect(body).toEqual({ position: 2, parent_id: 444 });
    });
  });

  describe("update", () => {
    it.each([
      [{ color: "green" }, { color: "green" }],
      [{ color: "" }, { color: "" }],
      [{ color: "green", name: "Phase 2" }, { color: "green", name: "Phase 2" }],
    ])("PUTs %o to the group's own route and nothing else", async (req, wire) => {
      let body: unknown;
      server.use(
        http.put(`${BASE_URL}/buckets/1/todolists/222/groups/333.json`, async ({ request }) => {
          body = await request.json();
          return HttpResponse.json({ id: 333, name: "Phase 1", color: "green" });
        })
      );

      const group = await client.todolistGroups.update(1, 222, 333, req);

      expect(body).toEqual(wire);
      expect(group.color).toBe("green");
    });

    // BC3 clears a color the body leaves out, so it can't be forgotten.
    it("refuses a request without a color before sending it", async () => {
      await expect(
        client.todolistGroups.update(1, 222, 333, { name: "Phase 2" } as never)
      ).rejects.toThrow(BasecampError);
    });

    it("throws not_found for a missing group", async () => {
      server.use(
        http.put(`${BASE_URL}/buckets/1/todolists/222/groups/999.json`, () =>
          HttpResponse.json({ error: "Not found" }, { status: 404 })
        )
      );

      await expect(client.todolistGroups.update(1, 222, 999, { color: "green" })).rejects.toMatchObject({
        code: "not_found",
      });
    });
  });

  // The URI literal ?ungroup=true is what makes this an ungroup: the same route
  // without it archives the group. So the query must reach the wire as a real
  // parameter, and the path must not carry it percent-encoded as %3F.
  describe("ungroupTodolistGroup", () => {
    it("sends DELETE with ungroup=true as a query parameter", async () => {
      let seen = "";
      server.use(
        http.delete(`${BASE_URL}/todolists/222/groups/333.json`, ({ request }) => {
          seen = request.url;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.todolistGroups.ungroupTodolistGroup(222, 333)).resolves.toBeUndefined();

      const url = new URL(seen);
      expect(url.pathname).toBe("/12345/todolists/222/groups/333.json");
      expect([...url.searchParams.entries()]).toEqual([["ungroup", "true"]]);
      expect(seen).not.toContain("%3F");
    });

    it("sends parent_id beside the ungroup=true literal, in one query", async () => {
      let seen = "";
      server.use(
        http.delete(`${BASE_URL}/todolists/222/groups/333.json`, ({ request }) => {
          seen = request.url;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await client.todolistGroups.ungroupTodolistGroup(222, 333, { parentId: 444 });

      const url = new URL(seen);
      expect(url.pathname).toBe("/12345/todolists/222/groups/333.json");
      expect([...url.searchParams.entries()]).toEqual([["ungroup", "true"], ["parent_id", "444"]]);
      expect(url.search.slice(1)).not.toContain("?");
    });

    it("joins parent_id to the literal on a raw DELETE too", async () => {
      let seen = "";
      server.use(
        http.delete(`${BASE_URL}/todolists/222/groups/333.json`, ({ request }) => {
          seen = request.url;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await client.raw.DELETE("/todolists/{todolistId}/groups/{groupId}.json?ungroup=true", {
        params: { path: { todolistId: 222, groupId: 333 }, query: { parent_id: 444 } },
      });

      const url = new URL(seen);
      expect(url.pathname).toBe("/12345/todolists/222/groups/333.json");
      expect([...url.searchParams.entries()]).toEqual([["ungroup", "true"], ["parent_id", "444"]]);
    });

    it("leaves a raw call's query alone on a path with no literal query", async () => {
      let seen = "";
      server.use(
        http.get(`${BASE_URL}/search.json`, ({ request }) => {
          seen = request.url;
          return HttpResponse.json([]);
        })
      );

      await client.raw.GET("/search.json", {
        params: { query: { q: "alpha?beta" } },
        querySerializer: { allowReserved: true },
      });

      expect([...new URL(seen).searchParams.entries()]).toEqual([["q", "alpha?beta"]]);
    });

    it("throws not_found for a missing group", async () => {
      server.use(
        http.delete(`${BASE_URL}/todolists/222/groups/999.json`, () =>
          HttpResponse.json({ error: "Not found" }, { status: 404 })
        )
      );

      const err = await client.todolistGroups.ungroupTodolistGroup(222, 999).catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("not_found");
    });
  });

  // Note: trash() is on RecordingsService, not TodolistGroupsService (spec-conformant)
  // Use client.recordings.trash(groupId) instead
});
