@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Chatbot entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Chatbot(
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    @SerialName("service_name") val serviceName: String,
    /** Only present when the requester is an account administrator; possession of this URL is enough to command the bot. */
    @SerialName("command_url") val commandUrl: String? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    /** Only present when the requester is an account administrator; possession of this URL is enough to post lines as the bot. */
    @SerialName("lines_url") val linesUrl: String? = null
)
