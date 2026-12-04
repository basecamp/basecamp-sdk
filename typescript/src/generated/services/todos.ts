/**
 * Todos service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";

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
  async listTodosetTodos(bucketId: number, todosetId: number, options?: ListTodosetTodosTodoOptions): Promise<ListResult<Todo>> {
    return this.requestPaginated(
      {
        service: "Todos",
        operation: "ListTodosetTodos",
        resourceType: "todo",
        isMutation: false,
        projectId: bucketId,
        resourceId: todosetId,
      },
      () =>
        this.client.GET("/buckets/{bucketId}/todosets/{todosetId}/todos.json", {
          params: {
            path: { bucketId, todosetId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options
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
  async listTodosetTodosPage(bucketId: number, todosetId: number, options?: ListTodosetTodosPageTodoOptions): Promise<Page<Todo>> {
    return this.requestPage(
      {
        service: "Todos",
        operation: "ListTodosetTodos",
        resourceType: "todo",
        isMutation: false,
        projectId: bucketId,
        resourceId: todosetId,
      },
      () =>
        this.client.GET("/buckets/{bucketId}/todosets/{todosetId}/todos.json", {
          params: {
            path: { bucketId, todosetId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/buckets/{bucketId}/todosets/{todosetId}/todos.json", params: { bucketId, todosetId } }
    );
  }

  /**
   * Create a to-do directly under a project's to-do set, outside any to-do list.
   * @param bucketId - The bucket ID
   * @param todosetId - The todoset ID
   * @param req - Todo creation parameters
   * @returns The Todo
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.todos.createTodosetTodo(123, 123, { content: "Hello world" });
   * ```
   */
  async createTodosetTodo(bucketId: number, todosetId: number, req: CreateTodosetTodoTodoRequest): Promise<Todo> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.dueOn && !/^\d{4}-\d{2}-\d{2}$/.test(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    if (req.startsOn && !/^\d{4}-\d{2}-\d{2}$/.test(req.startsOn)) {
      throw Errors.validation("Starts on must be in YYYY-MM-DD format");
    }
    const response = await this.request(
      {
        service: "Todos",
        operation: "CreateTodosetTodo",
        resourceType: "todo",
        isMutation: true,
        projectId: bucketId,
        resourceId: todosetId,
      },
      () =>
        this.client.POST("/buckets/{bucketId}/todosets/{todosetId}/todos.json", {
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
          },
        })
    );
    return response;
  }

  /**
   * List todos in a todolist
   * @param todolistId - The todolist ID
   * @param options - Optional query parameters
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
  async list(todolistId: number, options?: ListTodoOptions): Promise<ListResult<Todo>> {
    return this.requestPaginated(
      {
        service: "Todos",
        operation: "ListTodos",
        resourceType: "todo",
        isMutation: false,
        resourceId: todolistId,
      },
      () =>
        this.client.GET("/todolists/{todolistId}/todos.json", {
          params: {
            path: { todolistId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options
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
  async listPage(todolistId: number, options?: ListPageTodoOptions): Promise<Page<Todo>> {
    return this.requestPage(
      {
        service: "Todos",
        operation: "ListTodos",
        resourceType: "todo",
        isMutation: false,
        resourceId: todolistId,
      },
      () =>
        this.client.GET("/todolists/{todolistId}/todos.json", {
          params: {
            path: { todolistId },
            query: { status: options?.status, completed: options?.completed, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todolists/{todolistId}/todos.json", params: { todolistId } }
    );
  }

  /**
   * Create a new todo in a todolist
   * @param todolistId - The todolist ID
   * @param req - Todo creation parameters
   * @returns The Todo
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.todos.create(123, { content: "Hello world" });
   * ```
   */
  async create(todolistId: number, req: CreateTodoRequest): Promise<Todo> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.dueOn && !/^\d{4}-\d{2}-\d{2}$/.test(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    if (req.startsOn && !/^\d{4}-\d{2}-\d{2}$/.test(req.startsOn)) {
      throw Errors.validation("Starts on must be in YYYY-MM-DD format");
    }
    const response = await this.request(
      {
        service: "Todos",
        operation: "CreateTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todolistId,
      },
      () =>
        this.client.POST("/todolists/{todolistId}/todos.json", {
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
          },
        })
    );
    return response;
  }

  /**
   * Get a single todo by id
   * @param todoId - The todo ID
   * @returns The Todo
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.todos.get(123);
   * ```
   */
  async get(todoId: number): Promise<Todo> {
    const response = await this.request(
      {
        service: "Todos",
        operation: "GetTodo",
        resourceType: "todo",
        isMutation: false,
        resourceId: todoId,
      },
      () =>
        this.client.GET("/todos/{todoId}", {
          params: {
            path: { todoId },
          },
        })
    );
    return response;
  }

  /**
   * Replace a todo with a new complete representation.
   * @param todoId - The todo ID
   * @param req - Todo request parameters
   * @returns The Todo
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.todos.replace(123, { content: "Hello world" });
   * ```
   */
  async replace(todoId: number, req: ReplaceTodoRequest): Promise<Todo> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.dueOn && !/^\d{4}-\d{2}-\d{2}$/.test(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    if (req.startsOn && !/^\d{4}-\d{2}-\d{2}$/.test(req.startsOn)) {
      throw Errors.validation("Starts on must be in YYYY-MM-DD format");
    }
    const response = await this.request(
      {
        service: "Todos",
        operation: "ReplaceTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      () =>
        this.client.PUT("/todos/{todoId}", {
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
          },
        })
    );
    return response;
  }

  /**
   * Mark a todo as complete
   * @param todoId - The todo ID
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.complete(123);
   * ```
   */
  async complete(todoId: number): Promise<void> {
    await this.request(
      {
        service: "Todos",
        operation: "CompleteTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      () =>
        this.client.POST("/todos/{todoId}/completion.json", {
          params: {
            path: { todoId },
          },
        })
    );
  }

  /**
   * Mark a todo as incomplete
   * @param todoId - The todo ID
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.uncomplete(123);
   * ```
   */
  async uncomplete(todoId: number): Promise<void> {
    await this.request(
      {
        service: "Todos",
        operation: "UncompleteTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      () =>
        this.client.DELETE("/todos/{todoId}/completion.json", {
          params: {
            path: { todoId },
          },
        })
    );
  }

  /**
   * Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
   * @param todoId - The todo ID
   * @param req - Todo request parameters
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todos.reposition(123, { position: 1 });
   * ```
   */
  async reposition(todoId: number, req: RepositionTodoRequest): Promise<void> {
    await this.request(
      {
        service: "Todos",
        operation: "RepositionTodo",
        resourceType: "todo",
        isMutation: true,
        resourceId: todoId,
      },
      () =>
        this.client.PUT("/todos/{todoId}/position.json", {
          params: {
            path: { todoId },
          },
          body: {
            position: req.position,
            parent_id: req.parentId,
          },
        })
    );
  }
}