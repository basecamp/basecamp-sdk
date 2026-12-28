@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Comment entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Comment(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val parent: RecordingParent,
    val bucket: TodoBucket,
    val creator: Person,
    val content: String,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /**
     * Every boost on the comment, oldest first. Sent only by the list of a
     * recording's comments, where it is empty when there are none; everywhere
     * else a comment has `boosts_count` and `boosts_url` alone
     * (BC3 #14769).
     */
    val boosts: List<Boost>? = null,
    /**
     * The ID of the comment this one replies to (BC3 #14768). Absent when the
     * comment is not a reply; kept after the quoted comment is deleted.
     */
    @SerialName("original_id") val originalId: Long? = null,
    /**
     * The part of the quoted comment the reply picked out, as plain text.
     * Present only when the reply was created with one; show it instead of the
     * original's `content`.
     */
    val excerpt: String? = null,
    val original: CommentOriginal? = null,
    /**
     * Identifies the comment's current content: it changes when that is edited,
     * and not for a boost. Send it back with an update to have Basecamp refuse
     * the update if someone edited the comment in between (BC3 #15264). Opaque:
     * compare for equality only.
     */
    @SerialName("content_version") val contentVersion: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
