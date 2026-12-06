/**
 * Bookmarks service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import type { BookmarkLink } from "../links.js";

// =============================================================================
// Types
// =============================================================================

/** Bookmark entity from the Basecamp API. */
export type Bookmark = components["schemas"]["Bookmark"];
/** BookmarkStatus entity from the Basecamp API. */
export type BookmarkStatus = components["schemas"]["BookmarkStatus"];

/**
 * Options for listMyBookmarks.
 */
export interface ListMyBookmarksBookmarkOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listMyBookmarksPage: those of listMyBookmarks without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListMyBookmarksPageBookmarkOptions extends Omit<ListMyBookmarksBookmarkOptions, "maxItems">, PageReadOptions {}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Bookmarks operations.
 */
export class BookmarksService extends BaseService {

  /**
   * List the current user's bookmarks, most recently bookmarked first (paginated).
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Bookmark across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.bookmarks.listMyBookmarks();
   *
   * // With options
   * const filtered = await client.bookmarks.listMyBookmarks({ page: 1 });
   * ```
   */
  async listMyBookmarks(options?: ListMyBookmarksBookmarkOptions, requestOptions?: RequestOptions): Promise<ListResult<Bookmark>> {
    return this.requestPaginated<Bookmark>(
      {
        service: "Bookmarks",
        operation: "ListMyBookmarks",
        resourceType: "bookmark",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/bookmarks.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List the current user's bookmarks, most recently bookmarked first (paginated). — one page.
   *
   * The single-page read of {@link listMyBookmarks}: exactly one request, no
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
   * const first = await client.bookmarks.listMyBookmarksPage();
   * if (first.next) {
   *   const second = await client.bookmarks.listMyBookmarksPage({ continuation: first.next });
   * }
   * ```
   */
  async listMyBookmarksPage(options?: ListMyBookmarksPageBookmarkOptions, requestOptions?: RequestOptions): Promise<Page<Bookmark>> {
    return this.requestPage<Bookmark>(
      {
        service: "Bookmarks",
        operation: "ListMyBookmarks",
        resourceType: "bookmark",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/bookmarks.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/my/bookmarks.json", params: {} }, requestOptions
    );
  }

  /**
   * Bookmark a readable (a recording or a project) for the current user, by
   * @param readableSgid - The readable's signed global id (`readable_sgid`).
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.bookmarks.bookmarkReadable("example");
   * ```
   */
  async bookmarkReadable(readableSgid: string, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Bookmarks",
        operation: "BookmarkReadable",
        resourceType: "resource",
        isMutation: true,
      },
      (init) =>
        this.client.PUT("/my/bookmarks/{readableSgid}.json", {
          ...init,
          params: {
            path: { readableSgid },
          },
        })
      , requestOptions
    );
  }

  /**
   * Bookmark a readable (a recording or a project) for the current user, by
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Bookmark link.
   * @param link - A BookmarkLink read from a model, or rebuilt with `bookmarkLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Bookmark link of this client's origin and account
   */
  async bookmarkReadableByLink(link: BookmarkLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "Bookmark", "my/bookmarks/*");
    const info = {
      service: "Bookmarks",
      operation: "BookmarkReadable",
      resourceType: "resource",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("PUT", info, url, init),
      requestOptions,
    );
  }

  /**
   * Report whether the current user has bookmarked the recording.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The BookmarkStatus
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.bookmarks.getBookmark(123);
   * ```
   */
  async getBookmark(recordingId: number, requestOptions?: RequestOptions): Promise<BookmarkStatus> {
    const response = await this.request<BookmarkStatus>(
      {
        service: "Bookmarks",
        operation: "GetBookmark",
        resourceType: "bookmark",
        isMutation: false,
        resourceId: recordingId,
      },
      (init) =>
        this.client.GET("/recordings/{recordingId}/bookmark.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Report whether the current user has bookmarked the recording.
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Bookmark link.
   * @param link - A BookmarkLink read from a model, or rebuilt with `bookmarkLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns What {@link getBookmark} returns
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Bookmark link of this client's origin and account
   */
  async getBookmarkByLink(link: BookmarkLink, requestOptions?: RequestOptions): Promise<BookmarkStatus> {
    const url = this.resolveLink(link, "Bookmark", "my/bookmarks/*");
    const info = {
      service: "Bookmarks",
      operation: "GetBookmark",
      resourceType: "bookmark",
      isMutation: false,
    };
    const response = await this.request<BookmarkStatus>(
      info,
      (init) => this.sendLink<BookmarkStatus>("GET", info, url, init),
      requestOptions,
    );
    return response;
  }

  /**
   * Bookmark a recording for the current user.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Bookmark
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.bookmarks.createBookmark(123);
   * ```
   */
  async createBookmark(recordingId: number, requestOptions?: RequestOptions): Promise<Bookmark> {
    const response = await this.request<Bookmark>(
      {
        service: "Bookmarks",
        operation: "CreateBookmark",
        resourceType: "bookmark",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.POST("/recordings/{recordingId}/bookmark.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Remove the current user's bookmark from a recording.
   * @param recordingId - The recording ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.bookmarks.deleteBookmark(123);
   * ```
   */
  async deleteBookmark(recordingId: number, requestOptions?: RequestOptions): Promise<void> {
    await this.request(
      {
        service: "Bookmarks",
        operation: "DeleteBookmark",
        resourceType: "bookmark",
        isMutation: true,
        resourceId: recordingId,
      },
      (init) =>
        this.client.DELETE("/recordings/{recordingId}/bookmark.json", {
          ...init,
          params: {
            path: { recordingId },
          },
        })
      , requestOptions
    );
  }

  /**
   * Remove the current user's bookmark from a recording.
   *
   * Acts through a server-provided link instead of ids (SPEC section 24): the
   * request goes to the link as given, after it is checked against this
   * client's origin and account and the path of a Bookmark link.
   * @param link - A BookmarkLink read from a model, or rebuilt with `bookmarkLink(url)`
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} With code "usage", before any request, if the link is not a Bookmark link of this client's origin and account
   */
  async deleteBookmarkByLink(link: BookmarkLink, requestOptions?: RequestOptions): Promise<void> {
    const url = this.resolveLink(link, "Bookmark", "my/bookmarks/*");
    const info = {
      service: "Bookmarks",
      operation: "DeleteBookmark",
      resourceType: "bookmark",
      isMutation: true,
    };
    await this.request<void>(
      info,
      (init) => this.sendLink<void>("DELETE", info, url, init),
      requestOptions,
    );
  }
}