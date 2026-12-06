package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.CalendarDate

/**
 * OutOfOffice entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class OutOfOffice(
    val person: OutOfOfficePerson? = null,
    val enabled: Boolean? = null,
    val ongoing: Boolean? = null,
    @SerialName("start_date") val startDate: CalendarDate? = null,
    @SerialName("end_date") val endDate: CalendarDate? = null,
    @SerialName("back_on_date") val backOnDate: CalendarDate? = null
)
