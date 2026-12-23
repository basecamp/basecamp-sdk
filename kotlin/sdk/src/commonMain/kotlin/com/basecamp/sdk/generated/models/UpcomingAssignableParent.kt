package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * What an upcoming-schedule item is filed under: id and title only, with no
 * `type`, `url` or `app_url`.
 *
 * For an assignable, the to-do list, card column or parent to-do. Its title
 * is not always the parent's own: for a to-do inside a grouped list,
 * `todolist_or_group_title` folds in the grandparent list's title as
 * "List: Group".
 *
 * For a schedule entry or recurring occurrence, the schedule, under its own
 * title.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UpcomingAssignableParent(
    val id: Long,
    val title: String
)
