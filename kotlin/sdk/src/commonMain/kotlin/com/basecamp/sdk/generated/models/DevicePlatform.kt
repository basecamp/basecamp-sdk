package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmField
import kotlin.jvm.JvmStatic
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

/**
 * The push service a device's token belongs to. Values from bc3
 * app/models/device.rb (`validates :platform, inclusion:`).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `DevicePlatform("x")` (Kotlin) or `DevicePlatform.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = DevicePlatform.Serializer::class)
class DevicePlatform private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is DevicePlatform && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "ios" */
        @JvmField
        val IOS: DevicePlatform = DevicePlatform("ios")

        /** "android" */
        @JvmField
        val ANDROID: DevicePlatform = DevicePlatform("android")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<DevicePlatform> = listOf(
            IOS,
            ANDROID
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): DevicePlatform = entries.firstOrNull { it.value == value } ?: DevicePlatform(value)

        /** Kotlin spelling of [of]: `DevicePlatform("x")`. */
        operator fun invoke(value: String): DevicePlatform = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<DevicePlatform> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.DevicePlatform", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: DevicePlatform) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): DevicePlatform = of(decoder.decodeString())
    }
}
