/**
 * Forwards service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";

// =============================================================================
// Types
// =============================================================================

/** Forward entity from the Basecamp API. */
export type Forward = components["schemas"]["Forward"];
/** ForwardReply entity from the Basecamp API. */
export type ForwardReply = components["schemas"]["ForwardReply"];
/** Inbox entity from the Basecamp API. */
export type Inbox = components["schemas"]["Inbox"];

/**
 * Options for listReplies.
 */
export interface ListRepliesForwardOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listRepliesPage: those of listReplies without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListRepliesPageForwardOptions extends Omit<ListRepliesForwardOptions, "maxItems">, PageReadOptions {}

/**
 * Options for list.
 */
export interface ListForwardOptions extends PaginationOptions {
  /** Filter by sort */
  sort?: "created_at" | "updated_at";
  /** Filter by direction */
  direction?: "asc" | "desc";
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageForwardOptions extends Omit<ListForwardOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Forwards operations.
 */
export class ForwardsService extends BaseService {

  /**
   * Get a forward by ID
   * @param forwardId - The forward ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Forward
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.forwards.get(123);
   * ```
   */
  async get(forwardId: number, requestOptions?: RequestOptions): Promise<Forward> {
    const response = await this.request<Forward>(
      {
        service: "Forwards",
        operation: "GetForward",
        resourceType: "forward",
        isMutation: false,
        resourceId: forwardId,
      },
      (init) =>
        this.client.GET("/inbox_forwards/{forwardId}.json", {
          ...init,
          params: {
            path: { forwardId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List all replies to a forward
   * @param forwardId - The forward ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every ForwardReply across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.forwards.listReplies(123);
   *
   * // With options
   * const filtered = await client.forwards.listReplies(123, { page: 1 });
   * ```
   */
  async listReplies(forwardId: number, options?: ListRepliesForwardOptions, requestOptions?: RequestOptions): Promise<ListResult<ForwardReply>> {
    return this.requestPaginated<ForwardReply>(
      {
        service: "Forwards",
        operation: "ListForwardReplies",
        resourceType: "forward_replie",
        isMutation: false,
        resourceId: forwardId,
      },
      (init) =>
        this.client.GET("/inbox_forwards/{forwardId}/replies.json", {
          ...init,
          params: {
            path: { forwardId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all replies to a forward — one page.
   *
   * The single-page read of {@link listReplies}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param forwardId - The forward ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.forwards.listRepliesPage(123);
   * if (first.next) {
   *   const second = await client.forwards.listRepliesPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listRepliesPage(forwardId: number, options?: ListRepliesPageForwardOptions, requestOptions?: RequestOptions): Promise<Page<ForwardReply>> {
    return this.requestPage<ForwardReply>(
      {
        service: "Forwards",
        operation: "ListForwardReplies",
        resourceType: "forward_replie",
        isMutation: false,
        resourceId: forwardId,
      },
      (init) =>
        this.client.GET("/inbox_forwards/{forwardId}/replies.json", {
          ...init,
          params: {
            path: { forwardId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/inbox_forwards/{forwardId}/replies.json", params: { forwardId } }, requestOptions
    );
  }

  /**
   * Get a forward reply by ID
   * @param forwardId - The forward ID
   * @param replyId - The reply ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ForwardReply
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.forwards.getReply(123, 123);
   * ```
   */
  async getReply(forwardId: number, replyId: number, requestOptions?: RequestOptions): Promise<ForwardReply> {
    const response = await this.request<ForwardReply>(
      {
        service: "Forwards",
        operation: "GetForwardReply",
        resourceType: "forward_reply",
        isMutation: false,
        resourceId: replyId,
      },
      (init) =>
        this.client.GET("/inbox_forwards/{forwardId}/replies/{replyId}.json", {
          ...init,
          params: {
            path: { forwardId, replyId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get an inbox by ID
   * @param inboxId - The inbox ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Inbox
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.forwards.getInbox(123);
   * ```
   */
  async getInbox(inboxId: number, requestOptions?: RequestOptions): Promise<Inbox> {
    const response = await this.request<Inbox>(
      {
        service: "Forwards",
        operation: "GetInbox",
        resourceType: "inbox",
        isMutation: false,
        resourceId: inboxId,
      },
      (init) =>
        this.client.GET("/inboxes/{inboxId}.json", {
          ...init,
          params: {
            path: { inboxId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List all forwards in an inbox
   * @param inboxId - The inbox ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Forward across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.forwards.list(123);
   *
   * // With options
   * const filtered = await client.forwards.list(123, { sort: "created_at" });
   * ```
   */
  async list(inboxId: number, options?: ListForwardOptions, requestOptions?: RequestOptions): Promise<ListResult<Forward>> {
    return this.requestPaginated<Forward>(
      {
        service: "Forwards",
        operation: "ListForwards",
        resourceType: "forward",
        isMutation: false,
        resourceId: inboxId,
      },
      (init) =>
        this.client.GET("/inboxes/{inboxId}/inbox_forwards.json", {
          ...init,
          params: {
            path: { inboxId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all forwards in an inbox — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param inboxId - The inbox ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.forwards.listPage(123);
   * if (first.next) {
   *   const second = await client.forwards.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(inboxId: number, options?: ListPageForwardOptions, requestOptions?: RequestOptions): Promise<Page<Forward>> {
    return this.requestPage<Forward>(
      {
        service: "Forwards",
        operation: "ListForwards",
        resourceType: "forward",
        isMutation: false,
        resourceId: inboxId,
      },
      (init) =>
        this.client.GET("/inboxes/{inboxId}/inbox_forwards.json", {
          ...init,
          params: {
            path: { inboxId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/inboxes/{inboxId}/inbox_forwards.json", params: { inboxId } }, requestOptions
    );
  }
}