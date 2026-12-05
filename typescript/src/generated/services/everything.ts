/**
 * Everything service for the Basecamp API.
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

/** BucketCardsGroup entity from the Basecamp API. */
export type BucketCardsGroup = components["schemas"]["BucketCardsGroup"];
/** Card entity from the Basecamp API. */
export type Card = components["schemas"]["Card"];
/** Recording entity from the Basecamp API. */
export type Recording = components["schemas"]["Recording"];
/** EverythingFile entity from the Basecamp API. */
export type EverythingFile = components["schemas"]["EverythingFile"];
/** BucketTodosGroup entity from the Basecamp API. */
export type BucketTodosGroup = components["schemas"]["BucketTodosGroup"];
/** Todo entity from the Basecamp API. */
export type Todo = components["schemas"]["Todo"];

/**
 * Options for everythingCompletedCards.
 */
export interface EverythingCompletedCardsEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingCompletedCardsPage: those of everythingCompletedCards without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingCompletedCardsPageEverythingOptions extends Omit<EverythingCompletedCardsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingNoDueDateCards.
 */
export interface EverythingNoDueDateCardsEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingNoDueDateCardsPage: those of everythingNoDueDateCards without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingNoDueDateCardsPageEverythingOptions extends Omit<EverythingNoDueDateCardsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingNotNowCards.
 */
export interface EverythingNotNowCardsEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingNotNowCardsPage: those of everythingNotNowCards without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingNotNowCardsPageEverythingOptions extends Omit<EverythingNotNowCardsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingOpenCards.
 */
export interface EverythingOpenCardsEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingOpenCardsPage: those of everythingOpenCards without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingOpenCardsPageEverythingOptions extends Omit<EverythingOpenCardsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingOverdueCards.
 */
export interface EverythingOverdueCardsEverythingOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
}

/**
 * Options for everythingUnassignedCards.
 */
export interface EverythingUnassignedCardsEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingUnassignedCardsPage: those of everythingUnassignedCards without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingUnassignedCardsPageEverythingOptions extends Omit<EverythingUnassignedCardsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingCheckins.
 */
export interface EverythingCheckinsEverythingOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingCheckinsPage: those of everythingCheckins without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingCheckinsPageEverythingOptions extends Omit<EverythingCheckinsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingComments.
 */
export interface EverythingCommentsEverythingOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingCommentsPage: those of everythingComments without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingCommentsPageEverythingOptions extends Omit<EverythingCommentsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingFiles.
 */
export interface EverythingFilesEverythingOptions extends PaginationOptions {
  /** Filter by file kind: all (default), images, pdfs, documents, or videos. */
  kind?: string;
  /** Restrict to files created by the given people (repeatable). */
  peopleIds?: number[];
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingFilesPage: those of everythingFiles without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingFilesPageEverythingOptions extends Omit<EverythingFilesEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingForwards.
 */
export interface EverythingForwardsEverythingOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingForwardsPage: those of everythingForwards without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingForwardsPageEverythingOptions extends Omit<EverythingForwardsEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingMessages.
 */
export interface EverythingMessagesEverythingOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingMessagesPage: those of everythingMessages without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingMessagesPageEverythingOptions extends Omit<EverythingMessagesEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingCompletedTodos.
 */
export interface EverythingCompletedTodosEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingCompletedTodosPage: those of everythingCompletedTodos without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingCompletedTodosPageEverythingOptions extends Omit<EverythingCompletedTodosEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingNoDueDateTodos.
 */
export interface EverythingNoDueDateTodosEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingNoDueDateTodosPage: those of everythingNoDueDateTodos without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingNoDueDateTodosPageEverythingOptions extends Omit<EverythingNoDueDateTodosEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingOpenTodos.
 */
export interface EverythingOpenTodosEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingOpenTodosPage: those of everythingOpenTodos without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingOpenTodosPageEverythingOptions extends Omit<EverythingOpenTodosEverythingOptions, "maxItems">, PageReadOptions {}

/**
 * Options for everythingOverdueTodos.
 */
export interface EverythingOverdueTodosEverythingOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
}

/**
 * Options for everythingUnassignedTodos.
 */
export interface EverythingUnassignedTodosEverythingOptions extends PaginationOptions {
  /** Restrict to tasks assigned to at least one of the given people (repeatable).
Assignees on nested steps are not considered. */
  assigneeIds?: number[];
  /** Filter by due date: with, without, or overdue. Unrecognized values are ignored. */
  due?: string;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for everythingUnassignedTodosPage: those of everythingUnassignedTodos without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface EverythingUnassignedTodosPageEverythingOptions extends Omit<EverythingUnassignedTodosEverythingOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Everything operations.
 */
export class EverythingService extends BaseService {

  /**
   * Completed cards across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketCardsGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingCompletedCards();
   * ```
   */
  async everythingCompletedCards(options?: EverythingCompletedCardsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketCardsGroup>> {
    return this.requestPaginated<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingCompletedCards",
        resourceType: "everything_completed_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/completed.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Completed cards across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingCompletedCards}: exactly one request, no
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
   * const first = await client.everything.everythingCompletedCardsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingCompletedCardsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingCompletedCardsPage(options?: EverythingCompletedCardsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketCardsGroup>> {
    return this.requestPage<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingCompletedCards",
        resourceType: "everything_completed_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/completed.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/cards/completed.json", params: {} }, requestOptions
    );
  }

  /**
   * Open cards with no due date across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketCardsGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingNoDueDateCards();
   * ```
   */
  async everythingNoDueDateCards(options?: EverythingNoDueDateCardsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketCardsGroup>> {
    return this.requestPaginated<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingNoDueDateCards",
        resourceType: "everything_no_due_date_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/no_due_date.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Open cards with no due date across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingNoDueDateCards}: exactly one request, no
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
   * const first = await client.everything.everythingNoDueDateCardsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingNoDueDateCardsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingNoDueDateCardsPage(options?: EverythingNoDueDateCardsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketCardsGroup>> {
    return this.requestPage<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingNoDueDateCards",
        resourceType: "everything_no_due_date_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/no_due_date.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/cards/no_due_date.json", params: {} }, requestOptions
    );
  }

  /**
   * Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketCardsGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingNotNowCards();
   * ```
   */
  async everythingNotNowCards(options?: EverythingNotNowCardsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketCardsGroup>> {
    return this.requestPaginated<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingNotNowCards",
        resourceType: "everything_not_now_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/not_now.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingNotNowCards}: exactly one request, no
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
   * const first = await client.everything.everythingNotNowCardsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingNotNowCardsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingNotNowCardsPage(options?: EverythingNotNowCardsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketCardsGroup>> {
    return this.requestPage<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingNotNowCards",
        resourceType: "everything_not_now_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/not_now.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/cards/not_now.json", params: {} }, requestOptions
    );
  }

  /**
   * Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketCardsGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingOpenCards();
   * ```
   */
  async everythingOpenCards(options?: EverythingOpenCardsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketCardsGroup>> {
    return this.requestPaginated<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingOpenCards",
        resourceType: "everything_open_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/open.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Incomplete cards in active columns across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingOpenCards}: exactly one request, no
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
   * const first = await client.everything.everythingOpenCardsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingOpenCardsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingOpenCardsPage(options?: EverythingOpenCardsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketCardsGroup>> {
    return this.requestPage<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingOpenCards",
        resourceType: "everything_open_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/open.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/cards/open.json", params: {} }, requestOptions
    );
  }

  /**
   * Get every overdue card across all accessible projects, oldest-due-date-first.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of Card
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingOverdueCards();
   * ```
   */
  async everythingOverdueCards(options?: EverythingOverdueCardsEverythingOptions, requestOptions?: RequestOptions): Promise<Card[]> {
    const response = await this.request<Card[]>(
      {
        service: "Everything",
        operation: "GetEverythingOverdueCards",
        resourceType: "everything_overdue_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/overdue.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due },
          },
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Open, unassigned cards across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketCardsGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingUnassignedCards();
   * ```
   */
  async everythingUnassignedCards(options?: EverythingUnassignedCardsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketCardsGroup>> {
    return this.requestPaginated<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingUnassignedCards",
        resourceType: "everything_unassigned_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/unassigned.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Open, unassigned cards across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingUnassignedCards}: exactly one request, no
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
   * const first = await client.everything.everythingUnassignedCardsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingUnassignedCardsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingUnassignedCardsPage(options?: EverythingUnassignedCardsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketCardsGroup>> {
    return this.requestPage<BucketCardsGroup>(
      {
        service: "Everything",
        operation: "GetEverythingUnassignedCards",
        resourceType: "everything_unassigned_card",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/cards/unassigned.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/cards/unassigned.json", params: {} }, requestOptions
    );
  }

  /**
   * Get every automatic check-in answer across all accessible projects, newest-first.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Recording across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingCheckins();
   * ```
   */
  async everythingCheckins(options?: EverythingCheckinsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<Recording>> {
    return this.requestPaginated<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingCheckins",
        resourceType: "everything_checkin",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/checkins.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get every automatic check-in answer across all accessible projects, newest-first. — one page.
   *
   * The single-page read of {@link everythingCheckins}: exactly one request, no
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
   * const first = await client.everything.everythingCheckinsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingCheckinsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingCheckinsPage(options?: EverythingCheckinsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<Recording>> {
    return this.requestPage<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingCheckins",
        resourceType: "everything_checkin",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/checkins.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/checkins.json", params: {} }, requestOptions
    );
  }

  /**
   * Get every comment across all accessible projects, newest-first (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Recording across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingComments();
   * ```
   */
  async everythingComments(options?: EverythingCommentsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<Recording>> {
    return this.requestPaginated<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingComments",
        resourceType: "everything_comment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/comments.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get every comment across all accessible projects, newest-first (paginated). — one page.
   *
   * The single-page read of {@link everythingComments}: exactly one request, no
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
   * const first = await client.everything.everythingCommentsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingCommentsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingCommentsPage(options?: EverythingCommentsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<Recording>> {
    return this.requestPage<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingComments",
        resourceType: "everything_comment",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/comments.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/comments.json", params: {} }, requestOptions
    );
  }

  /**
   * Get every file recording across all accessible projects, newest-first (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every EverythingFile across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingFiles();
   * ```
   */
  async everythingFiles(options?: EverythingFilesEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<EverythingFile>> {
    return this.requestPaginated<EverythingFile>(
      {
        service: "Everything",
        operation: "GetEverythingFiles",
        resourceType: "everything_file",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/files.json", {
          ...init,
          params: {
            query: { kind: options?.kind, "people_ids[]": options?.peopleIds, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get every file recording across all accessible projects, newest-first (paginated). — one page.
   *
   * The single-page read of {@link everythingFiles}: exactly one request, no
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
   * const first = await client.everything.everythingFilesPage();
   * if (first.next) {
   *   const second = await client.everything.everythingFilesPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingFilesPage(options?: EverythingFilesPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<EverythingFile>> {
    return this.requestPage<EverythingFile>(
      {
        service: "Everything",
        operation: "GetEverythingFiles",
        resourceType: "everything_file",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/files.json", {
          ...init,
          params: {
            query: { kind: options?.kind, "people_ids[]": options?.peopleIds, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/files.json", params: {} }, requestOptions
    );
  }

  /**
   * Get every inbox forward across all accessible projects, newest-first (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Recording across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingForwards();
   * ```
   */
  async everythingForwards(options?: EverythingForwardsEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<Recording>> {
    return this.requestPaginated<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingForwards",
        resourceType: "everything_forward",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/forwards.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get every inbox forward across all accessible projects, newest-first (paginated). — one page.
   *
   * The single-page read of {@link everythingForwards}: exactly one request, no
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
   * const first = await client.everything.everythingForwardsPage();
   * if (first.next) {
   *   const second = await client.everything.everythingForwardsPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingForwardsPage(options?: EverythingForwardsPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<Recording>> {
    return this.requestPage<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingForwards",
        resourceType: "everything_forward",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/forwards.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/forwards.json", params: {} }, requestOptions
    );
  }

  /**
   * Get every message across all accessible projects, newest-first (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Recording across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingMessages();
   * ```
   */
  async everythingMessages(options?: EverythingMessagesEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<Recording>> {
    return this.requestPaginated<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingMessages",
        resourceType: "everything_message",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/messages.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get every message across all accessible projects, newest-first (paginated). — one page.
   *
   * The single-page read of {@link everythingMessages}: exactly one request, no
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
   * const first = await client.everything.everythingMessagesPage();
   * if (first.next) {
   *   const second = await client.everything.everythingMessagesPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingMessagesPage(options?: EverythingMessagesPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<Recording>> {
    return this.requestPage<Recording>(
      {
        service: "Everything",
        operation: "GetEverythingMessages",
        resourceType: "everything_message",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/messages.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/messages.json", params: {} }, requestOptions
    );
  }

  /**
   * Completed to-dos across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketTodosGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingCompletedTodos();
   * ```
   */
  async everythingCompletedTodos(options?: EverythingCompletedTodosEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketTodosGroup>> {
    return this.requestPaginated<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingCompletedTodos",
        resourceType: "everything_completed_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/completed.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Completed to-dos across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingCompletedTodos}: exactly one request, no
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
   * const first = await client.everything.everythingCompletedTodosPage();
   * if (first.next) {
   *   const second = await client.everything.everythingCompletedTodosPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingCompletedTodosPage(options?: EverythingCompletedTodosPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketTodosGroup>> {
    return this.requestPage<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingCompletedTodos",
        resourceType: "everything_completed_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/completed.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todos/completed.json", params: {} }, requestOptions
    );
  }

  /**
   * Open to-dos with no due date across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketTodosGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingNoDueDateTodos();
   * ```
   */
  async everythingNoDueDateTodos(options?: EverythingNoDueDateTodosEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketTodosGroup>> {
    return this.requestPaginated<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingNoDueDateTodos",
        resourceType: "everything_no_due_date_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/no_due_date.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Open to-dos with no due date across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingNoDueDateTodos}: exactly one request, no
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
   * const first = await client.everything.everythingNoDueDateTodosPage();
   * if (first.next) {
   *   const second = await client.everything.everythingNoDueDateTodosPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingNoDueDateTodosPage(options?: EverythingNoDueDateTodosPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketTodosGroup>> {
    return this.requestPage<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingNoDueDateTodos",
        resourceType: "everything_no_due_date_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/no_due_date.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todos/no_due_date.json", params: {} }, requestOptions
    );
  }

  /**
   * Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketTodosGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingOpenTodos();
   * ```
   */
  async everythingOpenTodos(options?: EverythingOpenTodosEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketTodosGroup>> {
    return this.requestPaginated<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingOpenTodos",
        resourceType: "everything_open_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/open.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Active, incomplete to-dos across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingOpenTodos}: exactly one request, no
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
   * const first = await client.everything.everythingOpenTodosPage();
   * if (first.next) {
   *   const second = await client.everything.everythingOpenTodosPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingOpenTodosPage(options?: EverythingOpenTodosPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketTodosGroup>> {
    return this.requestPage<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingOpenTodos",
        resourceType: "everything_open_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/open.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todos/open.json", params: {} }, requestOptions
    );
  }

  /**
   * Get every overdue to-do across all accessible projects, oldest-due-date-first.
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Array of Todo
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingOverdueTodos();
   * ```
   */
  async everythingOverdueTodos(options?: EverythingOverdueTodosEverythingOptions, requestOptions?: RequestOptions): Promise<Todo[]> {
    const response = await this.request<Todo[]>(
      {
        service: "Everything",
        operation: "GetEverythingOverdueTodos",
        resourceType: "everything_overdue_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/overdue.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due },
          },
        })
      , requestOptions
    );
    return response ?? [];
  }

  /**
   * Open, unassigned to-dos across all accessible projects, grouped by project (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every BucketTodosGroup across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.everything.everythingUnassignedTodos();
   * ```
   */
  async everythingUnassignedTodos(options?: EverythingUnassignedTodosEverythingOptions, requestOptions?: RequestOptions): Promise<ListResult<BucketTodosGroup>> {
    return this.requestPaginated<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingUnassignedTodos",
        resourceType: "everything_unassigned_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/unassigned.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Open, unassigned to-dos across all accessible projects, grouped by project (paginated). — one page.
   *
   * The single-page read of {@link everythingUnassignedTodos}: exactly one request, no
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
   * const first = await client.everything.everythingUnassignedTodosPage();
   * if (first.next) {
   *   const second = await client.everything.everythingUnassignedTodosPage({ continuation: first.next });
   * }
   * ```
   */
  async everythingUnassignedTodosPage(options?: EverythingUnassignedTodosPageEverythingOptions, requestOptions?: RequestOptions): Promise<Page<BucketTodosGroup>> {
    return this.requestPage<BucketTodosGroup>(
      {
        service: "Everything",
        operation: "GetEverythingUnassignedTodos",
        resourceType: "everything_unassigned_todo",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/todos/unassigned.json", {
          ...init,
          params: {
            query: { "assignee_ids[]": options?.assigneeIds, due: options?.due, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/todos/unassigned.json", params: {} }, requestOptions
    );
  }
}