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
 * A recording's status. Values from bc3 app/models/recording/status.rb
 * (`enum_with_change_tracking :status`). Every recording type shares it; the
 * list filters take a narrower set.
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `RecordingStatus("x")` (Kotlin) or `RecordingStatus.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = RecordingStatus.Serializer::class)
class RecordingStatus private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is RecordingStatus && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "active" */
        @JvmField
        val ACTIVE: RecordingStatus = RecordingStatus("active")

        /** "drafted" */
        @JvmField
        val DRAFTED: RecordingStatus = RecordingStatus("drafted")

        /** "archived" */
        @JvmField
        val ARCHIVED: RecordingStatus = RecordingStatus("archived")

        /** "trashed" */
        @JvmField
        val TRASHED: RecordingStatus = RecordingStatus("trashed")

        /** "deleted" */
        @JvmField
        val DELETED: RecordingStatus = RecordingStatus("deleted")

        /** "copying" */
        @JvmField
        val COPYING: RecordingStatus = RecordingStatus("copying")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<RecordingStatus> = listOf(
            ACTIVE,
            DRAFTED,
            ARCHIVED,
            TRASHED,
            DELETED,
            COPYING
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): RecordingStatus = entries.firstOrNull { it.value == value } ?: RecordingStatus(value)

        /** Kotlin spelling of [of]: `RecordingStatus("x")`. */
        operator fun invoke(value: String): RecordingStatus = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<RecordingStatus> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.RecordingStatus", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: RecordingStatus) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): RecordingStatus = of(decoder.decodeString())
    }
}
