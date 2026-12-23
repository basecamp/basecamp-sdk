package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The days a person is away, as short display strings (`"Sep 01"`), with no
 * year. They are not ISO 8601 dates, whatever BC3's people docs say: BC3
 * renders them with `l(date, format: :short)`. Show them as they are.
 * `GetOutOfOffice` answers ISO 8601, but only for yourself or someone whose
 * dates you may edit; for anyone else it is a 403.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PersonOutOfOffice(
    /** First day away. */
    @SerialName("start_date") val startDate: String? = null,
    /** Last day away. */
    @SerialName("end_date") val endDate: String? = null,
    /** First day back: the day after `end_date`. */
    @SerialName("back_on_date") val backOnDate: String? = null
)
