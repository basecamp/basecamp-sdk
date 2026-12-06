/**
 * ClientReplies service for the Basecamp API.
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

/** ClientReply entity from the Basecamp API. */
export type ClientReply = components["schemas"]["ClientReply"];

/**
 * Options for list.
 */
export interface ListClientReplyOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageClientReplyOptions extends Omit<ListClientReplyOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for ClientReplies operations.
 */
export class ClientRepliesService extends BaseService {

  /**
   * List all client replies for a recording (correspondence or approval)
   * @param bucketId - The bucket ID
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every ClientReply across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.clientReplies.list(123, 123);
   *
   * // With options
   * const filtered = await client.clientReplies.list(123, 123, { page: 1 });
   * ```
   */
  async list(bucketId: number, recordingId: number, options?: ListClientReplyOptions, requestOptions?: RequestOptions): Promise<ListResult<ClientReply>> {
    return this.requestPaginated<ClientReply>(
      {
        service: "ClientReplies",
        operation: "ListClientReplies",
        resourceType: "client_replie",
        isMutation: false,
        projectId: bucketId,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/client/recordings/{recordingId}/replies.json", {
          ...init,
          params: {
            path: { bucketId, recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all client replies for a recording (correspondence or approval) — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param bucketId - The bucket ID
   * @param recordingId - The recording ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.clientReplies.listPage(123, 123);
   * if (first.next) {
   *   const second = await client.clientReplies.listPage(123, 123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(bucketId: number, recordingId: number, options?: ListPageClientReplyOptions, requestOptions?: RequestOptions): Promise<Page<ClientReply>> {
    return this.requestPage<ClientReply>(
      {
        service: "ClientReplies",
        operation: "ListClientReplies",
        resourceType: "client_replie",
        isMutation: false,
        projectId: bucketId,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/client/recordings/{recordingId}/replies.json", {
          ...init,
          params: {
            path: { bucketId, recordingId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/buckets/{bucketId}/client/recordings/{recordingId}/replies.json", params: { bucketId, recordingId } }, requestOptions
    );
  }

  /**
   * Get a single client reply by id
   * @param bucketId - The bucket ID
   * @param recordingId - The recording ID
   * @param replyId - The reply ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ClientReply
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.clientReplies.get(123, 123, 123);
   * ```
   */
  async get(bucketId: number, recordingId: number, replyId: number, requestOptions?: RequestOptions): Promise<ClientReply> {
    const response = await this.request<ClientReply>(
      {
        service: "ClientReplies",
        operation: "GetClientReply",
        resourceType: "client_reply",
        isMutation: false,
        projectId: bucketId,
        resourceId: replyId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/client/recordings/{recordingId}/replies/{replyId}.json", {
          ...init,
          params: {
            path: { bucketId, recordingId, replyId },
          },
        })
      , requestOptions
    );
    return response;
  }
}