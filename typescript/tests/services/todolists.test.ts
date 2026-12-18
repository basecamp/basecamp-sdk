/**
 * Tests for the TodolistsService (generated from OpenAPI spec)
 */
import { describe, it, expect, beforeEach } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";
import todolistFixture from "../../../spec/fixtures/todolists/get.json" with { type: "json" };
import groupFixture from "../../../spec/fixtures/todolist_groups/get.json" with { type: "json" };
import expandedFixture from "../../../spec/fixtures/todolists/get-expanded.json" with { type: "json" };
import groupListFixture from "../../../spec/fixtures/todolist_groups/list.json" with { type: "json" };
import type { OperationInfo } from "../../src/hooks.js";

const BASE_URL = "https://3.basecampapi.com/12345";

// Sourced from the shared, coverage-guarded fixture (spec/fixtures/manifest.yaml)
// so this helper cannot drift from the validated Todolist shape; `id` is
// overridable per call.
const sampleTodolist = (id = todolistFixture.id) => ({ ...todolistFixture, id });

const describedTodolistForTracking = { id: 42, name: "Hardware", description: "<p>Ship it</p>" };

describe("TodolistsService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("get", () => {
    it("should return a single todolist", async () => {
      const id = 42;

      server.use(
        http.get(`${BASE_URL}/todolists/${id}.json`, () => {
          return HttpResponse.json(sampleTodolist(id));
        })
      );

      const todolist = await client.todolists.get(id);
      expect(todolist.id).toBe(id);
      expect(todolist.name).toBe(todolistFixture.name);
      // bubble_up_url is @required on Todolist: todolists/_todolist.json.jbuilder
      // renders the shared recording partial with bubbleupable: true
      // unconditionally, so every projection of this shape carries it. The stub
      // is the canonical fixture, so this also proves the fixture carries it.
      expect(todolist.bubble_up_url).toBeDefined();
    });

    it("should throw not_found for missing todolist", async () => {
      server.use(
        http.get(`${BASE_URL}/todolists/999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.todolists.get(999)).rejects.toThrow(BasecampError);
    });

    it("scopes the resource to the todolist id (unsuffixed {id} path param)", async () => {
      const id = 42;
      let captured: OperationInfo | undefined;

      const hookedClient = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: {
          onOperationStart: (info) => {
            captured = info;
          },
        },
      });

      server.use(
        http.get(`${BASE_URL}/todolists/${id}.json`, () => HttpResponse.json(sampleTodolist(id)))
      );

      await hookedClient.todolists.get(id);

      expect(captured?.operation).toBe("GetTodolistOrGroup");
      expect(captured?.resourceId).toBe(id);
    });
  });

  // #544: `Todolist`, `TodolistGroup` and the `TodolistOrGroup` union are one
  // flat structure. A group IS a to-do list — BC3's
  // todolists/groups/{index,show}.json.jbuilder render
  // todolists/_todolist.json.jbuilder — so both routes decode into the same
  // shape and a group carries its own description, which the old group
  // projection modelled away. Discrimination is structural: groups_url (parent
  // is a Todoset) XOR group_position_url (parent is a Todolist), never the
  // `type` string, which reads "Todolist" for both.
  //
  // Both stubs are the shared, coverage-guarded group fixtures, so they cannot
  // drift from the validated shape. The list case lives here rather than in
  // todolistGroups.test.ts because what it pins is this one shape serving both
  // routes.
  describe("get expanded", () => {
    it("sends expanded=true and reads the list's to-dos, groups and recent completions", async () => {
      let query: URLSearchParams | undefined;
      server.use(
        http.get(`${BASE_URL}/todolists/1069479519.json`, ({ request }) => {
          query = new URL(request.url).searchParams;
          return HttpResponse.json(expandedFixture);
        })
      );

      const list = await client.todolists.get(1069479519, { expanded: true });

      expect(query?.get("expanded")).toBe("true");
      expect(list.plain_text_description).toBe("Parts and wiring for the locator.");
      expect(list.remaining_todos?.map((t) => t.id)).toEqual([1069479520]);
      expect(list.recently_completed_todos?.map((t) => t.id)).toEqual([1069479525]);
      expect(list.recently_completed_todos?.[0]?.completed).toBe(true);
      const group = list.groups?.[0];
      expect(group?.id).toBe(1069479600);
      expect(group?.group_position_url).toBeDefined();
      expect(group?.remaining_todos?.map((t) => t.id)).toEqual([1069479601]);
      expect(group?.groups).toBeUndefined();
    });

    // A group's people are FlexibleInt64 sites too: an id out of int64 range
    // fails the read there, as it does at the list's own creator.
    it.each([
      ["creator", (g: any) => g.creator],
      ["remaining_todos.[].creator", (g: any) => g.remaining_todos[0].creator],
    ])("reads a person id at groups.[].%s as Go does", async (_site, person) => {
      const body = structuredClone(expandedFixture) as any;
      person(body.groups[0]).id = "9223372036854775808";
      server.use(http.get(`${BASE_URL}/todolists/1069479519.json`, () => HttpResponse.json(body)));

      await expect(client.todolists.get(1069479519, { expanded: true })).rejects.toThrow(/GetTodolistOrGroup.*groups/);
    });

    it("sends no expanded param by default, and the read carries none of the expanded fields", async () => {
      let query: URLSearchParams | undefined;
      server.use(
        http.get(`${BASE_URL}/todolists/1069479519.json`, ({ request }) => {
          query = new URL(request.url).searchParams;
          return HttpResponse.json(todolistFixture);
        })
      );

      const list = await client.todolists.get(1069479519);

      expect(query?.has("expanded")).toBe(false);
      expect(list.remaining_todos).toBeUndefined();
      expect(list.groups).toBeUndefined();
    });

    it("surfaces a 404 on an expanded read as BasecampError", async () => {
      server.use(
        http.get(`${BASE_URL}/todolists/999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      const error = await client.todolists.get(999, { expanded: true }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(404);
    });
  });

  describe("flat todolist/group shape", () => {
    it("get returns a group with its description and group_position_url intact", async () => {
      const id = groupFixture.id;

      server.use(
        http.get(`${BASE_URL}/todolists/${id}.json`, () => HttpResponse.json(groupFixture))
      );

      const group = await client.todolists.get(id);

      expect(group.description).toBe(groupFixture.description);
      expect(group.description_attachments).toEqual([]);
      expect(group.group_position_url).toBe(groupFixture.group_position_url);
      // The group half of the structural discriminator is exclusive: a group's
      // parent is a Todolist, so it has no groups_url.
      expect(group).not.toHaveProperty("groups_url");
      expect(group.type).toBe("Todolist");
    });

    it("lists groups as an array of that same flat shape", async () => {
      const todolistId = todolistFixture.id;

      server.use(
        http.get(`${BASE_URL}/todolists/${todolistId}/groups.json`, () =>
          HttpResponse.json(groupListFixture)
        )
      );

      const groups = await client.todolistGroups.list(todolistId);

      expect(groups).toHaveLength(groupListFixture.length);
      expect(groups[0]!.description).toBe(groupListFixture[0]!.description);
      expect(groups[0]!.group_position_url).toBe(groupListFixture[0]!.group_position_url);
      expect(groups[0]!.type).toBe("Todolist");
    });
  });

  describe("list", () => {
    it("should list todolists in a todoset", async () => {
      const todosetId = 200;

      server.use(
        http.get(`${BASE_URL}/todosets/${todosetId}/todolists.json`, () => {
          return HttpResponse.json([sampleTodolist(1), sampleTodolist(2)]);
        })
      );

      const todolists = await client.todolists.list(todosetId);
      expect(todolists).toHaveLength(2);
      expect(todolists[0]!.id).toBe(1);
      expect(todolists[1]!.id).toBe(2);
    });

    it("should return empty array when no todolists exist", async () => {
      server.use(
        http.get(`${BASE_URL}/todosets/200/todolists.json`, () => {
          return HttpResponse.json([]);
        })
      );

      const todolists = await client.todolists.list(200);
      expect(todolists).toHaveLength(0);
    });
  });

  describe("create", () => {
    it("should create a todolist with name and description", async () => {
      const todosetId = 200;

      server.use(
        http.post(`${BASE_URL}/todosets/${todosetId}/todolists.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body.name).toBe("New list");
          expect(body.description).toBe("<p>Details</p>");
          return HttpResponse.json(sampleTodolist(99), { status: 201 });
        })
      );

      const todolist = await client.todolists.create(todosetId, {
        name: "New list",
        description: "<p>Details</p>",
      });
      expect(todolist.id).toBe(99);
    });
  });

  // `replace` is the PUT of the whole writable state; `update` and `edit` are
  // the composites over the same endpoint.
  const describedTodolist = (id = 42, overrides: Record<string, unknown> = {}) => ({
    ...sampleTodolist(id),
    name: "Hardware",
    description: "<p>Ship the hardware</p>",
    ...overrides,
  });

  // update and edit go through the generated protected replacePartial, which
  // sends exactly the members it is given. Basecamp keeps every field an update
  // leaves out (bc3#15113); `replace` is the PUT of the whole writable state.
  function capture(list = describedTodolist()) {
    const requests: string[] = [];
    const bodies: Record<string, unknown>[] = [];
    server.use(
      http.get(`${BASE_URL}/todolists/42.json`, () => {
        requests.push("GET");
        return HttpResponse.json(list);
      }),
      http.put(`${BASE_URL}/todolists/42.json`, async ({ request }) => {
        requests.push("PUT");
        bodies.push((await request.json()) as Record<string, unknown>);
        return HttpResponse.json(list);
      })
    );
    return { requests, bodies };
  }

  describe("update", () => {
    it("is one PUT of exactly the fields set, with no GET", async () => {
      const { requests, bodies } = capture();
      const list = await client.todolists.update(42, { name: "Hardware v2" });
      expect(list.id).toBe(42);
      expect(requests).toEqual(["PUT"]);
      expect(bodies).toEqual([{ name: "Hardware v2" }]);
    });

    it("sends an explicit empty description as a clear", async () => {
      const { bodies } = capture();
      await client.todolists.update(42, { description: "" });
      expect(bodies).toEqual([{ description: "" }]);
    });

    it("sends a request that sets nothing as an empty body, and null as unset", async () => {
      const { bodies } = capture();
      await client.todolists.update(42, {});
      await client.todolists.update(42, { name: null, trackTodolist: null } as never);
      expect(bodies).toEqual([{}, {}]);
    });

    it("hooks observe the one wire operation, UpdateTodolistOrGroup", async () => {
      const operations: string[] = [];
      const hooked = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onOperationStart: (info: OperationInfo) => { operations.push(info.operation); } },
      });
      capture();
      await hooked.todolists.update(42, { name: "observed" });
      expect(operations).toEqual(["UpdateTodolistOrGroup"]);
    });
  });

  describe("edit", () => {
    it("seeds the callback from the read and PUTs only the fields it assigned", async () => {
      const { requests, bodies } = capture();
      let seen: unknown;
      await client.todolists.edit(42, (t) => {
        seen = { ...t };
        t.name = `🚨 ${t.name}`;
      });
      expect(seen).toEqual({ name: "Hardware", description: "<p>Ship the hardware</p>" });
      expect(requests).toEqual(["GET", "PUT"]);
      expect(bodies).toEqual([{ name: "🚨 Hardware" }]);
    });

    it("sends an assignment of the value the read already holds, and clears by assigning \"\"", async () => {
      const { bodies } = capture();
      await client.todolists.edit(42, (t) => {
        t.name = t.name;
        t.description = "";
      });
      expect(bodies).toEqual([{ name: "Hardware", description: "" }]);
    });

    it("sends no PUT when the callback assigns nothing, and returns the list it read", async () => {
      const { requests } = capture();
      const list = await client.todolists.edit(42, () => {});
      expect(requests).toEqual(["GET"]);
      expect(list.name).toBe("Hardware");
    });

    it("aborts without a PUT when the callback throws", async () => {
      const { requests } = capture();
      await expect(
        client.todolists.edit(42, (t) => {
          t.name = "never sent";
          throw new Error("changed my mind");
        })
      ).rejects.toThrow("changed my mind");
      expect(requests).toEqual(["GET"]);
    });

    it("supports async callbacks", async () => {
      const { bodies } = capture();
      await client.todolists.edit(42, async (t) => {
        await Promise.resolve();
        t.description = "<p>Later</p>";
      });
      expect(bodies).toEqual([{ description: "<p>Later</p>" }]);
    });

    it("hooks observe the wire operations GetTodolistOrGroup then UpdateTodolistOrGroup", async () => {
      const operations: string[] = [];
      const hooked = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onOperationStart: (info: OperationInfo) => { operations.push(info.operation); } },
      });
      capture();
      await hooked.todolists.edit(42, (t) => { t.name = "observed"; });
      expect(operations).toEqual(["GetTodolistOrGroup", "UpdateTodolistOrGroup"]);
    });
  });
  describe("replace", () => {
    it("sends an unset description as cleared in a single PUT — no GET", async () => {
      const requests: string[] = [];
      let putBody: Record<string, unknown> = {};

      server.use(
        http.get(`${BASE_URL}/todolists/42.json`, () => {
          requests.push("GET");
          return HttpResponse.json(describedTodolist());
        }),
        http.put(`${BASE_URL}/todolists/42.json`, async ({ request }) => {
          requests.push("PUT");
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(describedTodolist(42, { name: "The whole new list", description: "" }));
        })
      );

      await client.todolists.replace(42, { name: "The whole new list" });

      expect(requests).toEqual(["PUT"]);
      // explicitClears: the unset description goes as "", so the replace clears
      // it whether or not the server clears what a body omits; the
      // track_todolist carve-out stays off the wire.
      expect(putBody).toEqual({ name: "The whole new list", description: "" });
    });

    it("rejects a missing name without a request", async () => {
      let putCount = 0;
      server.use(
        http.put(`${BASE_URL}/todolists/42.json`, () => {
          putCount++;
          return HttpResponse.json(describedTodolist());
        })
      );

      const error = await client.todolists.replace(42, { name: "" }).catch((e: unknown) => e);

      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("validation");
      expect((error as BasecampError).message).toBe("Name is required");
      expect(putCount).toBe(0);
    });

    it("scopes the resource to the todolist id (unsuffixed {id} path param)", async () => {
      const id = 42;
      let captured: OperationInfo | undefined;

      const hookedClient = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: {
          onOperationStart: (info) => {
            captured = info;
          },
        },
      });

      server.use(
        http.put(`${BASE_URL}/todolists/${id}.json`, () => HttpResponse.json(sampleTodolist(id)))
      );

      await hookedClient.todolists.replace(id, { name: "Updated list" });

      expect(captured?.operation).toBe("UpdateTodolistOrGroup");
      expect(captured?.resourceId).toBe(id);
    });
  });

  describe("reposition", () => {
    it("should reposition a todolist within its todoset", async () => {
      const id = 42;

      server.use(
        http.put(`${BASE_URL}/todosets/todolists/${id}/position.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body.position).toBe(3);
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.todolists.reposition(id, { position: 3 })).resolves.toBeUndefined();
    });

    it("sends showCompleted and parentId", async () => {
      let body: unknown;
      server.use(
        http.put(`${BASE_URL}/todosets/todolists/42/position.json`, async ({ request }) => {
          body = await request.json();
          return new HttpResponse(null, { status: 204 });
        })
      );

      await client.todolists.reposition(42, { position: 3, showCompleted: true, parentId: 7 });

      expect(body).toEqual({ position: 3, show_completed: true, parent_id: 7 });
    });

    it("should throw not_found for missing todolist", async () => {
      server.use(
        http.put(`${BASE_URL}/todosets/todolists/999/position.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.todolists.reposition(999, { position: 1 })).rejects.toThrow(BasecampError);
    });
  });

  // Write-only: no response says whether a list is tracked, so an unset one must
  // stay off the wire, and an explicit false must not.
  describe("trackTodolist", () => {
    it.each([
      [undefined, {}],
      [true, { track_todolist: true }],
      [false, { track_todolist: false }],
    ])("%s is sent only when set, on update, edit, replace and create; edit sends it beside the name as read", async (trackTodolist, sent) => {
      const bodies: unknown[] = [];
      const capture = async ({ request }: { request: Request }) => {
        bodies.push(await request.json());
        return HttpResponse.json(describedTodolistForTracking);
      };
      server.use(
        http.get(`${BASE_URL}/todolists/42.json`, () => HttpResponse.json(describedTodolistForTracking)),
        http.put(`${BASE_URL}/todolists/42.json`, capture),
        http.post(`${BASE_URL}/todosets/3/todolists.json`, capture)
      );

      await client.todolists.update(42, { trackTodolist });
      await client.todolists.edit(42, (list) => {
        expect(list.trackTodolist).toBeUndefined();
        list.trackTodolist = trackTodolist;
      });
      await client.todolists.replace(42, { name: "Hardware", trackTodolist });
      await client.todolists.create(3, { name: "Hardware", trackTodolist });

      // edit: a toggle alone goes beside the name as read, because Basecamp
      // answers a track-only body with a 400; assigning undefined sends nothing.
      const edited = trackTodolist === undefined ? [] : [{ name: "Hardware", ...sent }];
      expect(bodies).toEqual([
        { ...sent },
        ...edited,
        { name: "Hardware", description: "", ...sent },
        { name: "Hardware", ...sent },
      ]);
    });

    it("edit sends no unassigned name when a field was assigned beside the toggle", async () => {
      const bodies: unknown[] = [];
      server.use(
        http.get(`${BASE_URL}/todolists/42.json`, () => HttpResponse.json(describedTodolistForTracking)),
        http.put(`${BASE_URL}/todolists/42.json`, async ({ request }) => {
          bodies.push(await request.json());
          return HttpResponse.json(describedTodolistForTracking);
        })
      );
      await client.todolists.edit(42, (list) => {
        list.description = "";
        list.trackTodolist = true;
      });
      expect(bodies).toEqual([{ description: "", track_todolist: true }]);
    });
  });
});
