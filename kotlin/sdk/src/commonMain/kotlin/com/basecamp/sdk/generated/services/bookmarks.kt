package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Bookmarks surface as an interface, for injecting a test double.
 *
 * Depend on [BookmarksApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface BookmarksApi {
    /**
     * List the current user's bookmarks, most recently bookmarked first (paginated).
     * @param options Optional query parameters and pagination control
     */
    suspend fun listMyBookmarks(options: ListMyBookmarksOptions? = null): ListResult<Bookmark> =
        throw NotImplementedError("BookmarksApi.listMyBookmarks is not faked: override it in your fake")

    /**
     * List the current user's bookmarks, most recently bookmarked first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyBookmarks] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    suspend fun listMyBookmarksPage(options: ListMyBookmarksPageOptions? = null, continuation: String? = null): Page<Bookmark> =
        throw NotImplementedError("BookmarksApi.listMyBookmarksPage is not faked: override it in your fake")

    /**
     * Report whether the current user has bookmarked the recording.
     * @param recordingId The recording ID
     */
    suspend fun getBookmark(recordingId: Long): BookmarkStatus =
        throw NotImplementedError("BookmarksApi.getBookmark is not faked: override it in your fake")

    /**
     * Bookmark a recording for the current user.
     * @param recordingId The recording ID
     */
    suspend fun createBookmark(recordingId: Long): Bookmark =
        throw NotImplementedError("BookmarksApi.createBookmark is not faked: override it in your fake")

    /**
     * Remove the current user's bookmark from a recording.
     * @param recordingId The recording ID
     */
    suspend fun deleteBookmark(recordingId: Long): Unit =
        throw NotImplementedError("BookmarksApi.deleteBookmark is not faked: override it in your fake")
}

/**
 * Service for Bookmarks operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class BookmarksService(client: AccountClient) : BaseService(client), BookmarksApi {

    /**
     * List the current user's bookmarks, most recently bookmarked first (paginated).
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listMyBookmarks(options: ListMyBookmarksOptions?): ListResult<Bookmark> {
        val info = OperationInfo(
            service = "Bookmarks",
            operation = "ListMyBookmarks",
            resourceType = "bookmark",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/my/bookmarks.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Bookmark>>(body)
        }
    }

    /**
     * List the current user's bookmarks, most recently bookmarked first (paginated). — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyBookmarks] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     */
    override suspend fun listMyBookmarksPage(options: ListMyBookmarksPageOptions?, continuation: String?): Page<Bookmark> {
        val info = OperationInfo(
            service = "Bookmarks",
            operation = "ListMyBookmarks",
            resourceType = "bookmark",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/my/bookmarks.json", {
            httpGet("/my/bookmarks.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Bookmark>>(body)
        }
    }

    /**
     * Report whether the current user has bookmarked the recording.
     * @param recordingId The recording ID
     */
    override suspend fun getBookmark(recordingId: Long): BookmarkStatus {
        val info = OperationInfo(
            service = "Bookmarks",
            operation = "GetBookmark",
            resourceType = "bookmark",
            isMutation = false,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, {
            httpGet("/recordings/${recordingId}/bookmark.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<BookmarkStatus>(body)
        }
    }

    /**
     * Bookmark a recording for the current user.
     * @param recordingId The recording ID
     */
    override suspend fun createBookmark(recordingId: Long): Bookmark {
        val info = OperationInfo(
            service = "Bookmarks",
            operation = "CreateBookmark",
            resourceType = "bookmark",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        return request(info, {
            httpPost("/recordings/${recordingId}/bookmark.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Bookmark>(body)
        }
    }

    /**
     * Remove the current user's bookmark from a recording.
     * @param recordingId The recording ID
     */
    override suspend fun deleteBookmark(recordingId: Long): Unit {
        val info = OperationInfo(
            service = "Bookmarks",
            operation = "DeleteBookmark",
            resourceType = "bookmark",
            isMutation = true,
            projectId = null,
            resourceId = recordingId,
        )
        request(info, {
            httpDelete("/recordings/${recordingId}/bookmark.json", operationName = info.operation)
        }) { Unit }
    }
}
