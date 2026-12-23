@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * An external link (`Door` recording), as ListDoors, GetDoor, CreateDoor and
 * UpdateDoor render it: the shared recording envelope plus the outside `url`,
 * the `service` struct and `description`. Docked, so it carries no `parent`.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Door(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    /**
     * The external link's outside address (e.g. the Figma URL) — NOT this
     * record's API URL. The door partial renders the shared recording partial
     * and then `json.(recording.recordable, :url, :service, :description)`,
     * which overwrites the recording's url key. `app_url` is still this record's
     * Basecamp URL (a redirector to the outside address).
     */
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val bucket: RecordingBucket,
    val creator: Person,
    val service: DoorService,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    /** Ordinal position within the project's External links section. */
    val position: Int? = null,
    /** Rich-text (HTML) description shown beneath the link. */
    val description: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
