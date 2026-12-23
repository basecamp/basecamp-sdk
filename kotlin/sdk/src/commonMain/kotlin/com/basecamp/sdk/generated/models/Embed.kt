package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Content from another site, such as a YouTube video, that rich text shows
 * inline. Put it in rich text as `<bc-attachment sgid="SGID"></bc-attachment>`
 * once its status is `active`; an embed that is not active shows as a link to
 * its URL.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Embed(
    val url: String,
    /**
     * `pending` while Basecamp asks the provider about the URL, then `active`,
     * or `not_found` when the provider has nothing to embed.
     */
    val status: EmbedStatus,
    /** An embed's signed global id, an opaque string. */
    val sgid: String,
    /**
     * The provider's oEmbed type, such as `video`, `rich` or `photo`. Present
     * only when the embed is active.
     */
    val type: String? = null,
    /** Such as `embed/youtube-video`. Present only when the embed is active. */
    @SerialName("content_type") val contentType: String? = null,
    /**
     * Present only when the embed is active, and null when the provider gave no
     * image.
     */
    @SerialName("image_url") val imageUrl: String? = null,
    /**
     * The provider's HTML, sanitized. Present only when the embed is active and
     * the provider gave HTML; may be empty.
     */
    val content: String? = null
)
