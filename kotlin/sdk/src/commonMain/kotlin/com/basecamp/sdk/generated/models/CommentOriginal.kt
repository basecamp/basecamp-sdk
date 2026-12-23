@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * The comment a reply quotes, as carried in a reply's `original`
 * (`comments/_original.json.jbuilder`). Not a full `Comment`: it has no
 * `parent`, `bucket`, `updated_at` or boosts, and never carries its own
 * `original`. `creator` has `id`, `name` and `avatar_url` only. The quoted
 * part, when there is one, is the reply's own `excerpt`.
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
    /** The quoted comment's title, such as `Re: We won Leto!` (BC3 #15104). */
    val title: String? = null,
    /** `Comment` (BC3 #15104). */
    val type: RecordingType? = null
)
