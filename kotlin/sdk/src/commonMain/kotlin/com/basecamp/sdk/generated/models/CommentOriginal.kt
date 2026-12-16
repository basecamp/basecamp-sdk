@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * CommentOriginal entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CommentOriginal(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("created_at") val createdAt: Instant,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val creator: Person,
    val content: String,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>,
    val title: String? = null,
    val type: RecordingType? = null
)
