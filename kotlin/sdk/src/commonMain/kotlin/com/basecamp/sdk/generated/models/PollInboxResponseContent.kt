package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a PollInbox response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PollInboxResponseContent(
    val items: List<InboxItem>,
    val position: String,
    val next: String? = null
)
