package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Preferences entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Preferences(
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    /** Returned as a Rails-style name (e.g. "Central Time (US & Canada)"). */
    @SerialName("time_zone_name") val timeZoneName: String? = null,
    @SerialName("first_week_day") val firstWeekDay: String? = null,
    @SerialName("time_format") val timeFormat: String? = null
)
