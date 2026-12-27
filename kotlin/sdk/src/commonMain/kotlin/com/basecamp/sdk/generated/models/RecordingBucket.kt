package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * RecordingBucket entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class RecordingBucket(
    val id: Long,
    val name: String,
    val type: String,
    /**
     * The project's page on the web. Every recording in a current answer has
     * it. It is absent from an answer cached before Basecamp sent it (December
     * 27, 2026), from an older server, and from a bucket that only heads a list,
     * such as a group of to-dos.
     */
    @SerialName("app_url") val appUrl: String? = null
)
