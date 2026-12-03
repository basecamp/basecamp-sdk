/**
 * Events service for the Basecamp API.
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

/** Event entity from the Basecamp API. */
export type Event = components["schemas"]["Event"];

/**
 * Options for list.
 */
export interface ListEventOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Events operations.
 */
export class EventsService extends BaseService {

  /**
   * List all events for a recording
   * @param recordingId - The recording ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Event across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.events.list(123);
   *
   * // With options
   * const filtered = await client.events.list(123, { page: 1 });
   * ```
   */
  async list(recordingId: number, options?: ListEventOptions, requestOptions?: RequestOptions): Promise<ListResult<Event>> {
    return this.requestPaginated(
      {
        service: "Events",
        operation: "ListEvents",
        resourceType: "event",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/events.json", {
          ...init,
          params: {
            path: { recordingId },
            query: { page: options?.page },
          },
        })
      , options, requestOptions
    );
  }
}