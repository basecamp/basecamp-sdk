/**
 * TodolistGroups service for the Basecamp API.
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

// =============================================================================
// Types
// =============================================================================

/** Todolist entity from the Basecamp API. */
export type Todolist = components["schemas"]["Todolist"];

/**
 * Request parameters for update.
 */
export interface UpdateTodolistGroupRequest {
  /** The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown, or "" to clear it. Anything else is a 422. */
  color: string;
  /** The group's new name. Omitted, the name and description stay as they are. Sent, it erases the group's description. */
  name?: string;
}

/**
 * Request parameters for reposition.
 */
export interface RepositionTodolistGroupRequest {
  /** 1-based index among the list's groups */
  position: number;
  /** A to-do list in the same project to move the group into instead of the list
that holds it. Omitted, the group stays in its list. 422 when it isn't one.
An archived list answers 204 too, and the group isn't moved. */
  parentId?: number;
}

/**
 * Options for list.
 */
export interface ListTodolistGroupOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageTodolistGroupOptions extends Omit<ListTodolistGroupOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateTodolistGroupRequest {
  /** Display name */
  name: string;
  /** The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Anything else is a 422. */
  color?: string;
}

/**
 * Options for ungroupTodolistGroup.
 */
export interface UngroupTodolistGroupTodolistGroupOptions {
  /** Another to-do list, or a group, in the same project to move the to-dos
into instead of the list that holds the group. BC3 looks it up among the
project's to-do lists, groups included, and answers 404 when it isn't one. */
  parentId?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for TodolistGroups operations.
 */
export class TodolistGroupsService extends BaseService {

  /**
   * Set a to-do list group's color, and optionally its name, on the group's own route.
   * @param bucketId - The project that holds the group.
   * @param todolistId - The to-do list that holds the group.
   * @param groupId - The group ID
   * @param req - Todolist_group update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todolist
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.todolistGroups.update(123, 123, 123, { color: "example" });
   * ```
   */
  async update(bucketId: number, todolistId: number, groupId: number, req: UpdateTodolistGroupRequest, requestOptions?: RequestOptions): Promise<Todolist> {
    if (req.color == null) {
      throw Errors.validation("Color is required");
    }
    const response = await this.request<Todolist>(
      {
        service: "TodolistGroups",
        operation: "UpdateTodolistGroup",
        resourceType: "todolist_group",
        isMutation: true,
        projectId: bucketId,
        resourceId: groupId,
      },
      (init) =>
        this.client.PUT("/buckets/{bucketId}/todolists/{todolistId}/groups/{groupId}.json", {
          ...init,
          params: {
            path: { bucketId, todolistId, groupId },
          },
          body: {
            color: req.color,
            name: req.name,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Reposition a to-do list group within its list, or move it to another list in
   * @param groupId - The group ID
   * @param req - Todolist_group request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todolistGroups.reposition(123, { position: 1 });
   * ```
   */
  async reposition(groupId: number, req: RepositionTodolistGroupRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "TodolistGroups",
        operation: "RepositionTodolistGroup",
        resourceType: "todolist_group",
        isMutation: true,
        resourceId: groupId,
      },
      (init) =>
        this.client.PUT("/todolists/groups/{groupId}/position.json", {
          ...init,
          params: {
            path: { groupId },
          },
          body: {
            position: req.position,
            parent_id: req.parentId,
          },
        })
      , requestOptions
    );
  }

  /**
   * List groups in a todolist
   * @param todolistId - The todolist ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Todolist across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.todolistGroups.list(123);
   *
   * // With options
   * const filtered = await client.todolistGroups.list(123, { page: 1 });
   * ```
   */
  async list(todolistId: number, options?: ListTodolistGroupOptions, requestOptions?: RequestOptions): Promise<ListResult<Todolist>> {
    return this.requestPaginated<Todolist>(
      {
        service: "TodolistGroups",
        operation: "ListTodolistGroups",
        resourceType: "todolist_group",
        isMutation: false,
        resourceId: todolistId,
      },
      (init) =>
        this.client.GET("/todolists/{todolistId}/groups.json", {
          ...init,
          params: {
            path: { todolistId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List groups in a todolist — one page.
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
   * const first = await client.todolistGroups.listPage(123);
   * if (first.next) {
   *   const second = await client.todolistGroups.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(todolistId: number, options?: ListPageTodolistGroupOptions, requestOptions?: RequestOptions): Promise<Page<Todolist>> {
    return this.requestPage<Todolist>(
      {
        service: "TodolistGroups",
        operation: "ListTodolistGroups",
        resourceType: "todolist_group",
        isMutation: false,
        resourceId: todolistId,
      },
      (init) =>
        this.client.GET("/todolists/{todolistId}/groups.json", {
          ...init,
          params: {
            path: { todolistId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todolists/{todolistId}/groups.json", params: { todolistId } }, requestOptions
    );
  }

  /**
   * Create a new group in a todolist
   * @param todolistId - The todolist ID
   * @param req - Todolist_group creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todolist
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.todolistGroups.create(123, { name: "My example" });
   * ```
   */
  async create(todolistId: number, req: CreateTodolistGroupRequest, requestOptions?: RequestOptions): Promise<Todolist> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    const response = await this.request<Todolist>(
      {
        service: "TodolistGroups",
        operation: "CreateTodolistGroup",
        resourceType: "todolist_group",
        isMutation: true,
        resourceId: todolistId,
      },
      (init) =>
        this.client.POST("/todolists/{todolistId}/groups.json", {
          ...init,
          params: {
            path: { todolistId },
          },
          body: {
            name: req.name,
            color: req.color,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Ungroup a to-do list group: move its to-dos into the list that holds it and
   * @param todolistId - The to-do list that holds the group.
   * @param groupId - The group ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todolistGroups.ungroupTodolistGroup(123, 123);
   * ```
   */
  async ungroupTodolistGroup(todolistId: number, groupId: number, options?: UngroupTodolistGroupTodolistGroupOptions, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "TodolistGroups",
        operation: "UngroupTodolistGroup",
        resourceType: "resource",
        isMutation: true,
        resourceId: groupId,
      },
      (init) =>
        this.client.DELETE("/todolists/{todolistId}/groups/{groupId}.json?ungroup=true", {
          ...init,
          params: {
            path: { todolistId, groupId },
            query: { "parent_id": options?.parentId },
          },
        })
      , requestOptions
    );
  }
}