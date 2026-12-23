package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * One project in the directory, as bc3's
 * `api/projects/directories/_project.jbuilder` renders it plus the three
 * per-viewer keys `show.jbuilder` adds. A narrower projection than Project:
 * no timestamps, dock or people.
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
    /**
     * True when the current user has starred the project, which pins it to
     * their home screen. A project reached on Home only through a folder or a
     * recent visit is false.
     */
    val bookmarked: Boolean,
    /**
     * The current user's colour for the project; always emitted, `null` when
     * unset. Required-and-nullable, like Folder.color.
     */
    val color: String?,
    /**
     * True when the current user is not on the project and could join it (an
     * all-access project they can see but have not joined).
     */
    @SerialName("can_join") val canJoin: Boolean,
    val description: String? = null,
    val purpose: ProjectPurpose? = null,
    @SerialName("clients_enabled") val clientsEnabled: Boolean? = null,
    /** The client company's name; present only on a client project that has one. */
    @SerialName("client_name") val clientName: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink get() = BookmarkLink(bookmarkUrl)

    /** [starUrl] as a typed [StarLink] (SPEC.md §24), for the `…ByLink` methods. */
    val starLink: StarLink get() = StarLink(starUrl)
}
