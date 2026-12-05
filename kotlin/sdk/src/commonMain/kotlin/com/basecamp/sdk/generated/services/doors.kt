package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Doors surface as an interface, for injecting a test double.
 *
 * Depend on [DoorsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface DoorsApi {
    /**
     * List the active external links in a project
     * @param bucketId The bucket ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun list(bucketId: Long, requestOptions: RequestOptions = RequestOptions.Default): List<Door> =
        throw NotImplementedError("DoorsApi.list is not faked: override it in your fake")

    /**
     * Create an external link in a project
     * @param bucketId The bucket ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(bucketId: Long, body: CreateDoorBody, requestOptions: RequestOptions = RequestOptions.Default): Door =
        throw NotImplementedError("DoorsApi.create is not faked: override it in your fake")

    /**
     * Get an external link by id
     * @param doorId The door ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun get(doorId: Long, requestOptions: RequestOptions = RequestOptions.Default): Door =
        throw NotImplementedError("DoorsApi.get is not faked: override it in your fake")

    /**
     * Update an external link
     * @param doorId The door ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(doorId: Long, body: UpdateDoorBody, requestOptions: RequestOptions = RequestOptions.Default): Door =
        throw NotImplementedError("DoorsApi.update is not faked: override it in your fake")

    /**
     * Delete an external link
     * @param doorId The door ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun delete(doorId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("DoorsApi.delete is not faked: override it in your fake")
}

/**
 * Service for Doors operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class DoorsService(client: AccountClient) : BaseService(client), DoorsApi {

    /**
     * List the active external links in a project
     * @param bucketId The bucket ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun list(bucketId: Long, requestOptions: RequestOptions): List<Door> {
        val info = OperationInfo(
            service = "Doors",
            operation = "ListDoors",
            resourceType = "door",
            isMutation = false,
            projectId = bucketId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/buckets/${bucketId}/dock/doors.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Door>>(body)
        }
    }

    /**
     * Create an external link in a project
     * @param bucketId The bucket ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(bucketId: Long, body: CreateDoorBody, requestOptions: RequestOptions): Door {
        val info = OperationInfo(
            service = "Doors",
            operation = "CreateDoor",
            resourceType = "door",
            isMutation = true,
            projectId = bucketId,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/dock/doors.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("door", body.door)
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Door>(body)
        }
    }

    /**
     * Get an external link by id
     * @param doorId The door ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun get(doorId: Long, requestOptions: RequestOptions): Door {
        val info = OperationInfo(
            service = "Doors",
            operation = "GetDoor",
            resourceType = "door",
            isMutation = false,
            projectId = null,
            resourceId = doorId,
        )
        return request(info, requestOptions, {
            httpGet("/dock/doors/${doorId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Door>(body)
        }
    }

    /**
     * Update an external link
     * @param doorId The door ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(doorId: Long, body: UpdateDoorBody, requestOptions: RequestOptions): Door {
        val info = OperationInfo(
            service = "Doors",
            operation = "UpdateDoor",
            resourceType = "door",
            isMutation = true,
            projectId = null,
            resourceId = doorId,
        )
        return request(info, requestOptions, {
            httpPut("/dock/doors/${doorId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.door?.let { put("door", it) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Door>(body)
        }
    }

    /**
     * Delete an external link
     * @param doorId The door ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun delete(doorId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Doors",
            operation = "DeleteDoor",
            resourceType = "door",
            isMutation = true,
            projectId = null,
            resourceId = doorId,
        )
        request(info, requestOptions, {
            httpDelete("/dock/doors/${doorId}.json", operationName = info.operation)
        }) { Unit }
    }
}
