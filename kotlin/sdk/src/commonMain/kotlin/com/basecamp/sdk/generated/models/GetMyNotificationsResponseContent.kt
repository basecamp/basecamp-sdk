package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * GetMyNotificationsResponseContent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetMyNotificationsResponseContent(
    @SerialName("bubble_ups_count") val bubbleUpsCount: Int,
    @SerialName("scheduled_bubble_ups_count") val scheduledBubbleUpsCount: Int,
    val unreads: List<Notification>? = null,
    val reads: List<Notification>? = null,
    val memories: List<Notification>? = null,
    @SerialName("bubble_ups") val bubbleUps: List<Notification>? = null,
    @SerialName("scheduled_bubble_ups") val scheduledBubbleUps: List<Notification>? = null
)
