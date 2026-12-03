package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Lineup operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class LineupService(client: AccountClient) : BaseService(client) {

    /**
     * List all lineup markers for the account
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listLineupMarkers(requestOptions: RequestOptions = RequestOptions.Default): List<LineupMarker> {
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
    suspend fun create(body: CreateLineupMarkerBody, requestOptions: RequestOptions = RequestOptions.Default): LineupMarker {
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
    suspend fun update(markerId: Long, body: UpdateLineupMarkerBody, requestOptions: RequestOptions = RequestOptions.Default): LineupMarker {
        val info = OperationInfo(
            service = "Lineup",
            operation = "UpdateLineupMarker",
            resourceType = "lineup_marker",
            isMutation = true,
            projectId = null,
            resourceId = markerId,
        )
        return request(info, requestOptions, {
            httpPut("/lineup/markers/${markerId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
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
    suspend fun delete(markerId: Long, requestOptions: RequestOptions = RequestOptions.Default): Unit {
        val info = OperationInfo(
            service = "Lineup",
            operation = "DeleteLineupMarker",
            resourceType = "lineup_marker",
            isMutation = true,
            projectId = null,
            resourceId = markerId,
        )
        request(info, requestOptions, {
            httpDelete("/lineup/markers/${markerId}", operationName = info.operation)
        }) { Unit }
    }
}
