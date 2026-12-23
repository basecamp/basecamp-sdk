@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Gauge entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Gauge(
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val status: RecordingStatus? = null,
    @SerialName("visible_to_clients") val visibleToClients: Boolean? = null,
    val title: String? = null,
    @SerialName("inherits_status") val inheritsStatus: Boolean? = null,
    val type: String? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    val bucket: RecordingBucket? = null,
    val creator: Person? = null,
    val description: String? = null,
    /**
     * Optional (no `@required`): the type-specific partial renders the
     * companion array only when the gauge has needles (bc3 `if
     * gauge.any_needles?`), so a needle-less gauge omits the key entirely.
     * Non-nullable — never served as JSON `null`.
     */
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>? = null,
    val enabled: Boolean? = null,
    @SerialName("last_needle_color") val lastNeedleColor: String? = null,
    @SerialName("last_needle_position") val lastNeedlePosition: Int? = null,
    /**
     * Emitted alongside the other needle keys (so optional, like them), and
     * JSON `null` for a gauge whose only needle is its first — there is no
     * previous position yet. The enhance pass layers `nullable: true` onto the
     * OpenAPI so the static SDKs type the value as nullable rather than
     * flattening the first needle's null into a real 0.
     */
    @SerialName("previous_needle_position") val previousNeedlePosition: Int? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
