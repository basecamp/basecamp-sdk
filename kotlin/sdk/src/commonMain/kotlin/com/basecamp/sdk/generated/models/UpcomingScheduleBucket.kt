package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The project an upcoming-schedule item belongs to: id and name only.
 *
 * Both calendar partials write `json.(recording.bucket, :id, :name)`, so this
 * is TodoBucket minus `type`. That missing `type` is the first key a strict
 * decoder reaches on a populated response, ahead of any of the top-level
 * members the calendar entry partial drops.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UpcomingScheduleBucket(
    val id: Long,
    val name: String
)
