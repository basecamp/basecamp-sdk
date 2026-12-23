@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * The current user's bubble-up of one recording.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class BubbleUpStatus(
    /** True while the recording is bubbled up for the current user. */
    val bubbled: Boolean,
    /**
     * When a scheduled bubble-up resurfaces the recording. Always present;
     * `null` when none is scheduled, including while it is bubbled up now.
     * Required-presence with nullable value, like `Draft.scheduled_posting_at`.
     */
    @SerialName("bubble_up_at") val bubbleUpAt: Instant?
)
