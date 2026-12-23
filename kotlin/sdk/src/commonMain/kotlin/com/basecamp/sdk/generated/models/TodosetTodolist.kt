package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A preview of one to-do list in a to-do set, as `todosets/_todoset.json.jbuilder`
 * renders it inside `todolists`. Read the list itself (GetTodolistOrGroup) for
 * the full shape.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class TodosetTodolist(
    val id: Long,
    val title: String,
    /**
     * The list's description as stored rich text (HTML), not run through the
     * API's content pipeline. **Required and nullable**: the key is always
     * present and is `null` when the list has no description. Smithy expresses
     * neither half natively, so `spec/smithy-build.json` adds both through
     * `jsonAdd`, as it does for `Todolist.color`.
     */
    val description: String?,
    val completed: Boolean,
    @SerialName("completed_ratio") val completedRatio: String,
    val url: String,
    @SerialName("app_url") val appUrl: String
)
