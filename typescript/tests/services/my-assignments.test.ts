import { describe, it, expect, beforeEach } from "vitest";
import { readFileSync } from "node:fs";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";

const BASE_URL = "https://3.basecampapi.com/12345";

describe("MyAssignmentsService — Up Next writes", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("myAssignments", () => {
    it("decodes assignees with the full three-key person_minimal projection (#659)", async () => {
      server.use(
        http.get(`${BASE_URL}/my/assignments.json`, () =>
          HttpResponse.json({
            priorities: [
              {
                id: 1,
                app_url: "https://3.basecamp.com/12345/buckets/2/todos/1",
                content: "Priority task",
                starts_on: null,
                due_on: null,
                bucket: { id: 2, name: "The Leto Laptop", app_url: "https://3.basecamp.com/12345/projects/2" },
                completed: false,
                type: "todo",
                comments_count: 0,
                has_description: false,
                parent: { id: 3, title: "Launch", app_url: "https://3.basecamp.com/12345/buckets/2/todolists/3" },
                children: [],
                // bc3 renders id, name and avatar_url unconditionally.
                assignees: [
                  {
                    id: 1049715914,
                    name: "Victor Cooper",
                    avatar_url: "https://example.com/avatar",
                  },
                ],
              },
            ],
            non_priorities: [],
          })
        )
      );

      const result = await client.myAssignments.myAssignments();
      const assignee = result.priorities[0]!.assignees[0]!;
      expect(assignee.id).toBe(1049715914);
      expect(assignee.name).toBe("Victor Cooper");
      expect(assignee.avatar_url).toBe("https://example.com/avatar");
    });
  });

  describe("prioritizeAssignment", () => {
    it("POSTs the recording id and accepts 204", async () => {
      server.use(
        http.post(`${BASE_URL}/my/priorities.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body).toEqual({ id: 1069479801 });
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.myAssignments.prioritizeAssignment({ id: 1069479801 })).resolves.toBeUndefined();
    });

    it("surfaces 404 as BasecampError", async () => {
      server.use(
        http.post(`${BASE_URL}/my/priorities.json`, () =>
          HttpResponse.json({ error: "Not found" }, { status: 404 })
        )
      );

      const error = await client.myAssignments.prioritizeAssignment({ id: 999 }).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(404);
    });
  });

  describe("deprioritizeAssignment", () => {
    it("DELETEs the exact recording id and accepts 204", async () => {
      let called = false;
      server.use(
        http.delete(`${BASE_URL}/my/priorities/1069479801.json`, () => {
          called = true;
          return new HttpResponse(null, { status: 204 });
        })
      );

      await client.myAssignments.deprioritizeAssignment(1069479801);
      expect(called).toBe(true);
    });

    it("surfaces 403 as BasecampError", async () => {
      server.use(
        http.delete(`${BASE_URL}/my/priorities/1069479801.json`, () =>
          HttpResponse.json({ error: "Forbidden" }, { status: 403 })
        )
      );

      const error = await client.myAssignments.deprioritizeAssignment(1069479801).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(403);
    });
  });

  describe("reorderUpNext", () => {
    it("POSTs source_id and position and accepts 204", async () => {
      server.use(
        http.post(`${BASE_URL}/my/priority_moves.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body).toEqual({ source_id: 1069479801, position: 1 });
          return new HttpResponse(null, { status: 204 });
        })
      );

      await client.myAssignments.reorderUpNext({ sourceId: 1069479801, position: 1 });
    });

    it("surfaces the typed 400 (non-integer position) as BasecampError", async () => {
      server.use(
        http.post(`${BASE_URL}/my/priority_moves.json`, () =>
          HttpResponse.json({ error: "Position must be an integer." }, { status: 400 })
        )
      );

      const error = await client.myAssignments
        .reorderUpNext({ sourceId: 1069479801, position: 2 })
        .catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(400);
    });

    it("surfaces the typed 422 (out of range) as BasecampError", async () => {
      server.use(
        http.post(`${BASE_URL}/my/priority_moves.json`, () =>
          HttpResponse.json({ error: "Position must be between 1 and 3." }, { status: 422 })
        )
      );

      const error = await client.myAssignments
        .reorderUpNext({ sourceId: 1069479801, position: 99 })
        .catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(422);
    });

    it("surfaces the bare bodyless 404 as BasecampError", async () => {
      server.use(
        http.post(`${BASE_URL}/my/priority_moves.json`, () => new HttpResponse(null, { status: 404 }))
      );

      const error = await client.myAssignments
        .reorderUpNext({ sourceId: 999, position: 1 })
        .catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(404);
    });
  });
});

describe("MyAssignmentsService — My Tasks by project", () => {
  // A cursor with the escaped characters a decode and a rebuild would change.
  const CURSOR = "eyJwYWdlIjoyfQ%2B%2F%3D%3D";
  const fixture = (name: string) =>
    JSON.parse(readFileSync(new URL(`../../../spec/fixtures/my_assignments/${name}`, import.meta.url), "utf8"));
  const client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });

  /** Answers path's first request with first and a next link, and that link with second; records each query. */
  function twoPages(path: string, query: string, first: unknown, second: unknown): string[] {
    const queries: string[] = [];
    server.use(
      http.get(`${BASE_URL}${path}`, ({ request }) => {
        const { search } = new URL(request.url);
        queries.push(search);
        return search === `?page=${query}`
          ? HttpResponse.json(second as object[])
          : HttpResponse.json(first as object[], {
              headers: { Link: `<${BASE_URL}${path}?page=${query}>; rel="next"` },
            });
      })
    );
    return queries;
  }

  it.each([
    ["listMyAssignmentsByProject", "/my/assignments/buckets.json"],
    ["listMyAssigningsByProject", "/my/assignings/buckets.json"],
  ] as const)("%s follows the cursor as given and keeps a project that repeats", async (method, path) => {
    const queries = twoPages(path, CURSOR, fixture("by_project.json"), fixture("by_project_next_page.json"));

    const projects = await client.myAssignments[method]();

    expect(queries).toEqual(["", `?page=${CURSOR}`]);
    expect(projects.map((p) => p.id)).toEqual([2085958504, 2085958503, 2085958503]);
    expect(projects[0]!.starred).toBe(true);
    expect(projects[0]!.lists[0]!.type).toBe("Todolist");
    expect(projects[0]!.lists[0]!.title).toBe("Marketing Campaign: TV Ad");
    expect(projects[0]!.lists[0]!.assignments[0]!.due_on).toBe("2026-06-18");
    expect(projects[2]!.lists[0]!.assignments[0]!.content).toBe("Lisa Larue");
  });

  it("listMyAssignmentsByProjectPage reads one page and follows its continuation", async () => {
    const queries = twoPages(
      "/my/assignments/buckets.json", CURSOR, fixture("by_project.json"), fixture("by_project_next_page.json"));

    const first = await client.myAssignments.listMyAssignmentsByProjectPage();
    expect(first.items).toHaveLength(2);
    expect(queries).toEqual([""]);

    const last = await client.myAssignments.listMyAssignmentsByProjectPage({ continuation: first.next! });
    expect(queries).toEqual(["", `?page=${CURSOR}`]);
    expect(last.items.map((p) => p.id)).toEqual([2085958503]);
    expect(last.hasNext).toBe(false);
  });

  it("listMyOverdueAssignings follows the cursor", async () => {
    const queries = twoPages("/my/assignings/overdue.json", CURSOR, fixture("overdue_assignings.json"), [{ id: 2 }]);
    const overdue = await client.myAssignments.listMyOverdueAssignings();
    expect(overdue.map((a) => a.id)).toEqual([1069479801, 2]);
    expect(overdue[0]!.due_on).toBe("2026-05-25");
    expect(queries).toEqual(["", `?page=${CURSOR}`]);
  });

  it("listMyCompletedAssignings sends no page unless asked for one", async () => {
    const queries = twoPages("/my/assignings/completed.json", "2", [{ id: 1 }], [{ id: 2 }]);
    expect(await client.myAssignments.listMyCompletedAssignings()).toHaveLength(2);
    expect((await client.myAssignments.listMyCompletedAssignings({ page: 2 })).map((a) => a.id)).toEqual([2]);
    expect(queries).toEqual(["", "?page=2", "?page=2"]);
  });

  // These operations send no page of the caller's, so a `page` can't pin one:
  // the walk still follows every link, and `maxItems` still caps it.
  it("a page option doesn't stop a walk whose operation sends no page", async () => {
    const queries = twoPages("/my/assignments/completed.json", "2", [{ id: 1 }], [{ id: 2 }]);
    const all = await client.myAssignments.listMyCompletedAssignments({ page: 2 });
    expect(all.map((a) => a.id)).toEqual([1, 2]);
    expect(all.meta.truncated).toBe(false);
    expect((await client.myAssignments.listMyCompletedAssignments({ maxItems: 1 })).map((a) => a.id)).toEqual([1]);
    expect(queries).toEqual(["?page=1", "?page=2", "?page=1"]);

    twoPages("/my/assignments/buckets.json", CURSOR, fixture("by_project.json"), fixture("by_project_next_page.json"));
    expect(await client.myAssignments.listMyAssignmentsByProject({ page: 2 })).toHaveLength(3);
  });

  it("listMyCompletedAssignments asks for page 1, which myCompletedAssignments doesn't", async () => {
    const queries = twoPages("/my/assignments/completed.json", "2", [{ id: 1 }], [{ id: 2 }]);
    expect(await client.myAssignments.myCompletedAssignments()).toHaveLength(1);
    expect(await client.myAssignments.listMyCompletedAssignments()).toHaveLength(2);
    const page = await client.myAssignments.listMyCompletedAssignmentsPage();
    expect((await client.myAssignments.listMyCompletedAssignmentsPage({ continuation: page.next! })).items).toHaveLength(1);
    expect(queries).toEqual(["", "?page=1", "?page=2", "?page=1", "?page=2"]);
  });

  it("tells the two completed.json operations apart on a raw call to an executor", async () => {
    const operations: string[] = [];
    const raw = createBasecampClient({
      accountId: "12345",
      executor: async (request) => {
        operations.push(request.operation.operation);
        return Response.json([]);
      },
    });
    await raw.GET("/my/assignments/completed.json", {});
    await raw.GET("/my/assignments/completed.json?page=1", {});
    expect(operations).toEqual(["GetMyCompletedAssignments", "ListMyCompletedAssignments"]);
  });

  // The by-project and assigned-to-others routes answer 404 where Basecamp doesn't serve them yet.
  it.each([
    ["listMyAssignmentsByProject", "/my/assignments/buckets.json"],
    ["listMyAssigningsByProject", "/my/assignings/buckets.json"],
    ["listMyOverdueAssignings", "/my/assignings/overdue.json"],
    ["listMyCompletedAssignings", "/my/assignings/completed.json"],
    ["listMyCompletedAssignments", "/my/assignments/completed.json"],
  ] as const)("%s maps a 404", async (method, path) => {
    server.use(http.get(`${BASE_URL}${path}`, () => new HttpResponse(null, { status: 404 })));
    await expect(client.myAssignments[method]()).rejects.toMatchObject({ code: "not_found" });
  });
});
