package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The CloudFiles surface as an interface, for injecting a test double.
 *
 * Depend on [CloudFilesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface CloudFilesApi {
    /**
     * Create a new cloud file in a vault.
     * @param bucketId The bucket ID
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createCloudFile(bucketId: Long, vaultId: Long, body: CreateCloudFileBody, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("CloudFilesApi.createCloudFile is not faked: override it in your fake")

    /**
     * Get a single cloud file by id
     * @param cloudFileId The cloud file ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun cloudFile(cloudFileId: Long, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("CloudFilesApi.cloudFile is not faked: override it in your fake")

    /**
     * Replace a cloud file with a new complete representation.
     * @param cloudFileId The cloud file ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateCloudFile(cloudFileId: Long, body: UpdateCloudFileBody, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("CloudFilesApi.updateCloudFile is not faked: override it in your fake")
}

/**
 * Service for CloudFiles operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class CloudFilesService(client: AccountClient) : BaseService(client), CloudFilesApi {

    /**
     * Create a new cloud file in a vault.
     * @param bucketId The bucket ID
     * @param vaultId The vault ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createCloudFile(bucketId: Long, vaultId: Long, body: CreateCloudFileBody, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "CloudFiles",
            operation = "CreateCloudFile",
            resourceType = "cloud_file",
            isMutation = true,
            projectId = bucketId,
            resourceId = vaultId,
        )
        return request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/vaults/${vaultId}/cloud_files.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("url", kotlinx.serialization.json.JsonPrimitive(body.url))
                put("service", kotlinx.serialization.json.JsonPrimitive(body.service))
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Get a single cloud file by id
     * @param cloudFileId The cloud file ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun cloudFile(cloudFileId: Long, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "CloudFiles",
            operation = "GetCloudFile",
            resourceType = "cloud_file",
            isMutation = false,
            projectId = null,
            resourceId = cloudFileId,
        )
        return request(info, requestOptions, {
            httpGet("/cloud_files/${cloudFileId}.json", operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Replace a cloud file with a new complete representation.
     * @param cloudFileId The cloud file ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateCloudFile(cloudFileId: Long, body: UpdateCloudFileBody, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "CloudFiles",
            operation = "UpdateCloudFile",
            resourceType = "cloud_file",
            isMutation = true,
            projectId = null,
            resourceId = cloudFileId,
        )
        return request(info, requestOptions, {
            httpPut("/cloud_files/${cloudFileId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("url", kotlinx.serialization.json.JsonPrimitive(body.url))
                put("service", kotlinx.serialization.json.JsonPrimitive(body.service))
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.description?.let { put("description", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscriptions?.let { put("subscriptions", kotlinx.serialization.json.JsonArray(it.map { kotlinx.serialization.json.JsonPrimitive(it) })) }
            }), operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }
}
