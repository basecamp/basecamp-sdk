package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.CalendarDate

/**
 * When out of office is not enabled, `enabled` is `false` and
 * `start_date`, `end_date`, and `back_on_date` are omitted.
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
    /**
     * First working day after the out-of-office window ends.
     * Omitted when out of office is not enabled.
     */
    @SerialName("back_on_date") val backOnDate: CalendarDate? = null
)
