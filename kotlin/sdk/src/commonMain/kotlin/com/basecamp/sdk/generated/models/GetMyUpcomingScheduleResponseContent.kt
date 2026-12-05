package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * GetMyUpcomingScheduleResponseContent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetMyUpcomingScheduleResponseContent(
    @SerialName("schedule_entries") val scheduleEntries: List<UpcomingScheduleEntry>,
    @SerialName("recurring_schedule_entry_occurrences") val recurringScheduleEntryOccurrences: List<UpcomingScheduleEntry>,
    val assignables: List<UpcomingAssignable>
)
