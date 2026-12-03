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
    return this.requestPaginated(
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
            query: { sort: options?.sort, direction: options?.direction, page: options?.page },
          },
        })
      , options, requestOptions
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
    const response = await this.request(
      {
        service: "ClientCorrespondences",
        operation: "GetClientCorrespondence",
        resourceType: "client_correspondence",
        isMutation: false,
        resourceId: correspondenceId,
      },
      (init) =>
        this.client.GET("/client/correspondences/{correspondenceId}", {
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