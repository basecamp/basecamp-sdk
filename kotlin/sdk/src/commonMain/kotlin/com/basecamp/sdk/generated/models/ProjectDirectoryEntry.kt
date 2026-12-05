package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * ProjectDirectoryEntry entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ProjectDirectoryEntry(
    val id: Long,
    val status: ProjectStatus,
    val name: String,
    @SerialName("app_url") val appUrl: String,
    @SerialName("bookmark_url") val bookmarkUrl: String,
    @SerialName("star_url") val starUrl: String,
    val bookmarked: Boolean,
    val color: String?,
    @SerialName("can_join") val canJoin: Boolean,
    val description: String? = null,
    val purpose: ProjectPurpose? = null,
    @SerialName("clients_enabled") val clientsEnabled: Boolean? = null,
    @SerialName("client_name") val clientName: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink get() = BookmarkLink(bookmarkUrl)

    /** [starUrl] as a typed [StarLink] (SPEC.md §24), for the `…ByLink` methods. */
    val starLink: StarLink get() = StarLink(starUrl)
}
