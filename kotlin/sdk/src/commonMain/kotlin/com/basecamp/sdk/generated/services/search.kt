package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Search surface as an interface, for injecting a test double.
 *
 * Depend on [SearchApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface SearchApi {
    /**
     * Search for content across the account
     * @param q q
     * @param options Optional query parameters and pagination control
     */
    suspend fun search(q: String, options: SearchOptions? = null): ListResult<SearchResult> =
        throw NotImplementedError("SearchApi.search is not faked: override it in your fake")

    /**
     * Get search metadata (available filter options)
     */
    suspend fun metadata(): JsonElement =
        throw NotImplementedError("SearchApi.metadata is not faked: override it in your fake")
}

/**
 * Service for Search operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class SearchService(client: AccountClient) : BaseService(client), SearchApi {

    /**
     * Search for content across the account
     * @param q q
     * @param options Optional query parameters and pagination control
     */
    @Suppress("DEPRECATION")
    override suspend fun search(q: String, options: SearchOptions?): ListResult<SearchResult> {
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
            "page" to options?.page,
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/search.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<SearchResult>>(body)
        }
    }

    /**
     * Get search metadata (available filter options)
     */
    override suspend fun metadata(): JsonElement {
        val info = OperationInfo(
            service = "Search",
            operation = "GetSearchMetadata",
            resourceType = "search_metadata",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, {
            httpGet("/searches/metadata.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<JsonElement>(body)
        }
    }
}
