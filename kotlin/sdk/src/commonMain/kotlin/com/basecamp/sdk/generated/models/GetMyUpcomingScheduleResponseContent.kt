package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Identical to GetUpcomingScheduleOutput, member for member.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetMyUpcomingScheduleResponseContent(
    /**
     * One-time entries the current user takes part in that overlap the window,
     * chronological: one that started before the window and is still running is
     * included. Always present.
     */
    @SerialName("schedule_entries") val scheduleEntries: List<UpcomingScheduleEntry>,
    /** Occurrences of recurring entries that overlap the window. Always present. */
    @SerialName("recurring_schedule_entry_occurrences") val recurringScheduleEntryOccurrences: List<UpcomingScheduleEntry>,
    /**
     * To-dos, cards and steps assigned to the current user whose span, from
     * their start date when they have one to their due date, overlaps the
     * window. Always present.
     */
    val assignables: List<UpcomingAssignable>
)
