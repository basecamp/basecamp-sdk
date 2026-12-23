package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * One project's slice of a filtered to-do listing: the parent project and the
 * matching to-dos (each carrying its steps).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class BucketTodosGroup(
    val bucket: RecordingBucket,
    val todos: List<Todo>
)
