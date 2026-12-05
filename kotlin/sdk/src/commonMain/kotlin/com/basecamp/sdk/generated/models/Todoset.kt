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
    @SerialName("app_todoslists_url") val appTodoslistsUrl: String? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp, which spells the key app_todoslists_url; read that instead")
    @SerialName("app_todolists_url") val appTodolistsUrl: String? = null,
    val todolists: List<TodosetTodolist>? = null,
    @SerialName("hill_chart_url") val hillChartUrl: String? = null,
    @SerialName("todos_count") val todosCount: Int? = null,
    @SerialName("completed_loose_todos_count") val completedLooseTodosCount: Int? = null,
    @SerialName("todos_url") val todosUrl: String? = null,
    @SerialName("app_todos_url") val appTodosUrl: String? = null,
    @SerialName("can_move") val canMove: Boolean? = null,
    @SerialName("can_share_publicly") val canSharePublicly: Boolean? = null,
    @SerialName("archived_todos_count") val archivedTodosCount: Int? = null,
    @SerialName("archived_todolists_count") val archivedTodolistsCount: Int? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }
}
