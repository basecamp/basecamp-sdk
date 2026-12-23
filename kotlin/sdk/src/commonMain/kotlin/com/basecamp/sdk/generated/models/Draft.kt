@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A draft envelope: a message, document, upload, or client approval/
 * correspondence saved but not yet published. Flat and purpose-built —
 * NOT the shared recording projection.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Draft(
    val id: Long,
    @SerialName("app_url") val appUrl: String,
    val title: String,
    /**
     * Short recordable name: message, document, upload, client_approval,
     * or client_correspondence.
     */
    val type: String,
    val bucket: DraftBucket,
    val parent: DraftParent?,
    /** Up to 300 characters of plain text; empty string when the draft has no body. */
    val excerpt: String,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /**
     * Always present; `null` unless the draft is scheduled to publish later.
     * Required-presence with nullable value, like `parent`.
     */
    @SerialName("scheduled_posting_at") val scheduledPostingAt: Instant?
)
