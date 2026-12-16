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

  describe("update", () => {
    const fullTodo = (id = 42) => ({
      ...sampleTodo(id),
      starts_on: "2024-02-01",
      completion_subscribers: [{ id: 555, name: "Sub Scriber" }],
    });

    it("merges: an omitted field is preserved from the GET", async () => {
      const todoId = 42;
      const requests: string[] = [];
      let putBody: Record<string, unknown> = {};

      server.use(
        http.get(`${BASE_URL}/todos/${todoId}.json`, () => {
          requests.push("GET");
          return HttpResponse.json(fullTodo(todoId));
        }),
        http.put(`${BASE_URL}/todos/${todoId}.json`, async ({ request }) => {
          requests.push("PUT");
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo(todoId));
        })
      );

      const todo = await client.todos.update(todoId, { content: "Updated task" });
      expect(todo.id).toBe(todoId);
      expect(requests).toEqual(["GET", "PUT"]);
      expect(putBody.content).toBe("Updated task");
      expect(putBody.description).toBe("<p>From the store</p>");
      expect(putBody.due_on).toBe("2024-03-01");
      expect(putBody.starts_on).toBe("2024-02-01");
      expect(putBody.assignee_ids).toEqual([100]);
      expect(putBody.completion_subscriber_ids).toEqual([555]);
      expect(putBody).not.toHaveProperty("notify");
    });

    it("clears with an explicitly-passed empty array", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo());
        })
      );

      await client.todos.update(42, { assigneeIds: [] });
      expect(putBody.assignee_ids).toEqual([]);
      expect(putBody.completion_subscriber_ids).toEqual([555]);
      expect(putBody.content).toBe("Buy milk");
    });

    it("sends notify only when true", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo());
        })
      );

      await client.todos.update(42, { content: "ping", notify: true });
      expect(putBody.notify).toBe(true);
    });

    const repeating = () => ({
      ...fullTodo(),
      repetition_schedule: {
        frequency: "every_week", days: [4], hour: 0, minute: 0, week_instance: null,
        week_interval: null, month_interval: null, start_date: "2024-02-01", duration: null, end_date: null,
      },
    });

    // The body of the composite's last PUT. Reading it before any PUT throws, so an
    // assertion on it can't pass on a write that never happened.
    const capturePut = (getBody: object) => {
      let last: Record<string, unknown> | undefined;
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(getBody as JsonBodyType)),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          last = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(getBody as JsonBodyType);
        })
      );
      return {
        get body(): Record<string, unknown> {
          if (last === undefined) throw new Error("the composite made no PUT");
          return last;
        },
      };
    };

    it("never sends a repeating to-do's schedule back unless it is set", async () => {
      const put = capturePut(repeating());
      const todo = await client.todos.update(42, { content: "Retitled" });
      expect(todo.repetition_schedule?.frequency).toBe("every_week");
      expect(put.body).not.toHaveProperty("repetition_schedule_attributes");
      expect(put.body).not.toHaveProperty("repetition_schedule");
    });

    it("sends a set schedule verbatim, and a blank frequency as the stop", async () => {
      const put = capturePut(repeating());
      await client.todos.update(42, {
        repetitionScheduleAttributes: { schedule: { frequency: "every_month", week_instance: -1 }, repeats_until: "2024-12-31" },
      });
      expect(put.body.repetition_schedule_attributes).toEqual({
        schedule: { frequency: "every_month", week_instance: -1 }, repeats_until: "2024-12-31",
      });

      await client.todos.update(42, { repetitionScheduleAttributes: { schedule: { frequency: "" } } });
      expect(put.body.repetition_schedule_attributes).toEqual({ schedule: { frequency: "" } });
    });

    it("leaves a schedule's null members out, keeping the blank-frequency stop", async () => {
      const put = capturePut(repeating());
      await client.todos.update(42, {
        repetitionScheduleAttributes: { schedule: { frequency: "", days: null }, repeats_until: null } as never,
      });
      expect(put.body.repetition_schedule_attributes).toEqual({ schedule: { frequency: "" } });
    });

    it("reads a null schedule as unset, never sending null, which Basecamp takes as a stop", async () => {
      const updated = capturePut(repeating());
      await client.todos.update(42, { content: "x", repetitionScheduleAttributes: null as never });
      expect(updated.body).not.toHaveProperty("repetition_schedule_attributes");

      const edited = capturePut(repeating());
      await client.todos.edit(42, (t) => {
        t.repetitionScheduleAttributes = null as never;
      });
      expect(edited.body).not.toHaveProperty("repetition_schedule_attributes");
    });

    it("drops a legacy start date with no due date rather than making it a due date", async () => {
      const legacy = { ...fullTodo(), due_on: null, starts_on: "2024-01-20" };
      const retitled = capturePut(legacy);
      await client.todos.update(42, { content: "Retitled" });
      expect(retitled.body.due_on).toBe("");
      expect(retitled.body.starts_on).toBe("");

      const started = capturePut(legacy);
      await client.todos.update(42, { startsOn: "2024-02-01" });
      expect(started.body.starts_on).toBe("2024-02-01");
      expect(started.body.due_on).toBe("2024-02-01");

      // A malformed start date still refuses the write, though a legacy one is dropped.
      capturePut({ ...legacy, starts_on: [] });
      await expect(client.todos.update(42, { content: "Retitled" })).rejects.toThrow();
    });

    it("makes a start date on an undated to-do its due date too", async () => {
      const { starts_on: _s, due_on: _d, ...undated } = fullTodo();
      const put = capturePut(undated);
      await client.todos.update(42, { startsOn: "2024-02-01" });
      expect(put.body.starts_on).toBe("2024-02-01");
      expect(put.body.due_on).toBe("2024-02-01");
    });

    it("clears the start date with the due date", async () => {
      const put = capturePut(fullTodo());
      await client.todos.update(42, { dueOn: "" });
      expect(put.body.due_on).toBe("");
      expect(put.body.starts_on).toBe("");
    });

    it("passes cleared dates to replace as \"\" itself, not as unset fields replace fills", async () => {
      // The wire alone can't tell the composite's "" from replace's fill, so
      // watch the request the composite hands to the public replace.
      capturePut(fullTodo());
      const replace = vi.spyOn(client.todos, "replace");
      await client.todos.update(42, { dueOn: "" });
      expect(replace).toHaveBeenCalledTimes(1);
      expect(replace.mock.calls[0][1]).toMatchObject({ dueOn: "", startsOn: "" });
      replace.mockRestore();
    });

    it("keeps the due date when only the start date is cleared", async () => {
      const put = capturePut(fullTodo());
      await client.todos.update(42, { startsOn: "" });
      expect(put.body.due_on).toBe("2024-03-01");
      expect(put.body.starts_on).toBe("");
    });

    it("hooks observe the wire operations GetTodo then ReplaceTodo", async () => {
      const operations: string[] = [];
      const hookedClient = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: {
          onOperationStart: (info) => {
            operations.push(info.operation);
          },
        },
      });

      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo()))
      );

      await hookedClient.todos.update(42, { content: "observed" });
      expect(operations).toEqual(["GetTodo", "ReplaceTodo"]);
    });
  });

  describe("edit", () => {
    const fullTodo = (id = 42) => ({
      ...sampleTodo(id),
      completion_subscribers: [{ id: 555, name: "Sub Scriber" }],
    });

    it("hands the callback current state and PUTs everything back", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo());
        })
      );

      const todo = await client.todos.edit(42, (t) => {
        expect(t.content).toBe("Buy milk");
        t.content = `🚨 ${t.content}`;
      });
      expect(todo.id).toBe(42);
      expect(putBody.content).toBe("🚨 Buy milk");
      expect(putBody.description).toBe("<p>From the store</p>");
      expect(putBody.assignee_ids).toEqual([100]);
    });

    it("clears a date by setting it empty — sent as \"\" in the PUT body", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo());
        })
      );

      await client.todos.edit(42, (t) => {
        expect(t.dueOn).toBe("2024-03-01");
        t.dueOn = "";
      });
      expect(putBody.due_on).toBe("");
      expect(putBody.starts_on).toBe("");
      expect(putBody.content).toBe("Buy milk");
    });

    it("clears the start date with the due date, and fills a lone start date into the due date", async () => {
      let putBody: Record<string, unknown> = {};
      let getBody: Record<string, unknown> = { ...fullTodo(), starts_on: "2024-02-01" };
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(getBody as JsonBodyType)),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo());
        })
      );

      await client.todos.edit(42, (t) => {
        t.dueOn = "";
      });
      expect(putBody.content).toBe("Buy milk");
      expect(putBody.due_on).toBe("");
      expect(putBody.starts_on).toBe("");

      const { due_on: _d, ...undated } = fullTodo();
      getBody = undated;
      await client.todos.edit(42, (t) => {
        expect(t.repetitionScheduleAttributes).toBeUndefined();
        t.startsOn = "2024-02-05";
        t.repetitionScheduleAttributes = { schedule: { frequency: "every_weekday" } };
      });
      expect(putBody.starts_on).toBe("2024-02-05");
      expect(putBody.due_on).toBe("2024-02-05");
      expect(putBody.repetition_schedule_attributes).toEqual({ schedule: { frequency: "every_weekday" } });
    });

    it("clears description and ID lists explicitly — present-and-empty in the PUT body", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo());
        })
      );

      await client.todos.edit(42, (t) => {
        t.description = "";
        t.assigneeIds = [];
        t.completionSubscriberIds = [];
      });
      expect(putBody.description).toBe("");
      expect(putBody.assignee_ids).toEqual([]);
      expect(putBody.completion_subscriber_ids).toEqual([]);
    });

    it("aborts without a PUT when the callback throws", async () => {
      let putCount = 0;
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, () => {
          putCount++;
          return HttpResponse.json(fullTodo());
        })
      );

      await expect(
        client.todos.edit(42, () => {
          throw new Error("abort");
        })
      ).rejects.toThrow("abort");
      expect(putCount).toBe(0);
    });

    it("supports async callbacks", async () => {
      let putBody: Record<string, unknown> = {};
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
          putBody = (await request.json()) as Record<string, unknown>;
          return HttpResponse.json(fullTodo());
        })
      );

      await client.todos.edit(42, async (t) => {
        t.content = await Promise.resolve("async content");
      });
      expect(putBody.content).toBe("async content");
    });

    it("hooks observe the wire operations GetTodo then ReplaceTodo", async () => {
      const operations: string[] = [];
      const hookedClient = createBasecampClient({
        accountId: "12345",
        accessToken: "test-token",
        enableRetry: false,
        hooks: {
          onOperationStart: (info) => {
            operations.push(info.operation);
          },
        },
      });

      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo())),
        http.put(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(fullTodo()))
      );

      await hookedClient.todos.edit(42, (t) => {
        t.content = "observed";
      });
      expect(operations).toEqual(["GetTodo", "ReplaceTodo"]);
    });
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

  // --- #576: a malformed GET field must never reach the full-replace PUT ----
  //
  // `update`/`edit` GET the todo, read each writable field, and PUT the FULL
  // representation back, so every value read is written -- including one the
  // caller never mentioned. `?? ""` coalesces only null and undefined, so it
  // ruled out *erasure* while leaving *corruption* wide open: all eight
  // malformed shapes rode through VERBATIM into the PUT, a broader surface
  // than Python's, which at least collapsed the falsey four to "".
  //
  // TypeScript has no runtime decoder to catch this -- `schema.d.ts` is erased
  // at build time, so `Todo` is a compile-time claim nothing validates. That
  // places this composite with Python and Ruby, not with Go and Swift.
  //
  // The assertion that matters is the ORDERING: `requests` must be ["GET"]. A
  // guard that fires after the PUT has already lost the field.
  describe("malformed writable fields (#576)", () => {
    const fullTodo = (id = 42, overrides: Record<string, unknown> = {}) => ({
      ...sampleTodo(id),
      starts_on: "2024-02-01",
      completion_subscribers: [{ id: 555, name: "Sub Scriber" }],
      ...overrides,
    });

    const malformed: [string, unknown][] = [
      ["false", false],
      ["zero", 0],
      ["empty array", []],
      ["empty object", {}],
      ["number", 42],
      ["true", true],
      ["array", ["x"]],
      ["object", { a: 1 }],
    ];

    const writableStrings = ["content", "description", "due_on", "starts_on"] as const;
    const idLists = ["assignees", "completion_subscribers"] as const;
    // The response key each id list is read from, and the request key it is
    // written back to.
    const idListBodyKeys: Record<string, string> = {
      assignees: "assignee_ids",
      completion_subscribers: "completion_subscriber_ids",
    };

    // Serve a GET carrying `body` and a PUT that records that it happened.
    // `body` is typed as MSW's own response-body type rather than `unknown`:
    // the malformed-*envelope* cases below deliberately serve arrays, scalars
    // and null, so the parameter has to stay as wide as JSON itself -- but no
    // wider, or the `HttpResponse.json` call cannot accept it.
    const serve = (body: JsonBodyType, requests: string[]) => {
      server.use(
        http.get(`${BASE_URL}/todos/42.json`, () => {
          requests.push("GET");
          return HttpResponse.json(body);
        }),
        http.put(`${BASE_URL}/todos/42.json`, () => {
          requests.push("PUT");
          return HttpResponse.json(fullTodo());
        })
      );
    };

    const rejection = async (promise: Promise<unknown>): Promise<unknown> =>
      promise.then(
        () => {
          throw new Error("expected the call to reject, but it resolved");
        },
        (error: unknown) => error
      );

    // Asserting only the message is vacuous about the taxonomy: a wrong `code`
    // satisfies it. The value arrived in a successful API response, so this is
    // `api_error` -- the caller passed nothing wrong.
    const expectResponseError = (error: unknown, pattern: RegExp, requests: string[]) => {
      expect(error).toBeInstanceOf(BasecampError);
      expect((error as BasecampError).code).toBe("api_error");
      expect((error as BasecampError).message).toMatch(pattern);
      expect(requests).toEqual(["GET"]);
    };

    for (const field of writableStrings) {
      it.each(malformed)(`update refuses a %s ${field} before writing`, async (_label, value) => {
        const requests: string[] = [];
        serve(fullTodo(42, { [field]: value }), requests);

        const error = await rejection(client.todos.update(42, { content: "New title" }));
        expectResponseError(error, new RegExp(`Todo field "${field}" is not a string`), requests);
      });

      it(`edit refuses a malformed ${field} before writing`, async () => {
        const requests: string[] = [];
        serve(fullTodo(42, { [field]: 42 }), requests);

        const error = await rejection(
          client.todos.edit(42, (t) => {
            t.content = "New title";
          })
        );
        expectResponseError(error, new RegExp(`Todo field "${field}" is not a string`), requests);
      });

      // The other half of the rule: absent and null are not malformed, they
      // are empty. The call overlays an ID list rather than a string so that
      // no writable string under test is overwritten by the caller.
      it.each([
        ["absent", undefined],
        ["null", null],
      ])(`treats a %s ${field} as genuinely empty`, async (_label, value) => {
        let putBody: Record<string, unknown> = {};
        const body = fullTodo(42, { [field]: value });
        if (value === undefined) delete (body as Record<string, unknown>)[field];
        // Basecamp never stores a start date without a due date, so a read
        // with no due date carries no start date either (SPEC.md §5 Dates).
        if (field === "due_on") delete (body as Record<string, unknown>).starts_on;
        server.use(
          http.get(`${BASE_URL}/todos/42.json`, () => HttpResponse.json(body)),
          http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
            putBody = (await request.json()) as Record<string, unknown>;
            return HttpResponse.json(fullTodo());
          })
        );

        if (field === "content") {
          // Pre-existing, unchanged by these guards: the generated `replace`
          // presence-validates content, so an empty one is refused client-side
          // as a caller `validation` error before any PUT. Recorded here so the
          // divergence from Python and Ruby (which send `content: ""`) is
          // visible rather than folded into a skipped case.
          const error = await rejection(client.todos.update(42, { assigneeIds: [100] }));
          expect((error as BasecampError).code).toBe("validation");
          return;
        }

        await client.todos.update(42, { assigneeIds: [100] });

        // Dates included: an empty one is sent as "", never left off the wire.
        expect(putBody[field]).toBe("");
      });
    }

    for (const field of idLists) {
      it.each(malformed.filter(([, v]) => !Array.isArray(v)))(
        `update refuses a %s ${field} before writing`,
        async (_label, value) => {
          const requests: string[] = [];
          serve(fullTodo(42, { [field]: value }), requests);

          const error = await rejection(client.todos.update(42, { content: "New title" }));
          expectResponseError(error, new RegExp(`Todo field "${field}" is not an array`), requests);
        }
      );

      it(`update refuses a non-object ${field} element before writing`, async () => {
        const requests: string[] = [];
        serve(fullTodo(42, { [field]: ["nope"] }), requests);

        const error = await rejection(client.todos.update(42, { content: "New title" }));
        expectResponseError(
          error,
          new RegExp(`Todo field "${field}"\\[0\\] is not an object`),
          requests
        );
      });

      // The ID lists are resent in full, so a float, boolean or null id would
      // be written as the complete assignee set.
      //
      // A STRING id is not on this list. BC3 serializes person ids as strings
      // on some payloads, and `generated.Person.Id` is a `types.FlexibleInt64`,
      // so the reference reads `"007"` as person 7 and completes the update.
      //
      // These are refused by the READ now, before the guard sees them: `GetTodo`
      // decodes `assignees` / `completion_subscribers` as `FlexibleInt64`, whose
      // number path fails on each of them, which is where Go's own Update
      // composite fails too (go/pkg/types/flexible_int64.go:56-61).
      it.each([
        ["float", 10.5],
        ["NaN", Number.NaN],
        ["null", null],
        ["boolean", true],
      ])(`update refuses a %s ${field} id before writing`, async (_label, badId) => {
        const requests: string[] = [];
        serve(fullTodo(42, { [field]: [{ id: badId, name: "Jane" }] }), requests);

        const error = await rejection(client.todos.update(42, { content: "New title" }));
        expectResponseError(
          error,
          new RegExp(`GetTodo returned a person id at ${field}\\.\\[\\] that is not a valid int64`),
          requests
        );
      });

      it(`completes an update whose ${field} id arrived as a string, as the reference does`, async () => {
        // The divergence this test used to pin, flipped. Go reads `"007"` as
        // person 7 through `FlexibleInt64` and completes this update. The
        // positional normalizer does not reach `assignees` (that key carries
        // `MyAssignmentAssignee`, a plain `int64`, on another schema); the
        // `GetTodo` read converts it at its `FlexibleInt64` site instead, and
        // the merge-safe guard reads any string that remains by the same scan.
        const requests: string[] = [];
        let putBody: Record<string, unknown> = {};
        server.use(
          http.get(`${BASE_URL}/todos/42.json`, () => {
            requests.push("GET");
            return HttpResponse.json(fullTodo(42, { [field]: [{ id: "007", name: "Jane" }] }) as JsonBodyType);
          }),
          http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
            requests.push("PUT");
            putBody = (await request.json()) as Record<string, unknown>;
            return HttpResponse.json(fullTodo(42) as JsonBodyType);
          })
        );

        await client.todos.update(42, { content: "New title" });

        expect(requests).toEqual(["GET", "PUT"]);
        expect(putBody[idListBodyKeys[field]]).toEqual([7]);
      });

      // A string id read the way the reference reads one, through the whole
      // composite. The normalizer does not walk `assignees`; the `GetTodo` read
      // decodes them at its `FlexibleInt64` sites before the guard sees them, and
      // merge-safe.test.ts pins the guard on its own, independent of either.
      // Measured through the reference's own Update composite.
      it.each([
        ["a bare numeric string", "1049715914", 1049715914],
        ["leading zeros", "007", 7],
        ["a minus sign", "-5", -5],
        ["a plus sign", "+5", 5], // which /^-?\d+$/ rejects and ParseInt accepts
        ["the LocalPerson sentinel", "basecamp", 0],
        ["an empty string", "", 0],
        ["a leading space", " 12", 0], // Go trims nothing; Number(" 12") says 12
        ["a hex literal", "0x10", 0],
        ["a decimal point", "12.0", 0],
        ["a numeric separator", "1_0", 0],
        ["a fullwidth digit", "\uFF17", 0],
        ["junk after uint64 max", "18446744073709551615x", 0], // syntax wins the scan
      ])(
        `update reads %s ${field} id the way the reference does`,
        async (_label, rawId, expected) => {
          let putBody: Record<string, unknown> = {};
          server.use(
            http.get(`${BASE_URL}/todos/42.json`, () =>
              HttpResponse.json(fullTodo(42, { [field]: [{ id: rawId, name: "Jane" }] }) as JsonBodyType)
            ),
            http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
              putBody = (await request.json()) as Record<string, unknown>;
              return HttpResponse.json(fullTodo(42) as JsonBodyType);
            })
          );

          await client.todos.update(42, { content: "New title" });

          expect(putBody[idListBodyKeys[field]]).toEqual([expected]);
        }
      );

      // The RANGE refusal, which goes the other way from the SYNTAX one above
      // and is decided one digit earlier: "…615x" is the system actor, "…616x"
      // overflows inside the scan before the 'x' is reached and fails the read —
      // the `GetTodo` read itself, as `FlexibleInt64` fails it in Go
      // (go/pkg/types/flexible_int64.go:43-44).
      it.each([["9223372036854775808"], ["18446744073709551616x"]])(
        `update refuses the ${field} id %s, whose digits overflow int64`,
        async (rawId) => {
          const requests: string[] = [];
          serve(fullTodo(42, { [field]: [{ id: rawId, name: "Jane" }] }), requests);

          const error = await rejection(client.todos.update(42, { content: "New title" }));
          expectResponseError(
            error,
            new RegExp(`GetTodo returned a person id at ${field}\\.\\[\\] that overflows int64`),
            requests
          );
        }
      );

      // Two shapes the reference WRITES BACK rather than refusing, measured
      // through its own Update composite: an element with no `id` is the zero
      // value of the flexible decoder, and a null ELEMENT decodes to the zero
      // `Person`. An explicit `"id": null` is neither — it reaches the decoder,
      // whose number path fails on an empty buffer — which is why it stays in
      // the refusal table above.
      it.each([
        ["an element with no id", [{ name: "Jane" }]],
        ["a null element", [null]],
      ])(
        `update writes back %s in ${field} as the system actor 0`,
        async (_label, people) => {
          const requests: string[] = [];
          let putBody: Record<string, unknown> = {};
          server.use(
            http.get(`${BASE_URL}/todos/42.json`, () => {
              requests.push("GET");
              return HttpResponse.json(fullTodo(42, { [field]: people }) as JsonBodyType);
            }),
            http.put(`${BASE_URL}/todos/42.json`, async ({ request }) => {
              requests.push("PUT");
              putBody = (await request.json()) as Record<string, unknown>;
              return HttpResponse.json(fullTodo(42) as JsonBodyType);
            })
          );

          await client.todos.update(42, { content: "New title" });

          expect(requests).toEqual(["GET", "PUT"]);
          expect(putBody[idListBodyKeys[field]]).toEqual([0]);
        }
      );
    }

    // One level up from the field guards: a successful GET can return a
    // scalar, an array or null, and reading a property off null throws a raw
    // TypeError instead of the documented statusless api_error.
    it.each([
      ["array", []],
      ["string", "todo"],
      ["number", 42],
      ["null", null],
      ["boolean", true],
    ])("update refuses a %s response body before writing", async (_label, body) => {
      const requests: string[] = [];
      serve(body, requests);

      const error = await rejection(client.todos.update(42, { content: "New title" }));
      expectResponseError(error, /GetTodo returned/, requests);
    });
  });
});
