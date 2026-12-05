@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * MyNote entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class MyNote(
    val id: Long?,
    val type: String,
    @SerialName("created_at") val createdAt: Instant?,
    @SerialName("updated_at") val updatedAt: Instant?,
    val content: String,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>,
    val url: String,
    @SerialName("app_url") val appUrl: String
)
