package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The Ping's Campfire endpoints, so a client need not derive them from
 * `room_url`. The wire object also repeats `url`, `app_url`, `bookmark_url`
 * and `edit_title_url` as `self`, `app`, `bookmark` and `edit_title`; those
 * are read from the Ping's own fields.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PingLinks(
    /** The Campfire's lines (`/buckets/{bucketId}/chats/{campfireId}/lines.json`). */
    val lines: String,
    /** The Campfire's uploads. */
    val files: String
)
