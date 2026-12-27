package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * One thing that is unread for the current user.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Unread(
    /** The part of the notifications menu it belongs to, as `Notification.section`. */
    val section: String,
    /**
     * Its signed global id, the same value as `Notification.readable_sgid`. Pass
     * it to MarkAsRead or MarkReadableRead.
     */
    val readable: String,
    /** Names what is unread, the same value as `Notification.readable_identifier`. */
    val identifier: String
)
