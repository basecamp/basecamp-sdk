@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * NotificationSettings entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class NotificationSettings(
    val state: NotificationSettingsState,
    @SerialName("hide_badge_counts") val hideBadgeCounts: Boolean,
    @SerialName("sort_pings_first") val sortPingsFirst: Boolean,
    @SerialName("refresh_in") val refreshIn: Int? = null,
    @SerialName("refresh_at") val refreshAt: Instant? = null
)
