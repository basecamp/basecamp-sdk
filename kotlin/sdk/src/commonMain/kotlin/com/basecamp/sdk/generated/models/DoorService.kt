package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Metadata describing the recognized external service backing an external link
 * (`Door` recording): its display name, a canonical example URL, a short code,
 * the URL patterns Basecamp recognizes for it, and human supporting text. `code`
 * is `other` for a generic link.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class DoorService(
    val name: String? = null,
    @SerialName("example_url") val exampleUrl: String? = null,
    val code: String? = null,
    @SerialName("valid_patterns") val validPatterns: List<String>? = null,
    @SerialName("supporting_text") val supportingText: String? = null
)
