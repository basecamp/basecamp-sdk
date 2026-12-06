package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.CalendarDate

/**
 * RecurrenceSchedule entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class RecurrenceSchedule(
    val frequency: RecurrenceFrequency,
    val hour: Int,
    val minute: Int,
    @SerialName("start_date") val startDate: CalendarDate,
    val days: List<Int>? = null,
    @SerialName("week_instance") val weekInstance: Int? = null,
    @SerialName("week_interval") val weekInterval: Int? = null,
    @SerialName("month_interval") val monthInterval: Int? = null,
    @SerialName("end_date") val endDate: CalendarDate? = null,
    val duration: Int? = null
)
