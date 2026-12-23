@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Event entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Event(
    val id: Long,
    @SerialName("recording_id") val recordingId: Long,
    val action: String,
    @SerialName("created_at") val createdAt: Instant,
    val creator: Person,
    val details: EventDetails? = null,
    @SerialName("performed_by") val performedBy: Person? = null,
    /**
     * Present only on boostable events (action completed, adopted,
     * column_changed or moved_in); the event boost operations refuse any
     * other event with 403.
     */
    @SerialName("boosts_count") val boostsCount: Int? = null,
    /** Present only on boostable events; see boosts_count. */
    @SerialName("boosts_url") val boostsUrl: String? = null
)
