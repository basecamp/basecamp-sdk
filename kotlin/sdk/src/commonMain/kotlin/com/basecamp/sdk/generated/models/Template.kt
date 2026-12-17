@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Template entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Template(
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val name: String,
    val status: ProjectStatus? = null,
    val description: String? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    val dock: List<DockItem>? = null,
    @SerialName("anchor_kind") val anchorKind: TemplateAnchorKind? = null
)
