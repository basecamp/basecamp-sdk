@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * The current user's notification settings.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class NotificationSettings(
    val state: NotificationSettingsState,
    /** Whether unread badges leave out the count. */
    @SerialName("hide_badge_counts") val hideBadgeCounts: Boolean,
    /** Whether Pings sort above other notifications. */
    @SerialName("sort_pings_first") val sortPingsFirst: Boolean,
    /** Seconds until `refresh_at`, rounded up. Sent only with it. */
    @SerialName("refresh_in") val refreshIn: Int? = null,
    /**
     * When the current snooze or off-hours period ends, and so when to read the
     * settings again. Absent when neither is running.
     */
    @SerialName("refresh_at") val refreshAt: Instant? = null
)
