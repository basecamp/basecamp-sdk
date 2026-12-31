@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A Ping: a private conversation between people, held in its own bucket with
 * one Campfire. The Campfire's lines are read and written through the
 * Campfires service; `room_url` and `links.lines` name it.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Ping(
    /** The Ping's id, which is also its bucket's id. */
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /**
     * The Ping's name for the caller: its given name when `named`, else the
     * names of the other people in it.
     */
    val title: String,
    /** Whether someone gave the Ping a name. */
    val named: Boolean,
    @SerialName("avatar_url") val avatarUrl: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    @SerialName("bookmark_url") val bookmarkUrl: String,
    /** The Ping's Campfire (`/buckets/{bucketId}/chats/{campfireId}.json`). */
    @SerialName("room_url") val roomUrl: String,
    val links: PingLinks,
    /**
     * The people in the Ping other than the caller; the caller alone when
     * nobody else is in it.
     */
    val people: List<Person>,
    /** The Ping's own image, present only when one was uploaded. */
    @SerialName("image_url") val imageUrl: String? = null,
    /**
     * Present only when the Ping can be renamed: a group Ping, also when only
     * one other person is left in it.
     */
    @SerialName("edit_title_url") val editTitleUrl: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink get() = BookmarkLink(bookmarkUrl)
}
