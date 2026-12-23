@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A version event for an upload, from GET /uploads/{id}/versions.json.
 *
 * `action` is one of `created`, `active` (the upload's publication) or `blob_changed`
 * (a file replacement). To list the file's PAST versions, select entries that carry
 * an `upload` whose `current` is false — the original file arrives as `created` or
 * `active`, never `blob_changed`, so filtering on that action drops the original
 * and keeps the current file instead. This is an Event plus the file it recorded, rendered by its own
 * partial rather than the shared event one, so upload fields don't leak onto todo,
 * message and card events.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UploadVersion(
    val id: Long,
    @SerialName("recording_id") val recordingId: Long,
    val action: String,
    @SerialName("created_at") val createdAt: Instant,
    val creator: Person,
    val details: EventDetails? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    val upload: UploadVersionFile? = null
)
