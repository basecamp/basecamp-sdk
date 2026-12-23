package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Where to send a direct upload's file: the URL on the host the direct upload
 * was created on, and the headers to send with it.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class DirectUploadTarget(
    val url: String,
    val headers: JsonObject
)
