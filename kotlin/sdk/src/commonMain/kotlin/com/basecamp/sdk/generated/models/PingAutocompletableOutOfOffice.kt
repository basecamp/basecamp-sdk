package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Out-of-office dates as display strings localized for the viewer, such as
 * `Jan 5`, not ISO dates: bc3 renders them with `l(date, format: :short)`.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PingAutocompletableOutOfOffice(
    @SerialName("start_date") val startDate: String,
    @SerialName("end_date") val endDate: String,
    @SerialName("back_on_date") val backOnDate: String
)
