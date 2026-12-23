@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A wormhole is a standing shortcut from this card table to a column on another
 * card table, usually in another project, and the only way to move a card across
 * projects. It carries the full recording representation
 * plus the destination-linkage fields. The wormhole's own `url`/`app_url`/`parent`
 * point at the *source* board; `destination_url` is the only field identifying
 * the destination column.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Wormhole(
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
    /**
     * Wormhole color; always emitted on the wire (`json.color recording.color`),
     * `null` when unset. Like destination_url, `@required` models the presence and
     * the nullability is layered on in the OpenAPI (smithy-build.json jsonAdd ->
     * type: ["string","null"]). Go types it *string because the value is nullable,
     * not because it is optional — the field is @required and carries no omitempty.
     */
    val color: String?,
    /**
     * True only while the destination column, its board, and its bucket are all
     * active; false once the destination is unlinked. Always emitted.
     */
    val linked: Boolean,
    /**
     * URL of the destination column; always present on the wire, `null` for an
     * unlinked wormhole. `@required` models the presence; the nullability of the
     * value is layered on in the OpenAPI (smithy-build.json jsonAdd -> type:
     * ["string","null"]) since Smithy has no native
     * required-and-nullable — exactly the SearchType.key treatment. SDKs model it
     * as required-but-nullable (`string | null`, not `string | null | undefined`).
     */
    @SerialName("destination_url") val destinationUrl: String?,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
