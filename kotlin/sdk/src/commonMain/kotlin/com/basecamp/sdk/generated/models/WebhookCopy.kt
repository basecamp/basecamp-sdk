package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Reference to a copied/moved recording in copy events.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class WebhookCopy(
    val id: Long? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    val bucket: WebhookCopyBucket? = null
)
