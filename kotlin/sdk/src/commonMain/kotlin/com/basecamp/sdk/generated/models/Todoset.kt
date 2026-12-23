@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Todoset entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Todoset(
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
    val name: String,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    val position: Int? = null,
    @SerialName("todolists_count") val todolistsCount: Int? = null,
    @SerialName("todolists_url") val todolistsUrl: String? = null,
    @SerialName("completed_ratio") val completedRatio: String? = null,
    val completed: Boolean? = null,
    /**
     * In-app (non-API) URL for this to-do set's lists. BC3 spells the key
     * `app_todoslists_url` (`todosets/_todoset.json.jbuilder`, and so does
     * its API doc); this member models that spelling because it is the one
     * that arrives.
     */
    @SerialName("app_todoslists_url") val appTodoslistsUrl: String? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp, which spells the key app_todoslists_url; read that instead")
    @SerialName("app_todolists_url") val appTodolistsUrl: String? = null,
    /**
     * The to-do set's lists, in position order, as previews: enough to render
     * a list's row without reading it. Emitted on every read of the to-do set;
     * not an expanded-only field.
     */
    val todolists: List<TodosetTodolist>? = null,
    /**
     * API URL of the to-do set's hill chart. Present only when the to-do set
     * has hill charts active or enabled.
     */
    @SerialName("hill_chart_url") val hillChartUrl: String? = null,
    /** Total count of todos across all todolists in this todoset (BC5 addition). */
    @SerialName("todos_count") val todosCount: Int? = null,
    /** Count of completed loose todos at the todoset level (BC5 addition). */
    @SerialName("completed_loose_todos_count") val completedLooseTodosCount: Int? = null,
    /** API URL for listing todos directly under this todoset (BC5 addition). */
    @SerialName("todos_url") val todosUrl: String? = null,
    /** In-app URL for viewing the todoset's todos (BC5 addition). */
    @SerialName("app_todos_url") val appTodosUrl: String? = null,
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
    /** Loose to-dos archived directly in the to-do set (BC3 #14599). */
    @SerialName("archived_todos_count") val archivedTodosCount: Int? = null,
    /** To-do lists archived in the to-do set. */
    @SerialName("archived_todolists_count") val archivedTodolistsCount: Int? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
