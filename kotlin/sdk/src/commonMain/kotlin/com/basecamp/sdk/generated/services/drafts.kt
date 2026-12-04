package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Drafts surface as an interface, for injecting a test double.
 *
 * Depend on [DraftsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface DraftsApi {
    /**
     * List the current user's drafts across their active projects, most recently
     * @param options Optional query parameters and pagination control
     */
    suspend fun listMyDrafts(options: ListMyDraftsOptions? = null): ListResult<Draft> =
        throw NotImplementedError("DraftsApi.listMyDrafts is not faked: override it in your fake")
}

/**
 * Service for Drafts operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class DraftsService(client: AccountClient) : BaseService(client), DraftsApi {

    /**
     * List the current user's drafts across their active projects, most recently
     * @param options Optional query parameters and pagination control
     */
    override suspend fun listMyDrafts(options: ListMyDraftsOptions?): ListResult<Draft> {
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
}
