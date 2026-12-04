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
 * Whether an embed's preview has been fetched. Values from bc3
 * app/models/embed.rb (`enum :status`).
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `EmbedStatus("x")` (Kotlin) or `EmbedStatus.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = EmbedStatus.Serializer::class)
class EmbedStatus private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is EmbedStatus && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "pending" */
        @JvmField
        val PENDING: EmbedStatus = EmbedStatus("pending")

        /** "active" */
        @JvmField
        val ACTIVE: EmbedStatus = EmbedStatus("active")

        /** "not_found" */
        @JvmField
        val NOT_FOUND: EmbedStatus = EmbedStatus("not_found")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<EmbedStatus> = listOf(
            PENDING,
            ACTIVE,
            NOT_FOUND
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): EmbedStatus = entries.firstOrNull { it.value == value } ?: EmbedStatus(value)

        /** Kotlin spelling of [of]: `EmbedStatus("x")`. */
        operator fun invoke(value: String): EmbedStatus = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<EmbedStatus> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.EmbedStatus", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: EmbedStatus) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): EmbedStatus = of(decoder.decodeString())
    }
}
