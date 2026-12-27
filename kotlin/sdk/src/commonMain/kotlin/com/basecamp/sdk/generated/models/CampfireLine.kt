@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * CampfireLine entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CampfireLine(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    /**
     * The record's address in the API: JSON, for the SDK. To open the record in
     * Basecamp or a browser, use `app_url`.
     */
    val url: String,
    /** The record's web address, to open in Basecamp or a browser. */
    @SerialName("app_url") val appUrl: String,
    val parent: RecordingParent,
    val bucket: TodoBucket,
    val creator: Person,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    /**
     * What was said, as HTML: a line typed as plain text comes back escaped. On
     * a code snippet it is the code itself, not HTML. Absent on an uploaded
     * file, which is in `attachments`, and on a `/play` sound that shows only a
     * picture. `title` is the same as plain text, cut to 100 characters.
     */
    val content: String? = null,
    val attachments: List<CampfireLineAttachment>? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /**
     * The ID of the line this one replies to (BC3 #14407). Absent when the line
     * is not a reply; kept after the quoted line is deleted.
     */
    @SerialName("original_id") val originalId: Long? = null,
    val original: CampfireLineOriginal? = null,
    /**
     * The string the line's sender gave when creating it, so a client can match
     * a line it sent to its own pending copy. Null when there was none
     * (BC3 #14759).
     */
    val uuid: String? = null,
    /** The language of a code line, such as `ruby`. Absent on every other line. */
    val language: String? = null,
    /** The sound a `/play` line plays. Absent on every other line. */
    @SerialName("sound_url") val soundUrl: String? = null,
    /**
     * The picture of a `/play` line whose sound has one, sent in place of
     * `content`. Absent on every other line.
     */
    @SerialName("image_url") val imageUrl: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
