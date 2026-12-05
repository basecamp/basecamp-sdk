package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Wormholes surface as an interface, for injecting a test double.
 *
 * Depend on [WormholesApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface WormholesApi {
    /**
     * Point a card table's wormhole, its shortcut for sending cards to another card table, at a different destination column
     * @param bucketId The bucket ID
     * @param wormholeId The wormhole ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(bucketId: Long, wormholeId: Long, body: UpdateWormholeBody, requestOptions: RequestOptions = RequestOptions.Default): Wormhole =
        throw NotImplementedError("WormholesApi.update is not faked: override it in your fake")

    /**
     * Permanently delete a card table's wormhole, the shortcut that sends cards to another card table.
     * @param bucketId The bucket ID
     * @param wormholeId The wormhole ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun delete(bucketId: Long, wormholeId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("WormholesApi.delete is not faked: override it in your fake")

    /**
     * Add a wormhole to a card table: a standing shortcut that sends cards to a column on another card table, usually in another project.
     * @param bucketId The bucket ID
     * @param cardTableId The card table ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(bucketId: Long, cardTableId: Long, body: CreateWormholeBody, requestOptions: RequestOptions = RequestOptions.Default): Wormhole =
        throw NotImplementedError("WormholesApi.create is not faked: override it in your fake")
}

/**
 * Service for Wormholes operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class WormholesService(client: AccountClient) : BaseService(client), WormholesApi {

    /**
     * Point a card table's wormhole, its shortcut for sending cards to another card table, at a different destination column
     * @param bucketId The bucket ID
     * @param wormholeId The wormhole ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(bucketId: Long, wormholeId: Long, body: UpdateWormholeBody, requestOptions: RequestOptions): Wormhole {
        val info = OperationInfo(
            service = "Wormholes",
            operation = "UpdateWormhole",
            resourceType = "wormhole",
            isMutation = true,
            projectId = bucketId,
            resourceId = wormholeId,
        )
        return request(info, requestOptions, {
            httpPut("/buckets/${bucketId}/card_tables/wormholes/${wormholeId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("destination_recording_id", kotlinx.serialization.json.JsonPrimitive(body.destinationRecordingId))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Wormhole>(body)
        }
    }

    /**
     * Permanently delete a card table's wormhole, the shortcut that sends cards to another card table.
     * @param bucketId The bucket ID
     * @param wormholeId The wormhole ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun delete(bucketId: Long, wormholeId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Wormholes",
            operation = "DeleteWormhole",
            resourceType = "wormhole",
            isMutation = true,
            projectId = bucketId,
            resourceId = wormholeId,
        )
        request(info, requestOptions, {
            httpDelete("/buckets/${bucketId}/card_tables/wormholes/${wormholeId}.json", operationName = info.operation)
        }) { Unit }
    }

    /**
     * Add a wormhole to a card table: a standing shortcut that sends cards to a column on another card table, usually in another project.
     * @param bucketId The bucket ID
     * @param cardTableId The card table ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(bucketId: Long, cardTableId: Long, body: CreateWormholeBody, requestOptions: RequestOptions): Wormhole {
        val info = OperationInfo(
            service = "Wormholes",
            operation = "CreateWormhole",
            resourceType = "wormhole",
            isMutation = true,
            projectId = bucketId,
            resourceId = cardTableId,
        )
        return request(info, requestOptions, {
            httpPost("/buckets/${bucketId}/card_tables/${cardTableId}/wormholes.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("destination_recording_id", kotlinx.serialization.json.JsonPrimitive(body.destinationRecordingId))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Wormhole>(body)
        }
    }
}
