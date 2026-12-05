/**
 * Search service for the Basecamp API.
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
 * Options for search.
 */
export interface SearchSearchOptions extends PaginationOptions {
  /** Recording types to include. Use `key` values from the metadata
endpoint's `recording_search_types`. Available since Basecamp 5. */
  typeNames?: string[];
  /** Project IDs to filter by. Available since Basecamp 5. */
  bucketIds?: number[];
  /** Creator person IDs to filter by. Available since Basecamp 5. */
  creatorIds?: number[];
  /** Filter attachments by type. Use `key` values from the metadata
endpoint's `file_search_types`. */
  fileType?: string;
  /** Set to true to exclude chat results. */
  excludeChat?: boolean;
  /** Filter by since */
  since?: "last_7_days" | "last_30_days" | "last_90_days" | "last_12_months" | "custom" | "forever";
  /** With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC,
included in full). The `since` presets match when a recording was last
updated; `custom` matches when it was created, between `from` and
`to`. If `from` or `to` is missing or unreadable, the search covers
all time (BC3 #14236). */
  from?: string;
  /** With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC,
included in full). Reversed dates are swapped, and dates after today
are treated as today. */
  to?: string;
  /** Filter by sort */
  sort?: "best_match" | "recency";
  /**
   * Deprecated: prefer type_names[].
   * @deprecated prefer type_names[].
   */
  type?: string;
  /**
   * Deprecated: prefer bucket_ids[].
   * @deprecated prefer bucket_ids[].
   */
  bucketId?: number;
  /**
   * Deprecated: prefer creator_ids[].
   * @deprecated prefer creator_ids[].
   */
  creatorId?: number;
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for searchPage: those of search without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface SearchPageSearchOptions extends Omit<SearchSearchOptions, "maxItems">, PageReadOptions {
  /** Required unless a continuation is given: it carries the query. */
  q?: string;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Search operations.
 */
export class SearchService extends BaseService {

  /**
   * Search for content across the account
   * @param q - q
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.search.search("q");
   * ```
   */
  async search(q: string, options?: SearchSearchOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["SearchResult"]>> {
    return this.requestPaginated<components["schemas"]["SearchResult"]>(
      {
        service: "Search",
        operation: "Search",
        resourceType: "resource",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/search.json", {
          ...init,
          params: {
            query: { q: q, "type_names[]": options?.typeNames, "bucket_ids[]": options?.bucketIds, "creator_ids[]": options?.creatorIds, "file_type": options?.fileType, "exclude_chat": options?.excludeChat, since: options?.since, from: options?.from, to: options?.to, sort: options?.sort, type: options?.type, "bucket_id": options?.bucketId, "creator_id": options?.creatorId, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Search for content across the account — one page.
   *
   * The single-page read of {@link search}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   *   (`q` is required unless a continuation is given: it carries the query)
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build, or for no continuation and a missing required query option
   *
   * @example
   * ```ts
   * const first = await client.search.searchPage({ q: "q" });
   * if (first.next) {
   *   const second = await client.search.searchPage({ continuation: first.next });
   * }
   * ```
   */
  async searchPage(options?: SearchPageSearchOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["SearchResult"]>> {
    const q = this.requireUnlessContinuation(options?.continuation, "q", options?.q);
    return this.requestPage<components["schemas"]["SearchResult"]>(
      {
        service: "Search",
        operation: "Search",
        resourceType: "resource",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/search.json", {
          ...init,
          params: {
            query: { q: q, "type_names[]": options?.typeNames, "bucket_ids[]": options?.bucketIds, "creator_ids[]": options?.creatorIds, "file_type": options?.fileType, "exclude_chat": options?.excludeChat, since: options?.since, from: options?.from, to: options?.to, sort: options?.sort, type: options?.type, "bucket_id": options?.bucketId, "creator_id": options?.creatorId, page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/search.json", params: {} }, requestOptions
    );
  }

  /**
   * Get search metadata (available filter options)
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The search_metadata
   *
   * @example
   * ```ts
   * const result = await client.search.metadata();
   * ```
   */
  async metadata(requestOptions?: RequestOptions): Promise<components["schemas"]["GetSearchMetadataResponseContent"]> {
    const response = await this.request<components["schemas"]["GetSearchMetadataResponseContent"]>(
      {
        service: "Search",
        operation: "GetSearchMetadata",
        resourceType: "search_metadata",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/searches/metadata.json", {
          ...init,
        })
      , requestOptions
    );
    return response;
  }
}