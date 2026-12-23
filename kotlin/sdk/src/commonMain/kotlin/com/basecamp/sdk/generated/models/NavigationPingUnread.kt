@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * An unread Ping in the navigation menu: the Ping projection (see Ping) plus
 * the reading's unread state and the latest line's excerpt and author.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class NavigationPingUnread(
    /** The Ping's id, which is also its bucket's id. */
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    val named: Boolean,
    @SerialName("avatar_url") val avatarUrl: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    @SerialName("bookmark_url") val bookmarkUrl: String,
    @SerialName("room_url") val roomUrl: String,
    val links: PingLinks,
    val people: List<Person>,
    @SerialName("image_url") val imageUrl: String? = null,
    @SerialName("edit_title_url") val editTitleUrl: String? = null,
    /** Unread lines in the Ping. */
    @SerialName("unread_count") val unreadCount: Int? = null,
    @SerialName("unread_at") val unreadAt: Instant? = null,
    @SerialName("read_at") val readAt: Instant? = null,
    /** Marks the Ping read (or unread) for the current user. */
    @SerialName("unread_url") val unreadUrl: String? = null,
    /** Plain-text excerpt of the latest line. */
    @SerialName("text_excerpt") val textExcerpt: String? = null,
    @SerialName("text_excerpt_author") val textExcerptAuthor: Person? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink get() = BookmarkLink(bookmarkUrl)

    /** [unreadUrl] as a typed [UnreadLink] (SPEC.md §24), for the `…ByLink` methods. */
    val unreadLink: UnreadLink? get() = unreadUrl?.let { UnreadLink(it) }
}
