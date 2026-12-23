package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetNavigationPings response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetNavigationPingsResponseContent(
    /** Every unread Ping. */
    val unreads: List<NavigationPingUnread>,
    /** The most recently active Pings, up to limit. Absent when there are none. */
    val recents: List<NavigationPingRecent>? = null
)
