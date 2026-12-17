/**
 * Tests for the TodosService (generated from OpenAPI spec)
 */
import { describe, it, expect, beforeEach, vi } from "vitest";
import { http, HttpResponse } from "msw";
import type { JsonBodyType } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import type { BasecampClient } from "../../src/client.js";

const BASE_URL = "https://3.basecampapi.com/12345";

const sampleTodo = (id = 1) => ({
  id,
  content: "Buy milk",
  description: "<p>From the store</p>",
  completed: false,
  due_on: "2024-03-01",
  assignees: [{ id: 100, name: "Jane Doe" }],
  created_at: "2024-01-15T10:00:00Z",
  updated_at: "2024-01-15T10:00:00Z",
});

describe("TodosService", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
  });

  describe("list", () => {
    it("should list todos in a todolist", async () => {
      const todolistId = 200;

      server.use(
        http.get(`${BASE_URL}/todolists/${todolistId}/todos.json`, () => {
          return HttpResponse.json([sampleTodo(1), sampleTodo(2)]);
        })
      );

      const todos = await client.todos.list(todolistId);
      expect(todos).toHaveLength(2);
      expect(todos[0]!.id).toBe(1);
      expect(todos[1]!.id).toBe(2);
    });

    it("should return empty array when no todos exist", async () => {
      server.use(
        http.get(`${BASE_URL}/todolists/200/todos.json`, () => {
          return HttpResponse.json([]);
        })
      );

      const todos = await client.todos.list(200);
      expect(todos).toHaveLength(0);
    });
  });

  describe("get", () => {
    it("should return a single todo", async () => {
      const todoId = 42;

      server.use(
        http.get(`${BASE_URL}/todos/${todoId}.json`, () => {
          return HttpResponse.json(sampleTodo(todoId));
        })
      );

      const todo = await client.todos.get(todoId);
      expect(todo.id).toBe(todoId);
      expect(todo.content).toBe("Buy milk");
    });

    it("should throw not_found for missing todo", async () => {
      server.use(
        http.get(`${BASE_URL}/todos/999.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      await expect(client.todos.get(999)).rejects.toThrow(BasecampError);
    });

    it("preserves float-spelled and null attachment dimensions at runtime", async () => {
      // A Todo's rich-text description is paired with a description_attachments
      // array. Pixel dimensions arrive float-spelled (1024.0) for images and
      // null for non-image blobs. The schema is nullable, so the generated
      // static type is `width?: number | null` — the present null is captured.
      // (In JS there is no int/float distinction, so 1024.0 is simply the
      // number 1024.) openapi-fetch performs no runtime validation; the values
      // below survive verbatim on the parsed object.
      const todoId = 77;
      server.use(
        http.get(`${BASE_URL}/todos/${todoId}.json`, () => {
          return HttpResponse.json({
            ...sampleTodo(todoId),
            description_attachments: [
              {
                id: 1069480000,
                sgid: "BAh-img",
                filename: "leto-schematic.png",
                content_type: "image/png",
                byte_size: 284111,
                download_url: `${BASE_URL}/buckets/1/blobs/img/download/leto-schematic.png`,
                width: 1024.0,
                height: 768,
                previewable: true,
                preview_url: `${BASE_URL}/buckets/1/blobs/img/previews/leto-schematic.png`,
                thumbnail_url: `${BASE_URL}/buckets/1/blobs/img/thumbnails/leto-schematic.png`,
              },
              {
                id: 1069480001,
                sgid: "BAh-pdf",
                filename: "leto-spec.pdf",
                content_type: "application/pdf",
                byte_size: 1048576,
                download_url: `${BASE_URL}/buckets/1/blobs/pdf/download/leto-spec.pdf`,
                width: null,
                height: null,
                previewable: false,
                preview_url: `${BASE_URL}/buckets/1/blobs/pdf/previews/leto-spec.pdf`,
                thumbnail_url: `${BASE_URL}/buckets/1/blobs/pdf/thumbnails/leto-spec.pdf`,
              },
            ],
          });
        })
      );

      const todo = await client.todos.get(todoId);
      const attachments = todo.description_attachments;
      expect(attachments).toHaveLength(2);

      // Float-spelled 1024.0 is preserved as the number 1024.
      expect(attachments[0]!.width).toBe(1024);
      expect(attachments[0]!.height).toBe(768);
      // null is preserved verbatim despite the static `width?: number` type.
      expect(attachments[1]!.width).toBeNull();
      expect(attachments[1]!.height).toBeNull();
    });
  });

  describe("create", () => {
    it("should create a todo with content and assignee_ids", async () => {
      const todolistId = 200;

      server.use(
        http.post(`${BASE_URL}/todolists/${todolistId}/todos.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body.content).toBe("New task");
          expect(body.assignee_ids).toEqual([1, 2]);
          return HttpResponse.json(sampleTodo(99), { status: 201 });
        })
      );

      const todo = await client.todos.create(todolistId, {
        content: "New task",
        assigneeIds: [1, 2],
      });
      expect(todo.id).toBe(99);
    });
  });

  describe("listTodosetTodos", () => {
    it("lists the loose to-dos under a project's to-do set, passing status and completed", async () => {
      let query: URLSearchParams | undefined;
      server.use(
        http.get(`${BASE_URL}/buckets/2/todosets/9/todos.json`, ({ request }) => {
          query = new URL(request.url).searchParams;
          return HttpResponse.json([sampleTodo(1), sampleTodo(2)]);
        })
      );

      const todos = await client.todos.listTodosetTodos(2, 9, { status: "archived", completed: true });
      expect(todos.map((t) => t.id)).toEqual([1, 2]);
      expect(query?.get("status")).toBe("archived");
      expect(query?.get("completed")).toBe("true");
    });

    it("surfaces a 404 as BasecampError", async () => {
      server.use(
        http.get(`${BASE_URL}/buckets/2/todosets/9/todos.json`, () => {
          return HttpResponse.json({ error: "Not found" }, { status: 404 });
        })
      );

      const error = await client.todos.listTodosetTodos(2, 9).catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(404);
    });
  });

  describe("createTodosetTodo", () => {
    it("creates a loose to-do directly under the project's to-do set", async () => {
      server.use(
        http.post(`${BASE_URL}/buckets/2/todosets/9/todos.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body.content).toBe("Loose task");
          expect(body.assignee_ids).toEqual([1, 2]);
          return HttpResponse.json(sampleTodo(1000), { status: 201 });
        })
      );

      const todo = await client.todos.createTodosetTodo(2, 9, {
        content: "Loose task",
        assigneeIds: [1, 2],
      });
      expect(todo.id).toBe(1000);
    });

    it("surfaces 422 as BasecampError", async () => {
      server.use(
        http.post(`${BASE_URL}/buckets/2/todosets/9/todos.json`, () => {
          return HttpResponse.json({ error: "Content can't be blank" }, { status: 422 });
        })
      );

      const error = await client.todos
        .createTodosetTodo(2, 9, { content: "x" })
        .catch((e: unknown) => e);
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).httpStatus).toBe(422);
    });
  });

  // update and edit go through the generated protected replacePartial, which
  // sends exactly the members it is given. Basecamp keeps every field an update
  // leaves out (bc3#15113).
  function capture(todo: Record<string, unknown>) {
    const requests: string[] = [];
    const bodies: Record<string, unknown>[] = [];
    server.use(
      http.get(`${BASE_URL}/todos/42.json`, () => {
        requests.push("GET");
        return HttpResponse.json(todo as JsonBodyType);
      }),
      http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
        requests.push("PUT");
        bodies.push((await request.json()) as Record<string, unknown>);
        return HttpResponse.json(todo as JsonBodyType);
      })
    );
    return { requests, bodies };
  }

  const fullTodo = () => ({
    ...sampleTodo(42),
    starts_on: "2024-02-01",
    completion_subscribers: [{ id: 555, name: "Sub Scriber" }],
  });

  describe("update", () => {
    it("is one PUT of exactly the fields set, with no GET", async () => {
      const { requests, bodies } = capture(fullTodo());
      const todo = await client.todos.update(42, { content: "Updated task" });
      expect(todo.id).toBe(42);
      expect(requests).toEqual(["PUT"]);
      expect(bodies).toEqual([{ content: "Updated task" }]);
    });

    it("sends explicit empties as clears", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.update(42, { description: "", assigneeIds: [], dueOn: "" });
      expect(bodies).toEqual([{ description: "", assignee_ids: [], due_on: "" }]);
    });

    it("sends a start date alone: Basecamp settles the due date", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.update(42, { startsOn: "2024-02-10" });
      expect(bodies).toEqual([{ starts_on: "2024-02-10" }]);
    });

    it("sends notify only when true", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.update(42, { content: "ping", notify: true });
      await client.todos.update(42, { content: "pong", notify: false });
      expect(bodies).toEqual([{ content: "ping", notify: true }, { content: "pong" }]);
    });

    it("sends a set schedule verbatim, a blank frequency as the stop, and drops its null members", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.update(42, {
        repetitionScheduleAttributes: { schedule: { frequency: "every_week" }, repeats_until: "2024-06-30" },
      });
      await client.todos.update(42, { repetitionScheduleAttributes: { schedule: { frequency: "" } } });
      await client.todos.update(42, {
        repetitionScheduleAttributes: { schedule: { frequency: "", days: null }, repeats_until: null } as never,
      });
      expect(bodies).toEqual([
        { repetition_schedule_attributes: { schedule: { frequency: "every_week" }, repeats_until: "2024-06-30" } },
        { repetition_schedule_attributes: { schedule: { frequency: "" } } },
        { repetition_schedule_attributes: { schedule: { frequency: "" } } },
      ]);
    });

    it("never sends null: a null member reads as unset", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.update(42, {
        content: "x",
        description: null,
        dueOn: null,
        repetitionScheduleAttributes: null,
      } as never);
      expect(bodies).toEqual([{ content: "x" }]);
    });

    it("sends a request that sets nothing as an empty body", async () => {
      const { requests, bodies } = capture(fullTodo());
      await client.todos.update(42, {});
      expect(requests).toEqual(["PUT"]);
      expect(bodies).toEqual([{}]);
    });

    it("still checks a set date's format before sending", async () => {
      const { requests } = capture(fullTodo());
      await expect(client.todos.update(42, { dueOn: "March 1" })).rejects.toMatchObject({ code: "validation" });
      expect(requests).toEqual([]);
    });

    it("hooks observe the one wire operation, ReplaceTodo", async () => {
      const operations: string[] = [];
      const hookedClient = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onOperationStart: (info) => { operations.push(info.operation); } },
      });
      capture(fullTodo());
      await hookedClient.todos.update(42, { content: "observed" });
      expect(operations).toEqual(["ReplaceTodo"]);
    });
  });

  describe("edit", () => {
    it("seeds person ids as the read decodes them: a string id as its number, the system actor as 0", async () => {
      const { bodies } = capture({
        ...fullTodo(),
        assignees: [{ id: "1049715913", name: "A" }, { id: "basecamp", name: "Basecamp" }],
        completion_subscribers: [{ id: 555, name: "Sub Scriber" }],
      });
      await client.todos.edit(42, (t) => {
        t.assigneeIds = [...t.assigneeIds, 7];
      });
      expect(bodies).toEqual([{ assignee_ids: [1049715913, 0, 7] }]);
    });

    it("seeds a null person, and one with no id, as the zero person 0", async () => {
      const { bodies } = capture({
        ...fullTodo(),
        assignees: [null, { name: "No Id" }, { id: 100, name: "A" }],
        completion_subscribers: [null],
      });
      await client.todos.edit(42, (t) => {
        t.assigneeIds = [...t.assigneeIds, 7];
        t.completionSubscriberIds = t.completionSubscriberIds;
      });
      expect(bodies).toEqual([{ assignee_ids: [0, 0, 100, 7], completion_subscriber_ids: [0] }]);
    });

    it("counts an undefined assignment as none: no PUT, alone or beside notify", async () => {
      const { requests, bodies } = capture(fullTodo());
      const maybeSchedule = undefined;
      await client.todos.edit(42, (t) => {
        t.repetitionScheduleAttributes = maybeSchedule;
      });
      await client.todos.edit(42, (t) => {
        t.repetitionScheduleAttributes = maybeSchedule;
        t.notify = true;
      });
      expect(requests).toEqual(["GET", "GET"]);
      expect(bodies).toEqual([]);
    });

    it("counts a deleted assignment as none", async () => {
      const { requests } = capture(fullTodo());
      await client.todos.edit(42, (t) => {
        t.repetitionScheduleAttributes = { schedule: { frequency: "" } };
        delete t.repetitionScheduleAttributes;
      });
      expect(requests).toEqual(["GET"]);
    });

    it("seeds the callback from the read and PUTs only the fields it assigned", async () => {
      const { requests, bodies } = capture(fullTodo());
      let seen: unknown;
      await client.todos.edit(42, (t) => {
        seen = { ...t };
        t.content = `${t.content}!`;
      });
      expect(seen).toEqual({
        content: "Buy milk",
        description: "<p>From the store</p>",
        assigneeIds: [100],
        completionSubscriberIds: [555],
        dueOn: "2024-03-01",
        startsOn: "2024-02-01",
        notify: false,
      });
      expect(requests).toEqual(["GET", "PUT"]);
      expect(bodies).toEqual([{ content: "Buy milk!" }]);
    });

    it("sends an assignment of the value the read already holds", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.edit(42, (t) => {
        t.description = t.description;
        t.assigneeIds = t.assigneeIds;
      });
      expect(bodies).toEqual([{ description: "<p>From the store</p>", assignee_ids: [100] }]);
    });

    it("clears by assigning empty values", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.edit(42, (t) => {
        t.description = "";
        t.assigneeIds = [];
        t.dueOn = "";
      });
      expect(bodies).toEqual([{ description: "", assignee_ids: [], due_on: "" }]);
    });

    it("sends no PUT when the callback assigns nothing, and returns the todo it read", async () => {
      const { requests } = capture(fullTodo());
      const todo = await client.todos.edit(42, (t) => {
        void t.content;
      });
      expect(requests).toEqual(["GET"]);
      expect(todo.content).toBe("Buy milk");
    });

    it("sends an id list changed in place, through an alias too, and nothing it left alone", async () => {
      const { requests, bodies } = capture(fullTodo());
      await client.todos.edit(42, (t) => {
        t.assigneeIds.push(7);
        const subscribers = t.completionSubscriberIds;
        subscribers[0] = 8;
      });
      expect(requests).toEqual(["GET", "PUT"]);
      expect(bodies).toEqual([{ assignee_ids: [100, 7], completion_subscriber_ids: [8] }]);
    });

    it("sends nothing for an in-place change undone before the callback returns", async () => {
      const { requests } = capture(fullTodo());
      await client.todos.edit(42, (t) => {
        t.assigneeIds.push(7);
        t.assigneeIds.pop();
      });
      expect(requests).toEqual(["GET"]);
    });

    it("sends no PUT when the callback assigns only notify, and returns the read", async () => {
      const { requests } = capture(fullTodo());
      for (const notify of [true, false]) {
        const todo = await client.todos.edit(42, (t) => {
          t.notify = notify;
        });
        expect(todo.id).toBe(42);
      }
      expect(requests).toEqual(["GET", "GET"]);
    });

    it("sends notify and a schedule only when assigned, notify only when true", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.edit(42, (t) => {
        expect(t.repetitionScheduleAttributes).toBeUndefined();
        t.notify = true;
        t.repetitionScheduleAttributes = { schedule: { frequency: "every_day" } };
      });
      await client.todos.edit(42, (t) => {
        t.content = "x";
        t.notify = false;
      });
      expect(bodies).toEqual([
        { notify: true, repetition_schedule_attributes: { schedule: { frequency: "every_day" } } },
        { content: "x" },
      ]);
    });

    it("aborts without a PUT when the callback throws", async () => {
      const { requests } = capture(fullTodo());
      await expect(
        client.todos.edit(42, (t) => {
          t.content = "never sent";
          throw new Error("changed my mind");
        })
      ).rejects.toThrow("changed my mind");
      expect(requests).toEqual(["GET"]);
    });

    it("supports async callbacks", async () => {
      const { bodies } = capture(fullTodo());
      await client.todos.edit(42, async (t) => {
        await Promise.resolve();
        t.startsOn = "";
      });
      expect(bodies).toEqual([{ starts_on: "" }]);
    });

    it("hooks observe the wire operations GetTodo then ReplaceTodo", async () => {
      const operations: string[] = [];
      const hookedClient = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: { onOperationStart: (info) => { operations.push(info.operation); } },
      });
      capture(fullTodo());
      await hookedClient.todos.edit(42, (t) => { t.content = "observed"; });
      expect(operations).toEqual(["GetTodo", "ReplaceTodo"]);
    });
  });

  it("replacePartial is not public", () => {
    // @ts-expect-error the partial sibling is protected
    expect(typeof client.todos.replacePartial).toBe("function");
  });
  describe("replace", () => {
    it("sends every unset clearable field as cleared, with no GET", async () => {
      const requests: string[] = [];
      let putBody: Record<string, unknown> = {};
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => {
          requests.push("GET");
          return HttpResponse.json(sampleTodo(42));
        }),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          requests.push("PUT");
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleTodo(42));
        })
      );

      const todo = await client.todos.replace(42, { content: "the whole new todo" });
      expect(todo.id).toBe(42);
      expect(requests).toEqual(["PUT"]);
      // Unset clearable fields are sent cleared (explicitClears), so the
      // replace clears them whether or not the server clears what a body
      // omits. The notify directive and the repetition carve-out stay off.
      expect(putBody).toEqual({
        content: "the whole new todo",
        description: "",
        assignee_ids: [],
        completion_subscriber_ids: [],
        due_on: "",
        starts_on: "",
      });
    });

    function capture(): { body: Record<string, unknown> } {
      const put = { body: {} as Record<string, unknown> };
      server.use(
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          put.body = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(sampleTodo(42));
        })
      );
      return put;
    }

    it("sends a start date alone with the same due date, as Basecamp stores it", async () => {
      const put = capture();
      await client.todos.replace(42, { content: "x", startsOn: "2024-02-01" });
      expect(put.body.starts_on).toBe("2024-02-01");
      expect(put.body.due_on).toBe("2024-02-01");
    });

    it("sends the caller's values over every fill, empties and all", async () => {
      const set = capture();
      await client.todos.replace(42, {
        content: "x",
        description: "<p>d</p>",
        assigneeIds: [1],
        completionSubscriberIds: [2],
        dueOn: "2024-03-01",
        startsOn: "2024-02-01",
        notify: true,
      });
      expect(set.body).toEqual({
        content: "x",
        description: "<p>d</p>",
        assignee_ids: [1],
        completion_subscriber_ids: [2],
        due_on: "2024-03-01",
        starts_on: "2024-02-01",
        notify: true,
      });

      // A caller's own empty due date is a clear, not unset: the start date
      // does not stand in for it.
      const cleared = capture();
      await client.todos.replace(42, { content: "x", dueOn: "", startsOn: "2024-02-01", notify: false });
      expect(cleared.body.due_on).toBe("");
      expect(cleared.body.starts_on).toBe("2024-02-01");
      expect(cleared.body.notify).toBe(false);
    });

    it("never sends null for a clearable field: null reads as unset and is filled", async () => {
      const put = capture();
      await client.todos.replace(42, {
        content: "x",
        description: null,
        assigneeIds: null,
        completionSubscriberIds: null,
        dueOn: null,
        startsOn: null,
      } as never);
      expect(put.body).toEqual({
        content: "x",
        description: "",
        assignee_ids: [],
        completion_subscriber_ids: [],
        due_on: "",
        starts_on: "",
      });
    });

    it("requires content", async () => {
      await expect(
        client.todos.replace(42, { content: "" })
      ).rejects.toThrow(BasecampError);
    });
  });

  describe("complete", () => {
    it("should mark a todo as complete", async () => {
      server.use(
        http.post(`${BASE_URL}/todos/42/completion.json`, () => {
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.todos.complete(42)).resolves.toBeUndefined();
    });

    it("should retry an idempotent POST (CompleteTodo) on 503 then succeed", async () => {
      // CompleteTodo is a POST but is flagged idempotent in metadata
      // (idempotent.natural === true), so the retry middleware MUST retry it on
      // 503. Drives the generated service path (client.todos.complete), not the
      // raw client, so this fails if CompleteTodo's metadata idempotent flag is
      // ever flipped off — the analog of Swift's testGeneratedIdempotentPostRetries.
      let attempts = 0;

      server.use(
        http.post(`${BASE_URL}/todos/42/completion.json`, () => {
          attempts++;
          if (attempts === 1) {
            return new HttpResponse(null, { status: 503 });
          }
          return new HttpResponse(null, { status: 204 });
        })
      );

      // The suite default is enableRetry:false; this operation needs a
      // retry-enabled client to exercise the POST idempotency gate. Set it
      // explicitly rather than relying on createBasecampClient's default so the
      // test keeps testing retry even if that default ever changes.
      const retryClient = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: true,
      });

      await expect(retryClient.todos.complete(42)).resolves.toBeUndefined();
      expect(attempts).toBe(2); // initial 503 + 1 retry that succeeds
    });
  });

  describe("uncomplete", () => {
    it("should mark a todo as incomplete", async () => {
      server.use(
        http.delete(`${BASE_URL}/todos/42/completion.json`, () => {
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(client.todos.uncomplete(42)).resolves.toBeUndefined();
    });
  });

  describe("reposition", () => {
    it("should reposition a todo with position and parent_id", async () => {
      server.use(
        http.put(`${BASE_URL}/todos/42/position.json`, async ({ request }) => {
          const body = (await request.json()) as Record<string, unknown>;
          expect(body.position).toBe(3);
          expect(body.parent_id).toBe(999);
          return new HttpResponse(null, { status: 204 });
        })
      );

      await expect(
        client.todos.reposition(42, { position: 3, parentId: 999 })
      ).resolves.toBeUndefined();
    });
  });
});
