@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * CardColumn entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CardColumn(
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
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    val position: Int? = null,
    val color: String? = null,
    val description: String? = null,
    @SerialName("cards_count") val cardsCount: Int? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp for a card column; read comment_count instead")
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("cards_url") val cardsUrl: String? = null,
    val subscribers: List<Person>? = null,
    @SerialName("on_hold") val onHold: CardColumnOnHold? = null,
    /** Cards archived in the column, on hold included (BC3 #14599). */
    @SerialName("archived_cards_count") val archivedCardsCount: Int? = null,
    /**
     * What the current user can do from this recording's menu in Basecamp
     * (BC3 #14599). Emitted only by the endpoints whose view asks for it
     * (`permissions: true`), such as this resource's own read. Absent
     * elsewhere, so absence means "not reported", not "no".
     * These answer for the user only, not for the recording's `status`.
     * Only a column of type `Kanban::Column` carries these two; the triage,
     * Not now and Done lists have neither.
     */
    @SerialName("can_move") val canMove: Boolean? = null,
    /** See `can_move`. */
    @SerialName("can_archive_or_trash") val canArchiveOrTrash: Boolean? = null,
    /**
     * How many comments the column has. The list partial renders the envelope
     * without its comment keys, so a column has no `comments_count`.
     */
    @SerialName("comment_count") val commentCount: Int? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
