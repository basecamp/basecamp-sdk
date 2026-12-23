@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * The per-user notebook note (wire type Notebook::Note). Before the first
 * write, id/created_at/updated_at are present-but-null (required-nullable,
 * layered in the OpenAPI via jsonAdd) and content is empty.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class MyNote(
    /** Null until the note is first written. */
    val id: Long?,
    val type: String,
    /** Null until the note is first written. */
    @SerialName("created_at") val createdAt: Instant?,
    /** Null until the note is first written. */
    @SerialName("updated_at") val updatedAt: Instant?,
    val content: String,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>,
    val url: String,
    @SerialName("app_url") val appUrl: String
)
