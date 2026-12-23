@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * Project entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Suppress("DEPRECATION")
@Serializable
data class Project(
    val id: Long,
    val status: ProjectStatus,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val name: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val description: String? = null,
    val purpose: ProjectPurpose? = null,
    @SerialName("start_date") val startDate: CalendarDate? = null,
    @SerialName("end_date") val endDate: CalendarDate? = null,
    @SerialName("clients_enabled") val clientsEnabled: Boolean? = null,
    /**
     * True when the project's timesheet is turned on. The project timesheet
     * report (GET /projects/{projectId}/timesheet.json) answers 404 until it is.
     */
    @SerialName("timesheet_enabled") val timesheetEnabled: Boolean? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    /** Bucket stars collection for this project (`/buckets/{id}/stars.json`). */
    @SerialName("star_url") val starUrl: String? = null,
    val dock: List<DockItem>? = null,
    /**
     * True when the project is pinned on the current user's home page at all,
     * whether starred or filed into a stack.
     */
    val bookmarked: Boolean? = null,
    /** True only when the project carries a star on the current user's home page. */
    val starred: Boolean? = null,
    @SerialName("client_company") val clientCompany: ClientCompany? = null,
    val wallpaper: ProjectWallpaper? = null,
    val logo: ProjectLogo? = null,
    @Deprecated("This shape is deprecated since 2024-01: Use Client Visibility feature instead")
    val clientside: ClientSide? = null,
    /**
     * The current user's own color for the project on their home screen, which
     * nobody else sees: white, red, orange, yellow, green, blue, aqua, purple,
     * gray, pink or brown. Null when they haven't picked one, and always null for
     * an agent. Not the `color` that CreateProject and UpdateProject set, which is
     * the project's own and isn't returned.
     */
    val color: String? = null,
    val people: ProjectPeople? = null,
    /**
     * True when the project is all-access for the current user: its access policy
     * lets them join without an invitation, whether or not they have. False on an
     * invite-only project, and for someone the policy leaves out. Absent on BC4.
     */
    @SerialName("all_access") val allAccess: Boolean? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [starUrl] as a typed [StarLink] (SPEC.md §24), for the `…ByLink` methods. */
    val starLink: StarLink? get() = starUrl?.let { StarLink(it) }
}
