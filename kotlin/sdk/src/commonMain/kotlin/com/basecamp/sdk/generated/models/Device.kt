@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A device registered for push notifications: every column of bc3's
 * `devices` row, as `render json: @device` serializes it.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Device(
    val id: Long,
    /**
     * bc3's id for the user (the person in this account) the device belongs
     * to. Not a person id: no other operation takes or answers it.
     */
    @SerialName("user_id") val userId: Long,
    val name: String,
    /** The push token for `platform`'s service. */
    val token: String,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /**
     * Which push service `token` belongs to. Null on a row registered before
     * bc3 required it.
     */
    val platform: DevicePlatform? = null,
    /**
     * The install's stable identifier. Null on a row registered before bc3
     * keyed devices on it.
     */
    val uuid: String? = null
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "Device(id=${id}, userId=${userId}, name=${name}, token=${if (token.isEmpty()) token else "[REDACTED]"}, createdAt=${createdAt}, updatedAt=${updatedAt}, platform=${platform}, uuid=${uuid})"
}
