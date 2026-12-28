package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * What a web page says about itself.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class LinkPreview(
    val title: String,
    /**
     * The page's own address for itself, or the one asked for when it gives no
     * valid one.
     */
    val url: String,
    val description: String,
    /** Null when the page names no picture. */
    val image: String? = null
)
