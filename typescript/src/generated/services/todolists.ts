/**
 * Todolists service for the Basecamp API.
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
 * Options for get.
 */
export interface GetTodolistOptions {
  /** When true, the response also carries what the list holds, so one request
renders a whole list: `remaining_todos`, `plain_text_description` (when the
list has a description), and, for a to-do list but not a group, its
`groups` (each expanded the same way) and `recently_completed_todos`.
Only this read honors it: BC3's `todolists#show` casts `expanded` to a
boolean, and no other route that renders a Todolist passes it. */
  expanded?: boolean;
}

/**
 * Request parameters for replace.
 */
export interface ReplaceTodolistRequest {
  /** Name - presence-validated server-side, so an empty one is a 422. Required on replace; an update that omits it keeps the name */
  name: string;
  /** Description (rich text HTML) - writable for a todolist group as well as a todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's update does when it is unset; the SDK's replace sends "" for an unset one, clearing it */
  description?: string;
  /** true plots the list on the project's hill chart, false takes it off, and
omitting it leaves the list as it is. Write-only: no response says whether
a list is tracked. Ignored for a group, and where there is no hill chart or
one the caller can't change. */
  trackTodolist?: boolean;
}

/**
 * Request parameters for reposition.
 */
export interface RepositionTodolistRequest {
  /** 1-based index among the lists `show_completed` counts, the moved list left out */
  position: number;
  /** Which lists `position` counts: true counts every list, completed ones
included. Omitted or false, it counts only incomplete lists. (Omitted on a
request that carries a web session's cookie, it follows that session's "show
completed lists" setting.) */
  showCompleted?: boolean;
  /** The to-do set, or a to-do list, in the same project to move the list under
instead of its current parent. Omitted, the list stays where it is. 422 when
it is neither. An archived list answers 204 too, and nothing moves. For a
to-do list group, the project's to-do set turns the group into a to-do list
of its own. */
  parentId?: number;
}

/**
 * Options for list.
 */
export interface ListTodolistOptions extends PaginationOptions {
  /** Filter by status */
  status?: "active" | "archived" | "trashed";
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageTodolistOptions extends Omit<ListTodolistOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateTodolistRequest {
  /** Display name */
  name: string;
  /** Rich text description (HTML) */
  description?: string;
  /** Visible to clients */
  visibleToClients?: boolean;
  /** true plots the new list on the project's hill chart. Omitted, the list is
not tracked. Ignored where there is no hill chart, or one the caller can't
change. The response doesn't say whether the list is tracked. */
  trackTodolist?: boolean;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Todolists operations.
 */
export class TodolistsService extends BaseService {

  /**
   * Get a single todolist or todolist group by id
   * @param id - The id
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todolist
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.todolists.get(123);
   * ```
   */
  async get(id: number, options?: GetTodolistOptions, requestOptions?: RequestOptions): Promise<Todolist> {
    const response = await this.request<Todolist>(
      {
        service: "Todolists",
        operation: "GetTodolistOrGroup",
        resourceType: "todolist_or_group",
        isMutation: false,
        resourceId: id,
      },
      (init) =>
        this.client.GET("/todolists/{id}.json", {
          ...init,
          params: {
            path: { id },
            query: { expanded: options?.expanded },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Replace a todolist (or todolist group) with a new complete representation.
   * @param id - The id
   * @param req - Todolist_or_group request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todolist
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.todolists.replace(123, { name: "My example" });
   * ```
   */
  async replace(id: number, req: ReplaceTodolistRequest, requestOptions?: RequestOptions): Promise<Todolist> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    // An unset clearable member is sent cleared (x-basecamp-write-semantics
    // explicitClears), so the replace clears it whether or not the server
    // clears what a body omits; a request that sets no member is sent as is.
    const sendClears = [req.name, req.description, req.trackTodolist].some((v) => v != null);
    const response = await this.request<Todolist>(
      {
        service: "Todolists",
        operation: "UpdateTodolistOrGroup",
        resourceType: "todolist_or_group",
        isMutation: true,
        resourceId: id,
      },
      (init) =>
        this.client.PUT("/todolists/{id}.json", {
          ...init,
          params: {
            path: { id },
          },
          body: {
            name: req.name,
            description: req.description ?? (sendClears ? "" : undefined),
            track_todolist: req.trackTodolist,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Sends exactly the members `req` sets, as UpdateTodolistOrGroup: nothing unset is
   * filled or cleared, so Basecamp keeps every field the request leaves out. For
   * the SDK's own `update`/`edit` composites; {@link replace} is the public write.
   * @param id - The id
   * @param req - The members to send
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link replace} returns
   */
  protected async replacePartial(id: number, req: Partial<ReplaceTodolistRequest>, requestOptions?: RequestOptions): Promise<Todolist> {
    const response = await this.request<Todolist>(
      {
        service: "Todolists",
        operation: "UpdateTodolistOrGroup",
        resourceType: "todolist_or_group",
        isMutation: true,
        resourceId: id,
      },
      (init) =>
        this.client.PUT("/todolists/{id}.json", {
          ...init,
          params: {
            path: { id },
          },
          body: {
            name: req.name,
            description: req.description,
            track_todolist: req.trackTodolist,
          } as components["schemas"]["UpdateTodolistOrGroupRequestContent"],
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Reposition a to-do list within its to-do set, or move it under another parent
   * @param todolistId - The todolist ID
   * @param req - Todolist request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.todolists.reposition(123, { position: 1 });
   * ```
   */
  async reposition(todolistId: number, req: RepositionTodolistRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Todolists",
        operation: "RepositionTodolist",
        resourceType: "todolist",
        isMutation: true,
        resourceId: todolistId,
      },
      (init) =>
        this.client.PUT("/todosets/todolists/{todolistId}/position.json", {
          ...init,
          params: {
            path: { todolistId },
          },
          body: {
            position: req.position,
            show_completed: req.showCompleted,
            parent_id: req.parentId,
          },
        })
      , requestOptions
    );
  }

  /**
   * List todolists in a todoset
   * @param todosetId - The todoset ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Todolist across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.todolists.list(123);
   *
   * // With options
   * const filtered = await client.todolists.list(123, { status: "active" });
   * ```
   */
  async list(todosetId: number, options?: ListTodolistOptions, requestOptions?: RequestOptions): Promise<ListResult<Todolist>> {
    return this.requestPaginated<Todolist>(
      {
        service: "Todolists",
        operation: "ListTodolists",
        resourceType: "todolist",
        isMutation: false,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/todosets/{todosetId}/todolists.json", {
          ...init,
          params: {
            path: { todosetId },
            query: { status: options?.status, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List todolists in a todoset — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param todosetId - The todoset ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.todolists.listPage(123);
   * if (first.next) {
   *   const second = await client.todolists.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(todosetId: number, options?: ListPageTodolistOptions, requestOptions?: RequestOptions): Promise<Page<Todolist>> {
    return this.requestPage<Todolist>(
      {
        service: "Todolists",
        operation: "ListTodolists",
        resourceType: "todolist",
        isMutation: false,
        resourceId: todosetId,
      },
      (init) =>
        this.client.GET("/todosets/{todosetId}/todolists.json", {
          ...init,
          params: {
            path: { todosetId },
            query: { status: options?.status, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todosets/{todosetId}/todolists.json", params: { todosetId } }, requestOptions
    );
  }

  /**
   * Create a new todolist in a todoset
   * @param todosetId - The todoset ID
   * @param req - Todolist creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Todolist
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.todolists.create(123, { name: "My example" });
   * ```
   */
  async create(todosetId: number, req: CreateTodolistRequest, requestOptions?: RequestOptions): Promise<Todolist> {
    if (!req.name) {
      throw Errors.validation("Name is required");
    }
    const response = await this.request<Todolist>(
      {
        service: "Todolists",
        operation: "CreateTodolist",
        resourceType: "todolist",
        isMutation: true,
        resourceId: todosetId,
      },
      (init) =>
        this.client.POST("/todosets/{todosetId}/todolists.json", {
          ...init,
          params: {
            path: { todosetId },
          },
          body: {
            name: req.name,
            description: req.description,
            visible_to_clients: req.visibleToClients,
            track_todolist: req.trackTodolist,
          },
        })
      , requestOptions
    );
    return response;
  }
}