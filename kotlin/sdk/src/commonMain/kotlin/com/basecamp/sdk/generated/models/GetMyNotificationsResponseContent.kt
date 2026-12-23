package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetMyNotifications response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetMyNotificationsResponseContent(
    /**
     * Total number of current bubble-ups, for notification UI counts
     * (independent of the `limit_bubble_ups` cap on the `bubble_ups` array).
     */
    @SerialName("bubble_ups_count") val bubbleUpsCount: Int,
    /**
     * Total number of scheduled bubble-ups, for notification UI counts
     * (present even when `limit_bubble_ups` omits the `scheduled_bubble_ups`
     * array).
     */
    @SerialName("scheduled_bubble_ups_count") val scheduledBubbleUpsCount: Int,
    val unreads: List<Notification>? = null,
    val reads: List<Notification>? = null,
    /**
     * Legacy "save forever" collection. Permanently `[]` on BC5 by documented
     * contract (`doc/api/sections/my_notifications.md`, codified by BC3 #11628):
     * an always-empty placeholder superseded by `bubble_ups`. BC4 (the `four`
     * branch) still populates it — an accepted BC4→BC5 subtractive delta
     * recorded in `spec/api-gaps/memories-emptied-regression.md`. New
     * integrations should use `bubble_ups` / `scheduled_bubble_ups` and must
     * not rely on `memories` on BC5.
     */
    val memories: List<Notification>? = null,
    /**
     * Items the user has saved with Bubble Up (BC5 addition). Roughly the
     * successor to `memories` but with optional scheduling — see
     * `scheduled_bubble_ups` for the time-deferred subset.
     */
    @SerialName("bubble_ups") val bubbleUps: List<Notification>? = null,
    /** Bubble Ups scheduled to resurface in the future (BC5 addition). */
    @SerialName("scheduled_bubble_ups") val scheduledBubbleUps: List<Notification>? = null
)
