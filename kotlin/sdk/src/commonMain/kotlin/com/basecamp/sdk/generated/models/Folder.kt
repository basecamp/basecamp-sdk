@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A folder as the list returns it: the base shape, without expanded projects.
 *
 * Deliberately distinct from FolderWithProjects. A single shape with an
 * optional `projects` member would make every list item declare a field the
 * list response never populates.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Folder(
    val id: Long,
    val name: String,
    /** Always the string `Stack` — the wire type kept its pre-rename name. */
    val type: String,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /**
     * IDs of the projects filed into this folder. Same ids as `project_ids` on
     * create, and the ids FolderWithProjects expands under `projects`.
     */
    @SerialName("bucket_ids") val bucketIds: List<Long>,
    @SerialName("is_emoji_only_name") val isEmojiOnlyName: Boolean,
    @SerialName("star_url") val starUrl: String,
    /**
     * The API's gauges list for this folder's projects (ListGauges, filtered by
     * `bucket_ids`); always emitted, `null` when none of them is gauged.
     * `@required` models the presence — the nullability is layered on in the
     * OpenAPI (smithy-build.json jsonAdd -> type: ["string","null"]), so Go types
     * it *string because the value is nullable, not because the key is optional.
     */
    @SerialName("gauges_url") val gaugesUrl: String?,
    /**
     * The viewer's colour customization for this folder; always emitted, `null`
     * when unset. Required-and-nullable, like gauges_url.
     */
    val color: String?,
    /**
     * The viewer's folder image; always emitted, `null` when unset. Read-only:
     * there is no image create or update in v1. Required-and-nullable, like
     * gauges_url.
     */
    @SerialName("image_url") val imageUrl: String?,
    val url: String,
    /**
     * True when the folder is pinned on the current user's home screen. Only
     * GetHome's `stacks` carry it; ListFolders and the single-folder operations
     * omit it.
     */
    val bookmarked: Boolean? = null,
    /**
     * The same gauges as gauges_url, as a web page (Mission Control) on the web
     * host, for a person to open; `null` when `gauges_url` is. Optional, unlike
     * gauges_url, so a server from before bc3 sent it still reads: absent and
     * `null` both mean there is no page to open. Last in the shape so Kotlin's
     * positional constructor arguments keep their places.
     */
    @SerialName("gauges_app_url") val gaugesAppUrl: String? = null
) {
    /** [starUrl] as a typed [StarLink] (SPEC.md §24), for the `…ByLink` methods. */
    val starLink: StarLink get() = StarLink(starUrl)
}
