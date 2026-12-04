/**
 * Drafts service for the Basecamp API.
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

/** Draft entity from the Basecamp API. */
export type Draft = components["schemas"]["Draft"];

/**
 * Options for listMyDrafts.
 */
export interface ListMyDraftsDraftOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listMyDraftsPage: those of listMyDrafts without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListMyDraftsPageDraftOptions extends Omit<ListMyDraftsDraftOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Drafts operations.
 */
export class DraftsService extends BaseService {

  /**
   * List the current user's drafts across their active projects, most recently
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Draft across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.drafts.listMyDrafts();
   *
   * // With options
   * const filtered = await client.drafts.listMyDrafts({ page: 1 });
   * ```
   */
  async listMyDrafts(options?: ListMyDraftsDraftOptions, requestOptions?: RequestOptions): Promise<ListResult<Draft>> {
    return this.requestPaginated<Draft>(
      {
        service: "Drafts",
        operation: "ListMyDrafts",
        resourceType: "my_draft",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/drafts.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List the current user's drafts across their active projects, most recently — one page.
   *
   * The single-page read of {@link listMyDrafts}: exactly one request, no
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
   * const first = await client.drafts.listMyDraftsPage();
   * if (first.next) {
   *   const second = await client.drafts.listMyDraftsPage({ continuation: first.next });
   * }
   * ```
   */
  async listMyDraftsPage(options?: ListMyDraftsPageDraftOptions, requestOptions?: RequestOptions): Promise<Page<Draft>> {
    return this.requestPage<Draft>(
      {
        service: "Drafts",
        operation: "ListMyDrafts",
        resourceType: "my_draft",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/drafts.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/my/drafts.json", params: {} }, requestOptions
    );
  }
}