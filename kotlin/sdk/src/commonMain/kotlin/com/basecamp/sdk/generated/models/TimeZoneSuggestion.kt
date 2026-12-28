package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.CalendarDate

/**
 * A time zone to offer the current user in place of the one Basecamp has.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class TimeZoneSuggestion(
    /** The zone to offer, as UpdateMyPreferences takes it. */
    @SerialName("time_zone_name") val timeZoneName: String,
    /** The offered zone, to show. */
    @SerialName("time_zone_label") val timeZoneLabel: String,
    /** The zone Basecamp uses now, to show. */
    @SerialName("current_time_zone_label") val currentTimeZoneLabel: String,
    /**
     * The day the two clocks part, on the device's calendar. Null when they
     * differ already.
     */
    @SerialName("parts_on") val partsOn: CalendarDate? = null,
    /**
     * How many seconds apart the clocks will then be. Null when they differ
     * already.
     */
    val difference: Int? = null
)
