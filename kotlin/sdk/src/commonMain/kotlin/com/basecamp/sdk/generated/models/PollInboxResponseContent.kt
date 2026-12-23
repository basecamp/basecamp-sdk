package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The inbox envelope: `items` and `position` on every 200, `next` while the
 * walk continues.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PollInboxResponseContent(
    val items: List<InboxItem>,
    /**
     * Durable inbox position. Persist only after the page's items have been
     * processed.
     */
    val position: String,
    /** Absolute continuation URL, present only while the walk has more to serve. */
    val next: String? = null
)
