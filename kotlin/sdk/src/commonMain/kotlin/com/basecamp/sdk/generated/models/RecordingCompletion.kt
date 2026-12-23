@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Who completed a to-do, card or subtask, and when.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class RecordingCompletion(
    @SerialName("created_at") val createdAt: Instant,
    val creator: Person
)
