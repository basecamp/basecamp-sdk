@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A personal bookmark: the current user's link to a single recording.
 * The wrapped recording is the shared recording projection, whose `parent`
 * is optional (docked recordings and doors omit it).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Bookmark(
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val recording: Recording
)
