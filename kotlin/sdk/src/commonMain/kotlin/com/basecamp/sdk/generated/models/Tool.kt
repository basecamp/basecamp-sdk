@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Tool entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Tool(
    val id: Long,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    /** The tool's recordable type, e.g. `Chat::Transcript`, `Todoset`, `Vault`. */
    val type: String,
    val creator: Person,
    val status: RecordingStatus? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    /** Absent for tool types that are not subscribable. */
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    /**
     * Emitted only for a positioned recording. For a docked tool that makes an
     * absent position the disabled signal — disabling removes the tool from the
     * dock without deleting it. Positioning is independent of dockedness, so
     * this does not generalize: a nested vault is not docked and is positioned.
     */
    val position: Int? = null,
    val parent: RecordingParent? = null,
    val bucket: RecordingBucket? = null,
    /**
     * Not emitted by this projection. The dock array on a project
     * (`DockItem$name`) carries the tool's slug; this key is absent from every
     * GetTool/CreateTool/UpdateTool response.
     */
    val name: String? = null,
    /**
     * Not emitted by this projection. The dock array on a project
     * (`DockItem$enabled`) is the authoritative enabled flag; on a docked tool's
     * own response, an absent `position` is the equivalent signal.
     */
    val enabled: Boolean? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
