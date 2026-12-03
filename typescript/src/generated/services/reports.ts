/**
 * Reports service for the Basecamp API.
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

/** TimelineEvent entity from the Basecamp API. */
export type TimelineEvent = components["schemas"]["TimelineEvent"];
/** Person entity from the Basecamp API. */
export type Person = components["schemas"]["Person"];

/**
 * Options for progress.
 */
export interface ProgressReportOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for assigned.
 */
export interface AssignedReportOptions {
  /** Group by "bucket" or "date" */
  groupBy?: string;
}

/**
 * Options for overdue.
 */
export interface OverdueReportOptions {
  /** Page number for paginating through results. Defaults to 1. This
operation is not auto-paginated in any SDK, so a page is returned as
asked for and later pages are not followed. */
  page?: number;
}

/**
 * Options for personProgress.
 */
export interface PersonProgressReportOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Reports operations.
 */
export class ReportsService extends BaseService {

  /**
   * Get account-wide activity feed (progress report)
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every TimelineEvent across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.reports.progress();
   * ```
   */
  async progress(options?: ProgressReportOptions, requestOptions?: RequestOptions): Promise<ListResult<TimelineEvent>> {
    return this.requestPaginated(
      {
        service: "Reports",
        operation: "GetProgressReport",
        resourceType: "progress_report",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/reports/progress.json", {
          ...init,
          params: {
            query: { page: options?.page },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get upcoming schedule entries and assignable items within a date window.
   * @param windowStartsOn - Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
   * @param windowEndsOn - Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The upcoming_schedule
   *
   * @example
   * ```ts
   * const result = await client.reports.upcoming("window_starts_on", "window_ends_on");
   * ```
   */
  async upcoming(windowStartsOn: string, windowEndsOn: string, requestOptions?: RequestOptions): Promise<components["schemas"]["GetUpcomingScheduleResponseContent"]> {
    const response = await this.request(
      {
        service: "Reports",
        operation: "GetUpcomingSchedule",
        resourceType: "upcoming_schedule",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/reports/schedules/upcoming.json", {
          ...init,
          params: {
            query: { "window_starts_on": windowStartsOn, "window_ends_on": windowEndsOn },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get todos assigned to a specific person
   * @param personId - The person ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The assigned_todo
   *
   * @example
   * ```ts
   * const result = await client.reports.assigned(123);
   * ```
   */
  async assigned(personId: number, options?: AssignedReportOptions, requestOptions?: RequestOptions): Promise<components["schemas"]["GetAssignedTodosResponseContent"]> {
    const response = await this.request(
      {
        service: "Reports",
        operation: "GetAssignedTodos",
        resourceType: "assigned_todo",
        isMutation: false,
        resourceId: personId,
      },
      (init) =>
        this.client.GET("/reports/todos/assigned/{personId}", {
          ...init,
          params: {
            path: { personId },
            query: { "group_by": options?.groupBy },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get one page of overdue todos grouped by lateness, latest first.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The overdue_todo
   *
   * @example
   * ```ts
   * const result = await client.reports.overdue();
   * ```
   */
  async overdue(options?: OverdueReportOptions, requestOptions?: RequestOptions): Promise<components["schemas"]["GetOverdueTodosResponseContent"]> {
    const response = await this.request(
      {
        service: "Reports",
        operation: "GetOverdueTodos",
        resourceType: "overdue_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/reports/todos/overdue.json", {
          ...init,
          params: {
            query: { page: options?.page },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a person's activity timeline
   * @param personId - The person ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Wrapper with events as ListResult<TimelineEvent> across all pages
   *
   * @example
   * ```ts
   * const result = await client.reports.personProgress(123);
   * ```
   */
  async personProgress(personId: number, options?: PersonProgressReportOptions, requestOptions?: RequestOptions): Promise<{ person: Person; events: ListResult<TimelineEvent> }> {
    return this.requestPaginatedWrapped<"events", TimelineEvent>(
      {
        service: "Reports",
        operation: "GetPersonProgress",
        resourceType: "person_progress",
        isMutation: false,
        resourceId: personId,
      },
      (init) =>
        this.client.GET("/reports/users/progress/{personId}.json", {
          ...init,
          params: {
            path: { personId },
            query: { page: options?.page },
          },
        })
      , "events", options, requestOptions
    ) as unknown as { person: Person; events: ListResult<TimelineEvent> };
  }
}