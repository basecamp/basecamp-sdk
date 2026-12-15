/**
 * MyAssignments service for the Basecamp API.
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


/**
 * Options for listMyAssigningsByProject.
 */
export interface ListMyAssigningsByProjectMyAssignmentOptions extends PaginationOptions {
}

/**
 * Options for listMyAssigningsByProjectPage: those of listMyAssigningsByProject without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListMyAssigningsByProjectPageMyAssignmentOptions extends Omit<ListMyAssigningsByProjectMyAssignmentOptions, "maxItems">, PageReadOptions {}

/**
 * Options for listMyCompletedAssignings.
 */
export interface ListMyCompletedAssigningsMyAssignmentOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listMyCompletedAssigningsPage: those of listMyCompletedAssignings without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListMyCompletedAssigningsPageMyAssignmentOptions extends Omit<ListMyCompletedAssigningsMyAssignmentOptions, "maxItems">, PageReadOptions {}

/**
 * Options for listMyOverdueAssignings.
 */
export interface ListMyOverdueAssigningsMyAssignmentOptions extends PaginationOptions {
}

/**
 * Options for listMyOverdueAssigningsPage: those of listMyOverdueAssignings without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListMyOverdueAssigningsPageMyAssignmentOptions extends Omit<ListMyOverdueAssigningsMyAssignmentOptions, "maxItems">, PageReadOptions {}

/**
 * Options for listMyAssignmentsByProject.
 */
export interface ListMyAssignmentsByProjectMyAssignmentOptions extends PaginationOptions {
}

/**
 * Options for listMyAssignmentsByProjectPage: those of listMyAssignmentsByProject without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListMyAssignmentsByProjectPageMyAssignmentOptions extends Omit<ListMyAssignmentsByProjectMyAssignmentOptions, "maxItems">, PageReadOptions {}

/**
 * Options for listMyCompletedAssignments.
 */
export interface ListMyCompletedAssignmentsMyAssignmentOptions extends PaginationOptions {
}

/**
 * Options for listMyCompletedAssignmentsPage: those of listMyCompletedAssignments without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListMyCompletedAssignmentsPageMyAssignmentOptions extends Omit<ListMyCompletedAssignmentsMyAssignmentOptions, "maxItems">, PageReadOptions {}

/**
 * Options for myDueAssignments.
 */
export interface MyDueAssignmentsMyAssignmentOptions {
  /** Filter by due date range: overdue, due_today, due_tomorrow,
due_later_this_week, due_next_week, due_later */
  scope?: string;
}

/**
 * Request parameters for prioritizeAssignment.
 */
export interface PrioritizeAssignmentMyAssignmentRequest {
  /** The recording id to prioritize. */
  id: number;
}

/**
 * Request parameters for reorderUpNext.
 */
export interface ReorderUpNextMyAssignmentRequest {
  /** The recording id to move, chosen the same way as when prioritizing. */
  sourceId: number;
  /** The 1-based position to move it to. */
  position: number;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for MyAssignments operations.
 */
export class MyAssignmentsService extends BaseService {

  /**
   * List the to-dos and cards the current user assigned to other people that
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.listMyAssigningsByProject();
   * ```
   */
  async listMyAssigningsByProject(options?: ListMyAssigningsByProjectMyAssignmentOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["MyAssignmentProject"]>> {
    return this.requestPaginated<components["schemas"]["MyAssignmentProject"]>(
      {
        service: "MyAssignments",
        operation: "ListMyAssigningsByProject",
        resourceType: "my_assignings_by_project",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignings/buckets.json", {
          ...init,
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List the to-dos and cards the current user assigned to other people that — one page.
   *
   * The single-page read of {@link listMyAssigningsByProject}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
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
   * const first = await client.myAssignments.listMyAssigningsByProjectPage();
   * if (first.next) {
   *   const second = await client.myAssignments.listMyAssigningsByProjectPage({ continuation: first.next });
   * }
   * ```
   */
  async listMyAssigningsByProjectPage(options?: ListMyAssigningsByProjectPageMyAssignmentOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["MyAssignmentProject"]>> {
    return this.requestPage<components["schemas"]["MyAssignmentProject"]>(
      {
        service: "MyAssignments",
        operation: "ListMyAssigningsByProject",
        resourceType: "my_assignings_by_project",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignings/buckets.json", {
          ...init,
        })
      , options?.continuation, { path: "/my/assignings/buckets.json", params: {} }, requestOptions
    );
  }

  /**
   * List the completed to-dos, cards and steps the current user assigned to
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.listMyCompletedAssignings();
   *
   * // With options
   * const filtered = await client.myAssignments.listMyCompletedAssignings({ page: 1 });
   * ```
   */
  async listMyCompletedAssignings(options?: ListMyCompletedAssigningsMyAssignmentOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["MyAssignment"]>> {
    return this.requestPaginated<components["schemas"]["MyAssignment"]>(
      {
        service: "MyAssignments",
        operation: "ListMyCompletedAssignings",
        resourceType: "my_completed_assigning",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignings/completed.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List the completed to-dos, cards and steps the current user assigned to — one page.
   *
   * The single-page read of {@link listMyCompletedAssignings}: exactly one request, no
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
   * const first = await client.myAssignments.listMyCompletedAssigningsPage();
   * if (first.next) {
   *   const second = await client.myAssignments.listMyCompletedAssigningsPage({ continuation: first.next });
   * }
   * ```
   */
  async listMyCompletedAssigningsPage(options?: ListMyCompletedAssigningsPageMyAssignmentOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["MyAssignment"]>> {
    return this.requestPage<components["schemas"]["MyAssignment"]>(
      {
        service: "MyAssignments",
        operation: "ListMyCompletedAssignings",
        resourceType: "my_completed_assigning",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignings/completed.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/my/assignings/completed.json", params: {} }, requestOptions
    );
  }

  /**
   * List the overdue to-dos, cards and steps the current user assigned to other
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.listMyOverdueAssignings();
   * ```
   */
  async listMyOverdueAssignings(options?: ListMyOverdueAssigningsMyAssignmentOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["MyAssignment"]>> {
    return this.requestPaginated<components["schemas"]["MyAssignment"]>(
      {
        service: "MyAssignments",
        operation: "ListMyOverdueAssignings",
        resourceType: "my_overdue_assigning",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignings/overdue.json", {
          ...init,
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List the overdue to-dos, cards and steps the current user assigned to other — one page.
   *
   * The single-page read of {@link listMyOverdueAssignings}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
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
   * const first = await client.myAssignments.listMyOverdueAssigningsPage();
   * if (first.next) {
   *   const second = await client.myAssignments.listMyOverdueAssigningsPage({ continuation: first.next });
   * }
   * ```
   */
  async listMyOverdueAssigningsPage(options?: ListMyOverdueAssigningsPageMyAssignmentOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["MyAssignment"]>> {
    return this.requestPage<components["schemas"]["MyAssignment"]>(
      {
        service: "MyAssignments",
        operation: "ListMyOverdueAssignings",
        resourceType: "my_overdue_assigning",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignings/overdue.json", {
          ...init,
        })
      , options?.continuation, { path: "/my/assignings/overdue.json", params: {} }, requestOptions
    );
  }

  /**
   * Get the current user's active assignments grouped into priorities and non_priorities.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The my_assignment
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.myAssignments();
   * ```
   */
  async myAssignments(requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyAssignmentsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyAssignmentsResponseContent"]>(
      {
        service: "MyAssignments",
        operation: "GetMyAssignments",
        resourceType: "my_assignment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignments.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List the current user's active assignments that aren't in Up Next, grouped
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.listMyAssignmentsByProject();
   * ```
   */
  async listMyAssignmentsByProject(options?: ListMyAssignmentsByProjectMyAssignmentOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["MyAssignmentProject"]>> {
    return this.requestPaginated<components["schemas"]["MyAssignmentProject"]>(
      {
        service: "MyAssignments",
        operation: "ListMyAssignmentsByProject",
        resourceType: "my_assignments_by_project",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignments/buckets.json", {
          ...init,
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List the current user's active assignments that aren't in Up Next, grouped — one page.
   *
   * The single-page read of {@link listMyAssignmentsByProject}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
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
   * const first = await client.myAssignments.listMyAssignmentsByProjectPage();
   * if (first.next) {
   *   const second = await client.myAssignments.listMyAssignmentsByProjectPage({ continuation: first.next });
   * }
   * ```
   */
  async listMyAssignmentsByProjectPage(options?: ListMyAssignmentsByProjectPageMyAssignmentOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["MyAssignmentProject"]>> {
    return this.requestPage<components["schemas"]["MyAssignmentProject"]>(
      {
        service: "MyAssignments",
        operation: "ListMyAssignmentsByProject",
        resourceType: "my_assignments_by_project",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignments/buckets.json", {
          ...init,
        })
      , options?.continuation, { path: "/my/assignments/buckets.json", params: {} }, requestOptions
    );
  }

  /**
   * Get the current user's completed assignments.
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of results
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.myCompletedAssignments();
   * ```
   */
  async myCompletedAssignments(requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyCompletedAssignmentsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyCompletedAssignmentsResponseContent"]>(
      {
        service: "MyAssignments",
        operation: "GetMyCompletedAssignments",
        resourceType: "my_completed_assignment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignments/completed.json", {
          ...init,
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * List the current user's completed assignments, most recently completed
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.listMyCompletedAssignments();
   * ```
   */
  async listMyCompletedAssignments(options?: ListMyCompletedAssignmentsMyAssignmentOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["MyAssignment"]>> {
    return this.requestPaginated<components["schemas"]["MyAssignment"]>(
      {
        service: "MyAssignments",
        operation: "ListMyCompletedAssignments",
        resourceType: "my_completed_assignment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignments/completed.json?page=1", {
          ...init,
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List the current user's completed assignments, most recently completed — one page.
   *
   * The single-page read of {@link listMyCompletedAssignments}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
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
   * const first = await client.myAssignments.listMyCompletedAssignmentsPage();
   * if (first.next) {
   *   const second = await client.myAssignments.listMyCompletedAssignmentsPage({ continuation: first.next });
   * }
   * ```
   */
  async listMyCompletedAssignmentsPage(options?: ListMyCompletedAssignmentsPageMyAssignmentOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["MyAssignment"]>> {
    return this.requestPage<components["schemas"]["MyAssignment"]>(
      {
        service: "MyAssignments",
        operation: "ListMyCompletedAssignments",
        resourceType: "my_completed_assignment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignments/completed.json?page=1", {
          ...init,
        })
      , options?.continuation, { path: "/my/assignments/completed.json?page=1", params: {} }, requestOptions
    );
  }

  /**
   * Get the current user's assignments filtered by due date scope.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of results
   *
   * @example
   * ```ts
   * const result = await client.myAssignments.myDueAssignments();
   * ```
   */
  async myDueAssignments(options?: MyDueAssignmentsMyAssignmentOptions, requestOptions?: RequestOptions): Promise<components["schemas"]["GetMyDueAssignmentsResponseContent"]> {
    const response = await this.request<components["schemas"]["GetMyDueAssignmentsResponseContent"]>(
      {
        service: "MyAssignments",
        operation: "GetMyDueAssignments",
        resourceType: "my_due_assignment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/assignments/due.json", {
          ...init,
          params: {
            query: { scope: options?.scope },
          },
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Add a recording to Up Next — the current user's ordered list of prioritized
   * @param req - Resource request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.myAssignments.prioritizeAssignment({ id: 1 });
   * ```
   */
  async prioritizeAssignment(req: PrioritizeAssignmentMyAssignmentRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "MyAssignments",
        operation: "PrioritizeAssignment",
        resourceType: "resource",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/my/priorities.json", {
          ...init,
          body: {
            id: req.id,
          },
        })
      , requestOptions
    );
  }

  /**
   * Remove a recording from Up Next. Exact-target:
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.myAssignments.deprioritizeAssignment(123);
   * ```
   */
  async deprioritizeAssignment(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "MyAssignments",
        operation: "DeprioritizeAssignment",
        resourceType: "resource",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.DELETE("/my/priorities/{recordingId}.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Move an already-prioritized recording to a new 1-based position in Up Next
   * @param req - Resource request parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.myAssignments.reorderUpNext({ sourceId: 1, position: 1 });
   * ```
   */
  async reorderUpNext(req: ReorderUpNextMyAssignmentRequest, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "MyAssignments",
        operation: "ReorderUpNext",
        resourceType: "resource",
        isMutation: true,
      },
      (init) =>
        this.client.POST("/my/priority_moves.json", {
          ...init,
          body: {
            source_id: req.sourceId,
            position: req.position,
          },
        })
      , requestOptions
    );
  }
}