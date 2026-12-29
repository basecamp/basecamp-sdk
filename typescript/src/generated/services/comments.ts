/**
 * Comments service for the Basecamp API.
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

/** Comment entity from the Basecamp API. */
export type Comment = components["schemas"]["Comment"];

/**
 * Request parameters for update.
 */
export interface UpdateCommentRequest {
  /** Text content */
  content: string;
  /** The `content_version` of the read this update is based on. When the
comment has been edited since, Basecamp answers 409
(ContentVersionConflictError) and saves nothing. Send the version you read,
never one fetched just to send: a fresh version always matches, and the
update then erases the edit it should have stopped at. Omitted, the update
goes through unchecked. */
  contentVersion?: string;
}

/**
 * Options for list.
 */
export interface ListCommentOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageCommentOptions extends Omit<ListCommentOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for create.
 */
export interface CreateCommentRequest {
  /** Text content */
  content: string;
  /** The ID of the comment this one replies to. It must be another comment on
the same recording that is not trashed or deleted, or the create answers
404 and posts nothing (BC3 #14768). */
  originalId?: number;
  /** The part of the original comment being replied to, as plain text, kept
with the reply and shown instead of the whole original. Basecamp stores it
as sent, without checking that the original contains it. Only used with
`original_id`. */
  excerpt?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Comments operations.
 */
export class CommentsService extends BaseService {

  /**
   * Get a single comment by id
   * @param commentId - The comment ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Comment
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.comments.get(123);
   * ```
   */
  async get(commentId: number, requestOptions?: RequestOptions): Promise<Comment> {
    const response = await this.request<Comment>(
      {
        service: "Comments",
        operation: "GetComment",
        resourceType: "comment",
        isMutation: false,
        resourceId: commentId,
      },
      (init) =>
        this.client.GET("/comments/{commentId}.json", {
          ...init,
          params: {
            path: { commentId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing comment
   * @param commentId - The comment ID
   * @param req - Comment update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Comment
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.comments.update(123, { content: "Hello world" });
   * ```
   */
  async update(commentId: number, req: UpdateCommentRequest, requestOptions?: RequestOptions): Promise<Comment> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    const response = await this.request<Comment>(
      {
        service: "Comments",
        operation: "UpdateComment",
        resourceType: "comment",
        isMutation: true,
        resourceId: commentId,
      },
      (init) =>
        this.client.PUT("/comments/{commentId}.json", {
          ...init,
          params: {
            path: { commentId },
          },
          body: {
            content: req.content,
            content_version: req.contentVersion,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List comments on a recording
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Comment across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.comments.list(123);
   *
   * // With options
   * const filtered = await client.comments.list(123, { page: 1 });
   * ```
   */
  async list(recordingId: number, options?: ListCommentOptions, requestOptions?: RequestOptions): Promise<ListResult<Comment>> {
    return this.requestPaginated<Comment>(
      {
        service: "Comments",
        operation: "ListComments",
        resourceType: "comment",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/comments.json", {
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
   * List comments on a recording — one page.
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
   * const first = await client.comments.listPage(123);
   * if (first.next) {
   *   const second = await client.comments.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(recordingId: number, options?: ListPageCommentOptions, requestOptions?: RequestOptions): Promise<Page<Comment>> {
    return this.requestPage<Comment>(
      {
        service: "Comments",
        operation: "ListComments",
        resourceType: "comment",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/comments.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/recordings/{recordingId}/comments.json", params: { recordingId } }, requestOptions
    );
  }

  /**
   * Create a new comment on a recording, optionally as a reply to another one
   * @param recordingId - The recording ID
   * @param req - Comment creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Comment
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.comments.create(123, { content: "Hello world" });
   * ```
   */
  async create(recordingId: number, req: CreateCommentRequest, requestOptions?: RequestOptions): Promise<Comment> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    const response = await this.request<Comment>(
      {
        service: "Comments",
        operation: "CreateComment",
        resourceType: "comment",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/comments.json", {
          ...init,
          params: {
            path: { recordingId },
          },
          body: {
            content: req.content,
            original_id: req.originalId,
            excerpt: req.excerpt,
          },
        })
      , requestOptions
    );
    return response;
  }
}