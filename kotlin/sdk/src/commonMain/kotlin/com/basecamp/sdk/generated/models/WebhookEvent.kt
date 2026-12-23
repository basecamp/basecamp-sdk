@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * The event payload delivered to webhook URLs.
 * This is the body of an outbound webhook HTTP request.
 * Also appears as the body field in WebhookDelivery.request.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class WebhookEvent(
    val id: Long? = null,
    val kind: String? = null,
    val details: JsonElement? = null,
    @SerialName("created_at") val createdAt: Instant? = null,
    val recording: Recording? = null,
    val creator: Person? = null,
    @SerialName("performed_by") val performedBy: Person? = null,
    val copy: WebhookCopy? = null
)
