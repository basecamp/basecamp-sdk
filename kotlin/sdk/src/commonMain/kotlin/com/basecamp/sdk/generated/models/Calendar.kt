@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A per-account calendar (wire type Calendar), keyed by its own bucket id.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Calendar(
    val id: Long,
    val type: String,
    val name: String,
    /**
     * One of: white, red, orange, yellow, green, blue, aqua, purple, gray,
     * pink, brown. Always sent, and `null` until someone picks a color.
     * Required-and-nullable, like Folder.color.
     */
    val color: String?,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    /** API URL of the calendar's underlying schedule resource. */
    @SerialName("schedule_url") val scheduleUrl: String
)
