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
     */
    suspend fun listMyDrafts(options: ListMyDraftsOptions? = null): ListResult<Draft> {
        val info = OperationInfo(
            service = "Drafts",
            operation = "ListMyDrafts",
            resourceType = "my_draft",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page,
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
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
     * @param options Optional query parameters for the first page; ignored when [continuation] is given
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin.
     */
    suspend fun listMyDraftsPage(options: ListMyDraftsPageOptions? = null, continuation: String? = null): Page<Draft> {
        val info = OperationInfo(
            service = "Drafts",
            operation = "ListMyDrafts",
            resourceType = "my_draft",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page,
        )
        return requestPage(info, continuation, {
            httpGet("/my/drafts.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Draft>>(body)
        }
    }
}
