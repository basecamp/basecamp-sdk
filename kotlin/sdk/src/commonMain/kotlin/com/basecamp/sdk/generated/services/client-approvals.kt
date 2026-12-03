package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for ClientApprovals operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ClientApprovalsService(client: AccountClient) : BaseService(client) {

    /**
     * List all client approvals in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(bucketId: Long, options: ListClientApprovalsOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<ClientApproval> {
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
        return requestPaginated(info, options?.toPaginationOptions(), requestOptions, {
            httpGet("/buckets/${bucketId}/client/approvals.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ClientApproval>>(body)
        }
    }

    /**
     * Get a single client approval by id
     * @param approvalId The approval ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(approvalId: Long, requestOptions: RequestOptions = RequestOptions.Default): ClientApproval {
        val info = OperationInfo(
            service = "ClientApprovals",
            operation = "GetClientApproval",
            resourceType = "client_approval",
            isMutation = false,
            projectId = null,
            resourceId = approvalId,
        )
        return request(info, requestOptions, {
            httpGet("/client/approvals/${approvalId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ClientApproval>(body)
        }
    }
}
