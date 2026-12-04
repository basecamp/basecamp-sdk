package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The ClientApprovals surface as an interface, for injecting a test double.
 *
 * Depend on [ClientApprovalsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ClientApprovalsApi {
    /**
     * List all client approvals in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(bucketId: Long, options: ListClientApprovalsOptions? = null): ListResult<ClientApproval> =
        throw NotImplementedError("ClientApprovalsApi.list is not faked: override it in your fake")

    /**
     * Get a single client approval by id
     * @param approvalId The approval ID
     */
    suspend fun get(approvalId: Long): ClientApproval =
        throw NotImplementedError("ClientApprovalsApi.get is not faked: override it in your fake")
}

/**
 * Service for ClientApprovals operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ClientApprovalsService(client: AccountClient) : BaseService(client), ClientApprovalsApi {

    /**
     * List all client approvals in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(bucketId: Long, options: ListClientApprovalsOptions?): ListResult<ClientApproval> {
        val info = OperationInfo(
            service = "ClientApprovals",
            operation = "ListClientApprovals",
            resourceType = "client_approval",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        val qs = buildQueryString(
            "sort" to options?.sort,
            "direction" to options?.direction,
            "page" to options?.page,
        )
        return requestPaginated(info, options?.toPaginationOptions(), {
            httpGet("/buckets/${bucketId}/client/approvals.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ClientApproval>>(body)
        }
    }

    /**
     * Get a single client approval by id
     * @param approvalId The approval ID
     */
    override suspend fun get(approvalId: Long): ClientApproval {
        val info = OperationInfo(
            service = "ClientApprovals",
            operation = "GetClientApproval",
            resourceType = "client_approval",
            isMutation = false,
            projectId = null,
            resourceId = approvalId,
        )
        return request(info, {
            httpGet("/client/approvals/${approvalId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ClientApproval>(body)
        }
    }
}
