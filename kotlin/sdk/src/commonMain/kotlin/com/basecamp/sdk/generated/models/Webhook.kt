@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Webhook entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Webhook(
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    @SerialName("payload_url") val payloadUrl: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val active: Boolean? = null,
    val types: List<String>? = null,
    /**
     * Up to the 25 most recent delivery exchanges, most recent first.
     * Empty when the webhook hasn't delivered anything yet.
     */
    @SerialName("recent_deliveries") val recentDeliveries: List<WebhookDelivery>? = null
)
