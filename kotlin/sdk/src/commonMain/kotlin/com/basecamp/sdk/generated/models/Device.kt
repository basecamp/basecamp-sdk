@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Device entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Device(
    val id: Long,
    @SerialName("user_id") val userId: Long,
    val name: String,
    val token: String,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val platform: DevicePlatform? = null,
    val uuid: String? = null
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "Device(id=${id}, userId=${userId}, name=${name}, token=${if (token.isEmpty()) token else "[REDACTED]"}, createdAt=${createdAt}, updatedAt=${updatedAt}, platform=${platform}, uuid=${uuid})"
}
