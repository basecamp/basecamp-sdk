@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * FeedEvent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class FeedEvent(
    val id: Long,
    val kind: String,
    val action: String,
    @SerialName("event_type") val eventType: String,
    @SerialName("bucket_id") val bucketId: Long,
    @SerialName("creator_id") val creatorId: Long,
    @SerialName("recording_id") val recordingId: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("performed_by_id") val performedById: Long? = null,
    val details: JsonElement? = null
)
