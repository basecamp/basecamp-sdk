@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * One addressed delivery. `addressing_id` is the item's own identity — the
 * dedupe key — since one event can address the same principal for several
 * reasons.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class InboxItem(
    @SerialName("addressing_id") val addressingId: Long,
    /**
     * Why the principal was addressed: `mentioned`, `assigned`, `subscribed`,
     * `watched`, `pinged`, or `boosted`.
     */
    val reason: String,
    @SerialName("addressed_at") val addressedAt: Instant,
    val event: FeedEvent
)
