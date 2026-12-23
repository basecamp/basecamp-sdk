@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * One folder plus the projects grouped inside it, as get/create/update return it.
 *
 * The `projects` entries are the shared project projection, minus the
 * `bookmarked` flag that only the projects index adds.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class FolderWithProjects(
    val id: Long,
    val name: String,
    /** Always the string `Stack` — the wire type kept its pre-rename name. */
    val type: String,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /**
     * IDs of the projects filed into this folder — the same set `projects`
     * expands.
     */
    @SerialName("bucket_ids") val bucketIds: List<Long>,
    @SerialName("is_emoji_only_name") val isEmojiOnlyName: Boolean,
    @SerialName("star_url") val starUrl: String,
    /**
     * The API's gauges list for this folder's projects; always emitted, `null`
     * when none of them is gauged. Required-and-nullable (see Folder.gauges_url).
     */
    @SerialName("gauges_url") val gaugesUrl: String?,
    /**
     * The viewer's colour customization for this folder; always emitted, `null`
     * when unset. Required-and-nullable.
     */
    val color: String?,
    /**
     * The viewer's folder image; always emitted, `null` when unset. Read-only.
     * Required-and-nullable.
     */
    @SerialName("image_url") val imageUrl: String?,
    val url: String,
    /**
     * The projects filed into this folder, expanded. Always emitted; empty for
     * an empty folder.
     */
    val projects: List<Project>,
    /**
     * The same gauges as gauges_url, as a web page (Mission Control); `null`
     * when `gauges_url` is. Optional and last (see Folder.gauges_app_url).
     */
    @SerialName("gauges_app_url") val gaugesAppUrl: String? = null
) {
    /** [starUrl] as a typed [StarLink] (SPEC.md §24), for the `…ByLink` methods. */
    val starLink: StarLink get() = StarLink(starUrl)
}
