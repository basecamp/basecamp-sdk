package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Drafts operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class DraftsService(client: AccountClient) : BaseService(client) {

    /**
     * List the current user's drafts across their active projects, most recently
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listMyDrafts(options: ListMyDraftsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Draft> {
        val info = OperationInfo(
            service = "Drafts",
            operation = "ListMyDrafts",
            resourceType = "my_draft",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/my/drafts.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Draft>>(body)
        }
    }

    /**
     * List the current user's drafts across their active projects, most recently — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listMyDrafts] walks every page instead.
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
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listMyDraftsPage(options: ListMyDraftsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Draft> {
        val info = OperationInfo(
            service = "Drafts",
            operation = "ListMyDrafts",
            resourceType = "my_draft",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/my/drafts.json", requestOptions, {
            httpGet("/my/drafts.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Draft>>(body)
        }
    }
}
