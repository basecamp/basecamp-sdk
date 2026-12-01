package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * CampfireLineOriginal entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CampfireLineOriginal(
    val id: Long,
    val status: String,
    val title: String,
    @SerialName("created_at") val createdAt: String,
    val type: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val creator: Person,
    val excerpt: String? = null,
    val content: String? = null,
    val attachments: List<CampfireLineAttachment>? = null,
    @SerialName("plain_text_content") val plainTextContent: String? = null
)
