package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * Service for Calendars operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class CalendarsService(client: AccountClient) : BaseService(client) {

    /**
     * Get a calendar by its bucket id. A Calendar is a top-level BC5 bucketable
     * @param calendarId The calendar ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getCalendar(calendarId: Long, requestOptions: RequestOptions = RequestOptions.Default): Calendar {
        val info = OperationInfo(
            service = "Calendars",
            operation = "GetCalendar",
            resourceType = "calendar",
            isMutation = false,
            projectId = null,
            resourceId = calendarId,
        )
        return request(info, requestOptions, {
            httpGet("/calendars/${calendarId}", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Calendar>(body)
        }
    }

    /**
     * Update a calendar's display color. An unknown color returns 422 with a JSON
     * @param calendarId The calendar ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateCalendar(calendarId: Long, body: UpdateCalendarBody, requestOptions: RequestOptions = RequestOptions.Default): Calendar {
        val info = OperationInfo(
            service = "Calendars",
            operation = "UpdateCalendar",
            resourceType = "calendar",
            isMutation = true,
            projectId = null,
            resourceId = calendarId,
        )
        return request(info, requestOptions, {
            httpPut("/calendars/${calendarId}", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("calendar", body.calendar)
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Calendar>(body)
        }
    }
}
