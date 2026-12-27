/**
 * Todos service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";
import { isCalendarDate } from "../../calendar-date.js";
import type { TodoCompletionLink } from "../links.js";

// =============================================================================
// Types
// =============================================================================

/** Todo entity from the Basecamp API. */
export type Todo = components["schemas"]["Todo"];

/**
 * Options for listTodosetTodos.
 */
export interface ListTodosetTodosTodoOptions extends PaginationOptions {
  /** Filter by status */
  status?: "active" | "archived" | "trashed";
  /** Completed */
  completed?: boolean;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listTodosetTodosPage: those of listTodosetTodos without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListTodosetTodosPageTodoOptions extends Omit<ListTodosetTodosTodoOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createTodosetTodo.
 */
export interface CreateTodosetTodoTodoRequest {
  /** Text content */
  content: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
  /** Person IDs to notify on completion */
  completionSubscriberIds?: number[];
  /** Whether to send notifications to relevant people */
  notify?: boolean;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Start date (YYYY-MM-DD) */
  startsOn?: string;
  /** How a to-do repeats, as written on create and replace. BC3 permits exactly
`schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
derives the start date and time of day from the to-do's dates, and the
days for every frequency but `every_day` and a `custom_month` without a
week_instance, which take them from `schedule.days`. What it derives reads
back in repetition_schedule rather than being written here. */
  repetitionScheduleAttributes?: components["schemas"]["TodoRepetitionScheduleAttributes"];
}

/**
 * Options for list.
 */
export interface ListTodoOptions extends PaginationOptions {
  /** Filter by status */
  status?: "active" | "archived" | "trashed";
  /** Completed */
  completed?: boolean;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageTodoOptions extends Omit<ListTodoOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateTodoRequest {
  /** Text content */
  content: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
  /** Person IDs to notify on completion */
  completionSubscriberIds?: number[];
  /** Whether to send notifications to relevant people */
  notify?: boolean;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Start date (YYYY-MM-DD) */
  startsOn?: string;
  /** How a to-do repeats, as written on create and replace. BC3 permits exactly
`schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
derives the start date and time of day from the to-do's dates, and the
days for every frequency but `every_day` and a `custom_month` without a
week_instance, which take them from `schedule.days`. What it derives reads
back in repetition_schedule rather than being written here. */
  repetitionScheduleAttributes?: components["schemas"]["TodoRepetitionScheduleAttributes"];
}

/**
 * Request parameters for replace.
 */
export interface ReplaceTodoRequest {
  /** Text content */
  content: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
  /** Person IDs to notify on completion */
  completionSubscriberIds?: number[];
  /** Whether to send notifications to relevant people */
  notify?: boolean;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Start date (YYYY-MM-DD) */
  startsOn?: string;
  /** How a to-do repeats, as written on create and replace. BC3 permits exactly
`schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
derives the start date and time of day from the to-do's dates, and the
days for every frequency but `every_day` and a `custom_month` without a
week_instance, which take them from `schedule.days`. What it derives reads
back in repetition_schedule rather than being written here. */
  repetitionScheduleAttributes?: components["schemas"]["TodoRepetitionScheduleAttributes"];
}

/**
 * Request parameters for reposition.
 */
export interface RepositionTodoRequest {
  /** Position for ordering (1-based) */
  position: number;
  /** A to-do list, or the project's to-do set, in the same project, to move the
todo into instead of its current parent. 422 when it is neither. */
  parentId?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Todos operations.
 */
export class TodosService extends BaseService {

  /**
   * List the to-dos directly under a project's to-do set, outside any to-do list
   * @param bucketId - The bucket ID
   * @param todosetId - The todoset ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Todo across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.todos.listTodosetTodos(123, 123);
   *
   * // With options
   * const filtered = await client.todos.listTodosetTodos(123, 123, { status: "active" });
   * ```
   */
  async listTodosetTodos(bucketId: number, todosetId: number, options?: ListTodosetTodosTodoOptions, requestOptions?: RequestOptions): Promise<ListResult<Todo>> {
    return this.requestPaginated<Todo>(
      {
        service: "Todos",
        operation: "ListTodosetTodos",
        resourceType: "todo",
        isMutation: false,
        projectId: bucketId,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/todosets/{todosetId}/todos.json", {
          ...init,
          params: {
            path: { bucketId, todosetId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List the to-dos directly under a project's to-do set, outside any to-do list — one page.
   *
   * The single-page read of {@link listTodosetTodos}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param bucketId - The bucket ID
   * @param todosetId - The todoset ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.todos.listTodosetTodosPage(123, 123);
   * if (first.next) {
   *   const second = await client.todos.listTodosetTodosPage(123, 123, { continuation: first.next });
   * }
   * ```
   */
  async listTodosetTodosPage(bucketId: number, todosetId: number, options?: ListTodosetTodosPageTodoOptions, requestOptions?: RequestOptions): Promise<Page<Todo>> {
    return this.requestPage<Todo>(
      {
        service: "Todos",
        operation: "ListTodosetTodos",
        resourceType: "todo",
        isMutation: false,
        projectId: bucketId,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/todosets/{todosetId}/todos.json", {
          ...init,
          params: {
            path: { bucketId, todosetId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/buckets/{bucketId}/todosets/{todosetId}/todos.json", params: { bucketId, todosetId } }, requestOptions
    );
  }

  /**
   * Create a to-do directly under a project's to-do set, outside any to-do list.
   * @param bucketId - The bucket ID
   * @param todosetId - The todoset ID
   * @param req - Todo creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todo
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.todos.createTodosetTodo(123, 123, { content: "Hello world" });
   * ```
   */
  async createTodosetTodo(bucketId: number, todosetId: number, req: CreateTodosetTodoTodoRequest, requestOptions?: RequestOptions): Promise<Todo> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    if (req.startsOn && !isCalendarDate(req.startsOn)) {
      throw Errors.validation("Starts on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Todo>(
      {
        service: "Todos",
        operation: "CreateTodosetTodo",
        resourceType: "todo",
        isMutation: true,
        projectId: bucketId,
        resourceId: todosetId,
      },
      (init) =>
        this.client.POST("/buckets/{bucketId}/todosets/{todosetId}/todos.json", {
          ...init,
          params: {
            path: { bucketId, todosetId },
          },
          body: {
            content: req.content,
            description: req.description,
            assignee_ids: req.assigneeIds,
            completion_subscriber_ids: req.completionSubscriberIds,
            notify: req.notify,
            due_on: req.dueOn,
            starts_on: req.startsOn,
            repetition_schedule_attributes: req.repetitionScheduleAttributes,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List todos in a todolist
   * @param todolistId - The todolist ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Todo across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.todos.list(123);
   *
   * // With options
   * const filtered = await client.todos.list(123, { status: "active" });
   * ```
   */
  async list(todolistId: number, options?: ListTodoOptions, requestOptions?: RequestOptions): Promise<ListResult<Todo>> {
    return this.requestPaginated<Todo>(
      {
        service: "Todos",
        operation: "ListTodos",
        resourceType: "todo",
        isMutation: false,
        resourceId: todolistId,
      },
      (init) =>
        this.client.GET("/todolists/{todolistId}/todos.json", {
          ...init,
          params: {
            path: { todolistId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List todos in a todolist — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param todolistId - The todolist ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.todos.listPage(123);
   * if (first.next) {
   *   const second = await client.todos.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(todolistId: number, options?: ListPageTodoOptions, requestOptions?: RequestOptions): Promise<Page<Todo>> {
    return this.requestPage<Todo>(
      {
        service: "Todos",
        operation: "ListTodos",
        resourceType: "todo",
        isMutation: false,
        resourceId: todolistId,
      },
      (init) =>
        this.client.GET("/todolists/{todolistId}/todos.json", {
          ...init,
          params: {
            path: { todolistId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todolists/{todolistId}/todos.json", params: { todolistId } }, requestOptions
    );
  }

  /**
   * Create a new todo in a todolist
   * @param todolistId - The todolist ID
   * @param req - Todo creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todo
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.todos.create(123, { content: "Hello world" });
   * ```
   */
  async create(todolistId: number, req: CreateTodoRequest, requestOptions?: RequestOptions): Promise<Todo> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    if (req.startsOn && !isCalendarDate(req.startsOn)) {
      throw Errors.validation("Starts on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Todo>(
      {
        service: "Todos",
        operation: "CreateTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todolistId,
      },
      (init) =>
        this.client.POST("/todolists/{todolistId}/todos.json", {
          ...init,
          params: {
            path: { todolistId },
          },
          body: {
            content: req.content,
            description: req.description,
            assignee_ids: req.assigneeIds,
            completion_subscriber_ids: req.completionSubscriberIds,
            notify: req.notify,
            due_on: req.dueOn,
            starts_on: req.startsOn,
            repetition_schedule_attributes: req.repetitionScheduleAttributes,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a single todo by id, even one in the trash: its `status` is then `trashed`.
   * @param todoId - The todo ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todo
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.todos.get(123);
   * ```
   */
  async get(todoId: number, requestOptions?: RequestOptions): Promise<Todo> {
    const response = await this.request<Todo>(
      {
        service: "Todos",
        operation: "GetTodo",
        resourceType: "todo",
        isMutation: false,
        resourceId: todoId,
      },
      (init) =>
        this.client.GET("/todos/{todoId}.json", {
          ...init,
          params: {
            path: { todoId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Replace a todo with a new complete representation.
   * @param todoId - The todo ID
   * @param req - Todo request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todo
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.todos.replace(123, { content: "Hello world" });
   * ```
   */
  async replace(todoId: number, req: ReplaceTodoRequest, requestOptions?: RequestOptions): Promise<Todo> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    if (req.startsOn && !isCalendarDate(req.startsOn)) {
      throw Errors.validation("Starts on must be in YYYY-MM-DD format");
    }
    // An unset clearable member is sent cleared (x-basecamp-write-semantics
    // explicitClears), so the replace clears it whether or not the server
    // clears what a body omits; a request that sets no member is sent as is.
    const sendClears = [
      req.content,
      req.description,
      req.assigneeIds,
      req.completionSubscriberIds,
      req.notify,
      req.dueOn,
      req.startsOn,
      req.repetitionScheduleAttributes,
    ].some((v) => v != null);
    const response = await this.request<Todo>(
      {
        service: "Todos",
        operation: "ReplaceTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      (init) =>
        this.client.PUT("/todos/{todoId}.json", {
          ...init,
          params: {
            path: { todoId },
          },
          body: {
            content: req.content,
            description: req.description ?? (sendClears ? "" : undefined),
            assignee_ids: req.assigneeIds ?? (sendClears ? [] : undefined),
            completion_subscriber_ids: req.completionSubscriberIds ?? (sendClears ? [] : undefined),
            notify: req.notify,
            due_on: req.dueOn ?? req.startsOn ?? (sendClears ? "" : undefined),
            starts_on: req.startsOn ?? (sendClears ? "" : undefined),
            repetition_schedule_attributes: req.repetitionScheduleAttributes,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Sends exactly the members `req` sets, as ReplaceTodo: nothing unset is
   * filled or cleared, so Basecamp keeps every field the request leaves out. For
   * the SDK's own `update`/`edit` composites; {@link replace} is the public write.
   * @param todoId - The todo ID
   * @param req - The members to send
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link replace} returns
   */
  protected async replacePartial(todoId: number, req: Partial<ReplaceTodoRequest>, requestOptions?: RequestOptions): Promise<Todo> {
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    if (req.startsOn && !isCalendarDate(req.startsOn)) {
      throw Errors.validation("Starts on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Todo>(
      {
        service: "Todos",
        operation: "ReplaceTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      (init) =>
        this.client.PUT("/todos/{todoId}.json", {
          ...init,
          params: {
            path: { todoId },
          },
          body: {
            content: req.content,
            description: req.description,
            assignee_ids: req.assigneeIds,
            completion_subscriber_ids: req.completionSubscriberIds,
            notify: req.notify,
            due_on: req.dueOn,
            starts_on: req.startsOn,
            repetition_schedule_attributes: req.repetitionScheduleAttributes,
          } as components["schemas"]["ReplaceTodoRequestContent"],
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Mark a todo as complete
   * @param todoId - The todo ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.complete(123);
   * ```
   */
  async complete(todoId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Todos",
        operation: "CompleteTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      (init) =>
        this.client.POST("/todos/{todoId}/completion.json", {
          ...init,
          params: {
            path: { todoId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark a todo as complete
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a TodoCompletion link.
   * @param link - A TodoCompletionLink read from a model, or rebuilt with `todoCompletionLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a TodoCompletion link of this client's origin and account
   */
  async completeByLink(link: TodoCompletionLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "TodoCompletion", "todos/*/completion");
    const info = {
      service: "Todos",
      operation: "CompleteTodo",
      resourceType: "todo",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("POST", info, url, init),
      requestOptions,
    );
  }

  /**
   * Mark a todo as incomplete
   * @param todoId - The todo ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.uncomplete(123);
   * ```
   */
  async uncomplete(todoId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Todos",
        operation: "UncompleteTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      (init) =>
        this.client.DELETE("/todos/{todoId}/completion.json", {
          ...init,
          params: {
            path: { todoId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark a todo as incomplete
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a TodoCompletion link.
   * @param link - A TodoCompletionLink read from a model, or rebuilt with `todoCompletionLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a TodoCompletion link of this client's origin and account
   */
  async uncompleteByLink(link: TodoCompletionLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "TodoCompletion", "todos/*/completion");
    const info = {
      service: "Todos",
      operation: "UncompleteTodo",
      resourceType: "todo",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("DELETE", info, url, init),
      requestOptions,
    );
  }

  /**
   * Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
   * @param todoId - The todo ID
   * @param req - Todo request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.reposition(123, { position: 1 });
   * ```
   */
  async reposition(todoId: number, req: RepositionTodoRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Todos",
        operation: "RepositionTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      (init) =>
        this.client.PUT("/todos/{todoId}/position.json", {
          ...init,
          params: {
            path: { todoId },
          },
          body: {
            position: req.position,
            parent_id: req.parentId,
          },
        })
      , requestOptions
    );
  }
}