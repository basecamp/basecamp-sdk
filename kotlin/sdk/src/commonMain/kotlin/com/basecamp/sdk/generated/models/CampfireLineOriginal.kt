@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * The line a reply quotes, as carried in a reply's `original`
 * (`chats/lines/_original.json.jbuilder`). Not a full `CampfireLine`: it has
 * no `parent`, `bucket` or `updated_at`, and never carries its own `original`.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CampfireLineOriginal(
    val id: Long,
    /** The quoted line's recording status (`app/models/recording/status.rb`). */
    val status: RecordingStatus,
    /** The quoted line as plain text, cut to its first 100 characters. */
    val title: String,
    @SerialName("created_at") val createdAt: Instant,
    /** The quoted line's recordable type, one of the `Chat::Lines::*` kinds. */
    val type: RecordingType,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val creator: Person,
    /**
     * The part of the quoted line the reply picked out, as plain text. Present
     * only when the reply was created with an `excerpt`.
     */
    val excerpt: String? = null,
    val content: String? = null,
    val attachments: List<CampfireLineAttachment>? = null,
    /**
     * Search results only: the quoted line as plain text, up to 300
     * characters, with no highlighting.
     */
    @SerialName("plain_text_content") val plainTextContent: String? = null,
    /** The language of a code line, such as `ruby`. Absent on every other line. */
    val language: String? = null,
    /** The sound a `/play` line plays. Absent on every other line. */
    @SerialName("sound_url") val soundUrl: String? = null,
    /**
     * The picture of a `/play` line whose sound has one, sent in place of
     * `content`. Absent on every other line.
     */
    @SerialName("image_url") val imageUrl: String? = null
)
