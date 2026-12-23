package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * One list's slice of a project's assignments. The same list can come again
 * at the start of the next page with the rest of its assignments; merge by
 * `id`, not by `title`.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class MyAssignmentProjectList(
    val id: Long,
    /**
     * What `id` is: `Todolist` for a to-do list or a group in one, `Todoset`
     * for to-dos outside any list, `Kanban::Triage`, `Kanban::NotNowColumn`,
     * `Kanban::Column` or `Kanban::DoneColumn` for a card table column, or
     * `Kanban::OnHold` for a column's on hold section.
     */
    val type: RecordingType,
    /**
     * The heading My Tasks shows: `List`, `List: Group` or
     * `Card table: Column`.
     */
    val title: String,
    @SerialName("app_url") val appUrl: String,
    val assignments: List<MyAssignment>
)
