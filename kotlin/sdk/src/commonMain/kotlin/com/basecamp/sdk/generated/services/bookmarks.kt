package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Bookmarks operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class BookmarksService(client: AccountClient) : BaseService(client) {

    /**
     * List the current user's bookmarks, most recently bookmarked first (paginated).
     * @param options Optional query parameters and pagination control
     */
    suspend fun listMyBookmarks(options: ListMyBookmarksOptions? = null): ListResult<Bookmark> {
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
    suspend fun listMyBookmarksPage(options: ListMyBookmarksPageOptions? = null, continuation: String? = null): Page<Bookmark> {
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
    suspend fun getBookmark(recordingId: Long): BookmarkStatus {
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
    suspend fun createBookmark(recordingId: Long): Bookmark {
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
    suspend fun deleteBookmark(recordingId: Long): Unit {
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
