package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetUpcomingSchedule response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetUpcomingScheduleResponseContent(
    /**
     * Non-recurring entries starting in the window, chronological. Always
     * present — `reports/schedules/upcoming/index.json.jbuilder` writes all
     * three keys unconditionally, so an empty window is three empty arrays
     * rather than a missing key.
     */
    @SerialName("schedule_entries") val scheduleEntries: List<UpcomingScheduleEntry>,
    /**
     * Realized occurrences of recurring entries falling in the window. Rendered
     * through the same calendar entry partial as schedule_entries, so the two
     * arrays carry the same shape; an occurrence is distinguished only by its
     * `recurring` flag being true. Always present.
     */
    @SerialName("recurring_schedule_entry_occurrences") val recurringScheduleEntryOccurrences: List<UpcomingScheduleEntry>,
    /** Dated to-dos, cards and steps falling in the window. Always present. */
    val assignables: List<UpcomingAssignable>
)
