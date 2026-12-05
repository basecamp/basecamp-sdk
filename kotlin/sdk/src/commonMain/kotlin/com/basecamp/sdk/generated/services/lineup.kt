package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Lineup surface as an interface, for injecting a test double.
 *
 * Depend on [LineupApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface LineupApi {
    /**
     * List all lineup markers for the account
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listLineupMarkers(requestOptions: RequestOptions = RequestOptions.Default): List<LineupMarker> =
        throw NotImplementedError("LineupApi.listLineupMarkers is not faked: override it in your fake")

    /**
     * Create a new lineup marker. Returns the created marker.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun create(body: CreateLineupMarkerBody, requestOptions: RequestOptions = RequestOptions.Default): LineupMarker =
        throw NotImplementedError("LineupApi.create is not faked: override it in your fake")

    /**
     * Update an existing lineup marker. Returns the updated marker.
     * @param markerId The marker ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun update(markerId: Long, body: UpdateLineupMarkerBody, requestOptions: RequestOptions = RequestOptions.Default): LineupMarker =
        throw NotImplementedError("LineupApi.update is not faked: override it in your fake")

    /**
     * Delete a lineup marker
     * @param markerId The marker ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun delete(markerId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("LineupApi.delete is not faked: override it in your fake")
}

/**
 * Service for Lineup operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class LineupService(client: AccountClient) : BaseService(client), LineupApi {

    /**
     * List all lineup markers for the account
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listLineupMarkers(requestOptions: RequestOptions): List<LineupMarker> {
        val info = OperationInfo(
            service = "Lineup",
            operation = "ListLineupMarkers",
            resourceType = "lineup_marker",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpGet("/lineup/markers.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<LineupMarker>>(body)
        }
    }

    /**
     * Create a new lineup marker. Returns the created marker.
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun create(body: CreateLineupMarkerBody, requestOptions: RequestOptions): LineupMarker {
        val info = OperationInfo(
            service = "Lineup",
            operation = "CreateLineupMarker",
            resourceType = "lineup_marker",
            isMutation = true,
            projectId = null,
            resourceId = null,
        )
        return request(info, requestOptions, {
            httpPost("/lineup/markers.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("name", kotlinx.serialization.json.JsonPrimitive(body.name))
                put("date", kotlinx.serialization.json.JsonPrimitive(body.date))
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<LineupMarker>(body)
        }
    }

    /**
     * Update an existing lineup marker. Returns the updated marker.
     * @param markerId The marker ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun update(markerId: Long, body: UpdateLineupMarkerBody, requestOptions: RequestOptions): LineupMarker {
        val info = OperationInfo(
            service = "Lineup",
            operation = "UpdateLineupMarker",
            resourceType = "lineup_marker",
            isMutation = true,
            projectId = null,
            resourceId = markerId,
        )
        return request(info, requestOptions, {
            httpPut("/lineup/markers/${markerId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.name?.let { put("name", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.date?.let { put("date", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<LineupMarker>(body)
        }
    }

    /**
     * Delete a lineup marker
     * @param markerId The marker ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun delete(markerId: Long, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Lineup",
            operation = "DeleteLineupMarker",
            resourceType = "lineup_marker",
            isMutation = true,
            projectId = null,
            resourceId = markerId,
        )
        request(info, requestOptions, {
            httpDelete("/lineup/markers/${markerId}.json", operationName = info.operation)
        }) { Unit }
    }
}
