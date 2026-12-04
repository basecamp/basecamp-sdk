/**
 * Timeline service for the Basecamp API.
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

/** TimelineEvent entity from the Basecamp API. */
export type TimelineEvent = components["schemas"]["TimelineEvent"];

/**
 * Options for projectTimeline.
 */
export interface ProjectTimelineTimelineOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for projectTimelinePage: those of projectTimeline without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ProjectTimelinePageTimelineOptions extends Omit<ProjectTimelineTimelineOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Timeline operations.
 */
export class TimelineService extends BaseService {

  /**
   * Get project timeline
   * @param projectId - The project ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every TimelineEvent across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.timeline.projectTimeline(123);
   * ```
   */
  async projectTimeline(projectId: number, options?: ProjectTimelineTimelineOptions, requestOptions?: RequestOptions): Promise<ListResult<TimelineEvent>> {
    return this.requestPaginated<TimelineEvent>(
      {
        service: "Timeline",
        operation: "GetProjectTimeline",
        resourceType: "project_timeline",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/timeline.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get project timeline — one page.
   *
   * The single-page read of {@link projectTimeline}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param projectId - The project ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.timeline.projectTimelinePage(123);
   * if (first.next) {
   *   const second = await client.timeline.projectTimelinePage(123, { continuation: first.next });
   * }
   * ```
   */
  async projectTimelinePage(projectId: number, options?: ProjectTimelinePageTimelineOptions, requestOptions?: RequestOptions): Promise<Page<TimelineEvent>> {
    return this.requestPage<TimelineEvent>(
      {
        service: "Timeline",
        operation: "GetProjectTimeline",
        resourceType: "project_timeline",
        isMutation: false,
        projectId,
      },
      (init) =>
        this.client.GET("/projects/{projectId}/timeline.json", {
          ...init,
          params: {
            path: { projectId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/projects/{projectId}/timeline.json", params: { projectId } }, requestOptions
    );
  }
}