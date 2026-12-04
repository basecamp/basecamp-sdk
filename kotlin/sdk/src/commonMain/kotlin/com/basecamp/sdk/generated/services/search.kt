package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Search operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class SearchService(client: AccountClient) : BaseService(client) {

    /**
     * Search for content across the account
     * @param q q
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    @Suppress("DEPRECATION")
    suspend fun search(q: String, options: SearchOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<SearchResult> {
        val info = OperationInfo(
            service = "Search",
            operation = "Search",
            resourceType = "resource",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "q" to q,
            "type_names[]" to options?.typeNames,
            "bucket_ids[]" to options?.bucketIds,
            "creator_ids[]" to options?.creatorIds,
            "file_type" to options?.fileType,
            "exclude_chat" to options?.excludeChat,
            "since" to options?.since,
            "sort" to options?.sort,
            "type" to options?.type,
            "bucket_id" to options?.bucketId,
            "creator_id" to options?.creatorId,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/search.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<SearchResult>>(body)
        }
    }

    /**
     * Search for content across the account — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [search] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param q q. Required unless a
     *   [continuation] is given: it carries the query. Missing with none, a [BasecampException.Usage].
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    @Suppress("DEPRECATION")
    suspend fun searchPage(q: String? = null, options: SearchPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<SearchResult> {
        requireUnlessContinuation(continuation, "q", q)
        val info = OperationInfo(
            service = "Search",
            operation = "Search",
            resourceType = "resource",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "q" to q,
            "type_names[]" to options?.typeNames,
            "bucket_ids[]" to options?.bucketIds,
            "creator_ids[]" to options?.creatorIds,
            "file_type" to options?.fileType,
            "exclude_chat" to options?.excludeChat,
            "since" to options?.since,
            "sort" to options?.sort,
            "type" to options?.type,
            "bucket_id" to options?.bucketId,
            "creator_id" to options?.creatorId,
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/search.json", requestOptions, {
            httpGet("/search.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<SearchResult>>(body)
        }
    }

    /**
     * Get search metadata (available filter options)
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun metadata(requestOptions: RequestOptions = RequestOptions.Default): JsonElement {
        val info = OperationInfo(
            service = "Search",
            operation = "GetSearchMetadata",
            resourceType = "search_metadata",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/searches/metadata.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }
}
