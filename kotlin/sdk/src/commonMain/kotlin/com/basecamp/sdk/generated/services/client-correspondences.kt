package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The ClientCorrespondences surface as an interface, for injecting a test double.
 *
 * Depend on [ClientCorrespondencesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface ClientCorrespondencesApi {
    /**
     * List all client correspondences in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     */
    suspend fun list(bucketId: Long, options: ListClientCorrespondencesOptions? = null): ListResult<ClientCorrespondence> =
        throw NotImplementedError("ClientCorrespondencesApi.list is not faked: override it in your fake")

    /**
     * Get a single client correspondence by id
     * @param correspondenceId The correspondence ID
     */
    suspend fun get(correspondenceId: Long): ClientCorrespondence =
        throw NotImplementedError("ClientCorrespondencesApi.get is not faked: override it in your fake")
}

/**
 * Service for ClientCorrespondences operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class ClientCorrespondencesService(client: AccountClient) : BaseService(client), ClientCorrespondencesApi {

    /**
     * List all client correspondences in a project
     * @param bucketId The bucket ID
     * @param options Optional query parameters and pagination control
     */
    override suspend fun list(bucketId: Long, options: ListClientCorrespondencesOptions?): ListResult<ClientCorrespondence> {
        val info = OperationInfo(
            service = "ClientCorrespondences",
            operation = "ListClientCorrespondences",
            resourceType = "client_correspondence",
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
            httpGet("/buckets/${bucketId}/client/correspondences.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<ClientCorrespondence>>(body)
        }
    }

    /**
     * Get a single client correspondence by id
     * @param correspondenceId The correspondence ID
     */
    override suspend fun get(correspondenceId: Long): ClientCorrespondence {
        val info = OperationInfo(
            service = "ClientCorrespondences",
            operation = "GetClientCorrespondence",
            resourceType = "client_correspondence",
            isMutation = false,
            projectId = null,
            resourceId = correspondenceId,
        )
        return request(info, {
            httpGet("/client/correspondences/${correspondenceId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<ClientCorrespondence>(body)
        }
    }
}
