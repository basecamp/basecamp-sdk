package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetAssignedTodos response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetAssignedTodosResponseContent(
    val person: Person? = null,
    @SerialName("grouped_by") val groupedBy: String? = null,
    val todos: List<Todo>? = null
)
