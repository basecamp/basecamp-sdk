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
import type { Page, PageReadOptions } from "../../pagination.js";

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

/**
 * Options for listPage: those of list without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListPageEventOptions extends Omit<ListEventOptions, "maxItems">, PageReadOptions {}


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
    return this.requestPaginated<Event>(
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
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all events for a recording — one page.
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
   * const first = await client.events.listPage(123);
   * if (first.next) {
   *   const second = await client.events.listPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listPage(recordingId: number, options?: ListPageEventOptions, requestOptions?: RequestOptions): Promise<Page<Event>> {
    return this.requestPage<Event>(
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
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/recordings/{recordingId}/events.json", params: { recordingId } }, requestOptions
    );
  }
}