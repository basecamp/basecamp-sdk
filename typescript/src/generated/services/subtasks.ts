/**
 * Subtasks service for the Basecamp API.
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
import type { SubtaskCompletionLink } from "../links.js";

// =============================================================================
// Types
// =============================================================================

/** Subtask entity from the Basecamp API. */
export type Subtask = components["schemas"]["Subtask"];
/** @deprecated renamed to Subtask, the same Kanban::Step record. */
export type CardStep = Subtask;

/**
 * Options for list.
 */
export interface ListSubtaskOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageSubtaskOptions extends Omit<ListSubtaskOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateSubtaskRequest {
  /** Title */
  title: string;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
}

/**
 * Request parameters for update.
 */
export interface UpdateSubtaskRequest {
  /** Title */
  title?: string;
  /** Due date (YYYY-MM-DD) */
  dueOn?: string;
  /** Person IDs to assign to */
  assigneeIds?: number[];
}

/**
 * Request parameters for reposition.
 */
export interface RepositionSubtaskRequest {
  /** The 1-based position to move it to */
  position: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Subtasks operations.
 */
export class SubtasksService extends BaseService {

  /**
   * List a recording's subtasks, in position order
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Subtask across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.subtasks.list(123);
   *
   * // With options
   * const filtered = await client.subtasks.list(123, { page: 1 });
   * ```
   */
  async list(recordingId: number, options?: ListSubtaskOptions, requestOptions?: RequestOptions): Promise<ListResult<Subtask>> {
    return this.requestPaginated<Subtask>(
      {
        service: "Subtasks",
        operation: "ListSubtasks",
        resourceType: "subtask",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/subtasks.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List a recording's subtasks, in position order — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param recordingId - The recording ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.subtasks.listPage(123);
   * if (first.next) {
   *   const second = await client.subtasks.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(recordingId: number, options?: ListPageSubtaskOptions, requestOptions?: RequestOptions): Promise<Page<Subtask>> {
    return this.requestPage<Subtask>(
      {
        service: "Subtasks",
        operation: "ListSubtasks",
        resourceType: "subtask",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/subtasks.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/recordings/{recordingId}/subtasks.json", params: { recordingId } }, requestOptions
    );
  }

  /**
   * Create a subtask under a to-do or a card
   * @param recordingId - The recording ID
   * @param req - Subtask creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subtask
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.subtasks.create(123, { title: "example" });
   * ```
   */
  async create(recordingId: number, req: CreateSubtaskRequest, requestOptions?: RequestOptions): Promise<Subtask> {
    if (!req.title) {
      throw Errors.validation("Title is required");
    }
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Subtask>(
      {
        service: "Subtasks",
        operation: "CreateSubtask",
        resourceType: "subtask",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/subtasks.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            title: req.title,
            due_on: req.dueOn,
            assignee_ids: req.assigneeIds,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a subtask by ID
   * @param subtaskId - The subtask ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subtask
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.subtasks.get(123);
   * ```
   */
  async get(subtaskId: number, requestOptions?: RequestOptions): Promise<Subtask> {
    const response = await this.request<Subtask>(
      {
        service: "Subtasks",
        operation: "GetSubtask",
        resourceType: "subtask",
        isMutation: false,
        resourceId: subtaskId,
      },
      (init) =>
        this.client.GET("/subtasks/{subtaskId}.json", {
          ...init,
          params: {
            path: { subtaskId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update a subtask
   * @param subtaskId - The subtask ID
   * @param req - Subtask update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Subtask
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.subtasks.update(123, { title: "example" });
   * ```
   */
  async update(subtaskId: number, req: UpdateSubtaskRequest, requestOptions?: RequestOptions): Promise<Subtask> {
    if (req.dueOn && !isCalendarDate(req.dueOn)) {
      throw Errors.validation("Due on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Subtask>(
      {
        service: "Subtasks",
        operation: "UpdateSubtask",
        resourceType: "subtask",
        isMutation: true,
        resourceId: subtaskId,
      },
      (init) =>
        this.client.PUT("/subtasks/{subtaskId}.json", {
          ...init,
          params: {
            path: { subtaskId },
          },
          body: {
            title: req.title,
            due_on: req.dueOn,
            assignee_ids: req.assigneeIds,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Delete a subtask
   * @param subtaskId - The subtask ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.subtasks.delete(123);
   * ```
   */
  async delete(subtaskId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Subtasks",
        operation: "DeleteSubtask",
        resourceType: "subtask",
        isMutation: true,
        resourceId: subtaskId,
      },
      (init) =>
        this.client.DELETE("/subtasks/{subtaskId}.json", {
          ...init,
          params: {
            path: { subtaskId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark a subtask as completed
   * @param subtaskId - The subtask ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.subtasks.complete(123);
   * ```
   */
  async complete(subtaskId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Subtasks",
        operation: "CompleteSubtask",
        resourceType: "subtask",
        isMutation: true,
        resourceId: subtaskId,
      },
      (init) =>
        this.client.POST("/subtasks/{subtaskId}/completion.json", {
          ...init,
          params: {
            path: { subtaskId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark a subtask as completed
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a SubtaskCompletion link.
   * @param link - A SubtaskCompletionLink read from a model, or rebuilt with `subtaskCompletionLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a SubtaskCompletion link of this client's origin and account
   */
  async completeByLink(link: SubtaskCompletionLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "SubtaskCompletion", "subtasks/*/completion");
    const info = {
      service: "Subtasks",
      operation: "CompleteSubtask",
      resourceType: "subtask",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("POST", info, url, init),
      requestOptions,
    );
  }

  /**
   * Mark a subtask as not completed
   * @param subtaskId - The subtask ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.subtasks.uncomplete(123);
   * ```
   */
  async uncomplete(subtaskId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Subtasks",
        operation: "UncompleteSubtask",
        resourceType: "subtask",
        isMutation: true,
        resourceId: subtaskId,
      },
      (init) =>
        this.client.DELETE("/subtasks/{subtaskId}/completion.json", {
          ...init,
          params: {
            path: { subtaskId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Mark a subtask as not completed
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a SubtaskCompletion link.
   * @param link - A SubtaskCompletionLink read from a model, or rebuilt with `subtaskCompletionLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a SubtaskCompletion link of this client's origin and account
   */
  async uncompleteByLink(link: SubtaskCompletionLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "SubtaskCompletion", "subtasks/*/completion");
    const info = {
      service: "Subtasks",
      operation: "UncompleteSubtask",
      resourceType: "subtask",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("DELETE", info, url, init),
      requestOptions,
    );
  }

  /**
   * Move a subtask to a new position among its siblings
   * @param subtaskId - The subtask ID
   * @param req - Subtask request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.subtasks.reposition(123, { position: 1 });
   * ```
   */
  async reposition(subtaskId: number, req: RepositionSubtaskRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Subtasks",
        operation: "RepositionSubtask",
        resourceType: "subtask",
        isMutation: true,
        resourceId: subtaskId,
      },
      (init) =>
        this.client.PUT("/subtasks/{subtaskId}/position.json", {
          ...init,
          params: {
            path: { subtaskId },
          },
          body: {
            position: req.position,
          },
        })
      , requestOptions
    );
  }
}