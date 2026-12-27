/**
 * Messages service for the Basecamp API.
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

/** Message entity from the Basecamp API. */
export type Message = components["schemas"]["Message"];

/**
 * Options for list.
 */
export interface ListMessageOptions extends PaginationOptions {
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
export interface ListPageMessageOptions extends Omit<ListMessageOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateMessageRequest {
  /** Subject line */
  subject: string;
  /** Text content */
  content?: string;
  /** Status */
  status?: "active" | "drafted";
  /** Category id */
  categoryId?: number;
  /** Subscriptions */
  subscriptions?: number[];
  /** Visible to clients */
  visibleToClients?: boolean;
}

/**
 * Request parameters for update.
 */
export interface UpdateMessageRequest {
  /** Subject line */
  subject?: string;
  /** Text content */
  content?: string;
  /** Status */
  status?: "active" | "drafted";
  /** Category id. Unset leaves it unchanged, an id sets it, and "" removes it. */
  categoryId?: number | "";
  /** The `content_version` of the read this update is based on. When the
message's subject or content has been edited since, Basecamp answers 409
(ContentVersionConflictError) and saves nothing. Send the version you read,
never one fetched just to send: a fresh version always matches, and the
update then erases the edit it should have stopped at. Omitted, the update
goes through unchecked. */
  contentVersion?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Messages operations.
 */
export class MessagesService extends BaseService {

  /**
   * List messages on a message board
   * @param boardId - The board ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Message across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.messages.list(123);
   *
   * // With options
   * const filtered = await client.messages.list(123, { sort: "created_at" });
   * ```
   */
  async list(boardId: number, options?: ListMessageOptions, requestOptions?: RequestOptions): Promise<ListResult<Message>> {
    return this.requestPaginated<Message>(
      {
        service: "Messages",
        operation: "ListMessages",
        resourceType: "message",
        isMutation: false,
        resourceId: boardId,
      },
      (init) =>
        this.client.GET("/message_boards/{boardId}/messages.json", {
          ...init,
          params: {
            path: { boardId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List messages on a message board — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param boardId - The board ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.messages.listPage(123);
   * if (first.next) {
   *   const second = await client.messages.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(boardId: number, options?: ListPageMessageOptions, requestOptions?: RequestOptions): Promise<Page<Message>> {
    return this.requestPage<Message>(
      {
        service: "Messages",
        operation: "ListMessages",
        resourceType: "message",
        isMutation: false,
        resourceId: boardId,
      },
      (init) =>
        this.client.GET("/message_boards/{boardId}/messages.json", {
          ...init,
          params: {
            path: { boardId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/message_boards/{boardId}/messages.json", params: { boardId } }, requestOptions
    );
  }

  /**
   * Create a new message on a message board
   * @param boardId - The board ID
   * @param req - Message creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Message
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.messages.create(123, { subject: "example" });
   * ```
   */
  async create(boardId: number, req: CreateMessageRequest, requestOptions?: RequestOptions): Promise<Message> {
    if (!req.subject) {
      throw Errors.validation("Subject is required");
    }
    const response = await this.request<Message>(
      {
        service: "Messages",
        operation: "CreateMessage",
        resourceType: "message",
        isMutation: true,
        resourceId: boardId,
      },
      (init) =>
        this.client.POST("/message_boards/{boardId}/messages.json", {
          ...init,
          params: {
            path: { boardId },
          },
          body: {
            subject: req.subject,
            content: req.content,
            status: req.status,
            category_id: req.categoryId,
            subscriptions: req.subscriptions,
            visible_to_clients: req.visibleToClients,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a single message by id
   * @param messageId - The message ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Message
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.messages.get(123);
   * ```
   */
  async get(messageId: number, requestOptions?: RequestOptions): Promise<Message> {
    const response = await this.request<Message>(
      {
        service: "Messages",
        operation: "GetMessage",
        resourceType: "message",
        isMutation: false,
        resourceId: messageId,
      },
      (init) =>
        this.client.GET("/messages/{messageId}.json", {
          ...init,
          params: {
            path: { messageId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing message
   * @param messageId - The message ID
   * @param req - Message update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Message
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.messages.update(123, { subject: "example" });
   * ```
   */
  async update(messageId: number, req: UpdateMessageRequest, requestOptions?: RequestOptions): Promise<Message> {
    const response = await this.request<Message>(
      {
        service: "Messages",
        operation: "UpdateMessage",
        resourceType: "message",
        isMutation: true,
        resourceId: messageId,
      },
      (init) =>
        this.client.PUT("/messages/{messageId}.json", {
          ...init,
          params: {
            path: { messageId },
          },
          body: {
            subject: req.subject,
            content: req.content,
            status: req.status,
            category_id: req.categoryId,
            content_version: req.contentVersion,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Pin a message to the top of the message board
   * @param messageId - The message ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.messages.pin(123);
   * ```
   */
  async pin(messageId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Messages",
        operation: "PinMessage",
        resourceType: "message",
        isMutation: true,
        resourceId: messageId,
      },
      (init) =>
        this.client.POST("/recordings/{messageId}/pin.json", {
          ...init,
          params: {
            path: { messageId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Unpin a message from the message board
   * @param messageId - The message ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.messages.unpin(123);
   * ```
   */
  async unpin(messageId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Messages",
        operation: "UnpinMessage",
        resourceType: "message",
        isMutation: true,
        resourceId: messageId,
      },
      (init) =>
        this.client.DELETE("/recordings/{messageId}/pin.json", {
          ...init,
          params: {
            path: { messageId },
          },
        })
      , requestOptions
    );
  }
}