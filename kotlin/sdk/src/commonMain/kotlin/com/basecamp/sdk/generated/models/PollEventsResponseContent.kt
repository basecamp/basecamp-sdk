package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The poll envelope. Every 200 carries `events` and `position`; `next` only
 * while the walk continues.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PollEventsResponseContent(
    /**
     * Up to 100 events, oldest first, strict event-id order. A page may be empty
     * while the walk crosses history the filters exclude — keep following `next`.
     */
    val events: List<FeedEvent>,
    /**
     * Durable position token for resuming later. Persist only after the page's
     * events have been processed.
     */
    val position: String,
    /**
     * Absolute continuation URL, present only while the current walk has more
     * to serve; absent means the walk reached its (frozen) head — poll again
     * later from `position`.
     */
    val next: String? = null
)
