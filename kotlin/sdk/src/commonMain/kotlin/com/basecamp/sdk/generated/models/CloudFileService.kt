package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * CloudFileService entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CloudFileService(
    val name: String,
    @SerialName("example_url") val exampleUrl: String,
    val code: String,
    @SerialName("valid_patterns") val validPatterns: List<String>,
    @SerialName("supporting_text") val supportingText: String? = null
)
