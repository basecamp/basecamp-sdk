/**
 * ClientCorrespondences service for the Basecamp API.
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

/** ClientCorrespondence entity from the Basecamp API. */
export type ClientCorrespondence = components["schemas"]["ClientCorrespondence"];

/**
 * Options for list.
 */
export interface ListClientCorrespondenceOptions extends PaginationOptions {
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
export interface ListPageClientCorrespondenceOptions extends Omit<ListClientCorrespondenceOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for ClientCorrespondences operations.
 */
export class ClientCorrespondencesService extends BaseService {

  /**
   * List all client correspondences in a project
   * @param bucketId - The bucket ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every ClientCorrespondence across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.clientCorrespondences.list(123);
   *
   * // With options
   * const filtered = await client.clientCorrespondences.list(123, { sort: "created_at" });
   * ```
   */
  async list(bucketId: number, options?: ListClientCorrespondenceOptions, requestOptions?: RequestOptions): Promise<ListResult<ClientCorrespondence>> {
    return this.requestPaginated<ClientCorrespondence>(
      {
        service: "ClientCorrespondences",
        operation: "ListClientCorrespondences",
        resourceType: "client_correspondence",
        isMutation: false,
        projectId: bucketId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/client/correspondences.json", {
          ...init,
          params: {
            path: { bucketId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all client correspondences in a project — one page.
   *
   * The single-page read of {@link list}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param bucketId - The bucket ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.clientCorrespondences.listPage(123);
   * if (first.next) {
   *   const second = await client.clientCorrespondences.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(bucketId: number, options?: ListPageClientCorrespondenceOptions, requestOptions?: RequestOptions): Promise<Page<ClientCorrespondence>> {
    return this.requestPage<ClientCorrespondence>(
      {
        service: "ClientCorrespondences",
        operation: "ListClientCorrespondences",
        resourceType: "client_correspondence",
        isMutation: false,
        projectId: bucketId,
      },
      (init) =>
        this.client.GET("/buckets/{bucketId}/client/correspondences.json", {
          ...init,
          params: {
            path: { bucketId },
            query: { sort: options?.sort, direction: options?.direction, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/buckets/{bucketId}/client/correspondences.json", params: { bucketId } }, requestOptions
    );
  }

  /**
   * Get a single client correspondence by id
   * @param correspondenceId - The correspondence ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The ClientCorrespondence
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.clientCorrespondences.get(123);
   * ```
   */
  async get(correspondenceId: number, requestOptions?: RequestOptions): Promise<ClientCorrespondence> {
    const response = await this.request<ClientCorrespondence>(
      {
        service: "ClientCorrespondences",
        operation: "GetClientCorrespondence",
        resourceType: "client_correspondence",
        isMutation: false,
        resourceId: correspondenceId,
      },
      (init) =>
        this.client.GET("/client/correspondences/{correspondenceId}.json", {
          ...init,
          params: {
            path: { correspondenceId },
          },
        })
      , requestOptions
    );
    return response;
  }
}