@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * CardTable entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CardTable(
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
    val bucket: TodoBucket,
    val creator: Person,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    /**
     * Position on the project dock. Absent on a card table template, which the
     * library orders by title instead.
     */
    val position: Int? = null,
    val parent: RecordingParent? = null,
    /**
     * Public sharing URL. Absent for callers who may not share publicly, so the
     * same card table can carry it for one person and not another.
     */
    @SerialName("public_link_url") val publicLinkUrl: String? = null,
    val subscribers: List<Person>? = null,
    val lists: List<CardColumn>? = null,
    /**
     * The card table's wormholes: shortcuts for sending cards to other card
     * tables, usually in other projects. Only wormholes whose destination the
     * requester can reach are listed; the rest are omitted, not shown unlinked.
     * Not needed to move a card within its project; MoveCard reaches any column
     * there directly.
     */
    val wormholes: List<Wormhole>? = null,
    /**
     * What the current user can do from this recording's menu in Basecamp
     * (BC3 #14599). Emitted only by the endpoints whose view asks for it
     * (`permissions: true`), such as this resource's own read. Absent
     * elsewhere, so absence means "not reported", not "no".
     * These answer for the user only, not for the recording's `status`.
     */
    @SerialName("can_move") val canMove: Boolean? = null,
    /** See `can_move`. */
    @SerialName("can_share_publicly") val canSharePublicly: Boolean? = null,
    /** Columns archived in the card table (BC3 #14599). */
    @SerialName("archived_columns_count") val archivedColumnsCount: Int? = null,
    /**
     * Names the card table's live update stream, for Basecamp's own apps: they
     * subscribe to `Turbo::StreamsChannel` with it, and get the card table again
     * on each change. No other client may subscribe; use webhooks instead.
     * Only `GetCardTable` answers it.
     */
    @SerialName("signed_stream_name") val signedStreamName: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
