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
import type { Page, PageReadOptions } from "../../pagination.js";

// =============================================================================
// Types
// =============================================================================

/** TimelineEvent entity from the Basecamp API. */
export type TimelineEvent = components["schemas"]["TimelineEvent"];
/** Person entity from the Basecamp API. */
export type Person = components["schemas"]["Person"];

/**
 * Options for myUpcomingSchedule.
 */
export interface MyUpcomingScheduleReportOptions {
  /** IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown. */
  timeZone?: string;
}

/**
 * Options for progress.
 */
export interface ProgressReportOptions extends PaginationOptions {
  /** The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today. */
  date?: string;
  /** The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`. */
  since?: string;
  /** The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday. */
  until?: string;
  /** Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it. */
  projectIds?: number[];
  /** Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it. */
  peopleIds?: number[];
  /** The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`. */
  filter?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for progressPage: those of progress without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ProgressPageReportOptions extends Omit<ProgressReportOptions, "maxItems">, PageReadOptions {}

/**
 * Options for upcoming.
 */
export interface UpcomingReportOptions {
  /** IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown. */
  timeZone?: string;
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

/**
 * Options for personProgressPage: those of personProgress without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface PersonProgressPageReportOptions extends Omit<PersonProgressReportOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Reports operations.
 */
export class ReportsService extends BaseService {

  /**
   * Get the current user's own upcoming schedule: the same report as
   * @param windowStartsOn - Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
   * @param windowEndsOn - Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_upcoming_schedule
   *
   * @example
   * ```ts
   * const result = await client.reports.myUpcomingSchedule("window_starts_on", "window_ends_on");
   * ```
   */
  async myUpcomingSchedule(windowStartsOn: string, windowEndsOn: string, options?: MyUpcomingScheduleReportOptions, requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyUpcomingScheduleResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyUpcomingScheduleResponseContent"]>(
      {
        service: "Reports",
        operation: "GetMyUpcomingSchedule",
        resourceType: "my_upcoming_schedule",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/schedules/upcoming.json", {
          ...init,
          params: {
            query: { "window_starts_on": windowStartsOn, "window_ends_on": windowEndsOn, "time_zone": options?.timeZone },
          },
        })
      , requestOptions
    );
    return response;
  }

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
    return this.requestPaginated<TimelineEvent>(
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
            query: { date: options?.date, since: options?.since, until: options?.until, "project_ids[]": options?.projectIds, "people_ids[]": options?.peopleIds, filter: options?.filter, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get account-wide activity feed (progress report) — one page.
   *
   * The single-page read of {@link progress}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.reports.progressPage();
   * if (first.next) {
   *   const second = await client.reports.progressPage({ continuation: first.next });
   * }
   * ```
   */
  async progressPage(options?: ProgressPageReportOptions, requestOptions?: RequestOptions): Promise<Page<TimelineEvent>> {
    return this.requestPage<TimelineEvent>(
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
            query: { date: options?.date, since: options?.since, until: options?.until, "project_ids[]": options?.projectIds, "people_ids[]": options?.peopleIds, filter: options?.filter, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/reports/progress.json", params: {} }, requestOptions
    );
  }

  /**
   * Get upcoming schedule entries and assignable items within a date window.
   * @param windowStartsOn - Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
   * @param windowEndsOn - Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The upcoming_schedule
   *
   * @example
   * ```ts
   * const result = await client.reports.upcoming("window_starts_on", "window_ends_on");
   * ```
   */
  async upcoming(windowStartsOn: string, windowEndsOn: string, options?: UpcomingReportOptions, requestOptions?: RequestOptions): Promise<components["schemas"]["GetUpcomingScheduleResponseContent"]> {
    const response = await this.request<components["schemas"]["GetUpcomingScheduleResponseContent"]>(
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
            query: { "window_starts_on": windowStartsOn, "window_ends_on": windowEndsOn, "time_zone": options?.timeZone },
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
    const response = await this.request<components["schemas"]["GetAssignedTodosResponseContent"]>(
      {
        service: "Reports",
        operation: "GetAssignedTodos",
        resourceType: "assigned_todo",
        isMutation: false,
        resourceId: personId,
      },
      (init) =>
        this.client.GET("/reports/todos/assigned/{personId}.json", {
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
    const response = await this.request<components["schemas"]["GetOverdueTodosResponseContent"]>(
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
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , "events", options, requestOptions
    ) as unknown as { person: Person; events: ListResult<TimelineEvent> };
  }

  /**
   * Get a person's activity timeline — one page.
   *
   * The single-page read of {@link personProgress}: exactly one request, no
   * Link following. Pass the returned `events.next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param personId - The person ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Wrapper with events as a Page of this page's items
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.reports.personProgressPage(123);
   * if (first.events.next) {
   *   const second = await client.reports.personProgressPage(123, { continuation: first.events.next });
   * }
   * ```
   */
  async personProgressPage(personId: number, options?: PersonProgressPageReportOptions, requestOptions?: RequestOptions): Promise<{ person: Person; events: Page<TimelineEvent> }> {
    return this.requestPageWrapped<"events", TimelineEvent>(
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
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , "events", options?.continuation, { path: "/reports/users/progress/{personId}.json", params: { personId } }, requestOptions
    ) as unknown as { person: Person; events: Page<TimelineEvent> };
  }
}