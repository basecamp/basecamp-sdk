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
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `FirstWeekDay("x")` (Kotlin) or `FirstWeekDay.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = FirstWeekDay.Serializer::class)
class FirstWeekDay private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is FirstWeekDay && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "Sunday" */
        @JvmField
        val SUNDAY: FirstWeekDay = FirstWeekDay("Sunday")

        /** "Monday" */
        @JvmField
        val MONDAY: FirstWeekDay = FirstWeekDay("Monday")

        /** "Tuesday" */
        @JvmField
        val TUESDAY: FirstWeekDay = FirstWeekDay("Tuesday")

        /** "Wednesday" */
        @JvmField
        val WEDNESDAY: FirstWeekDay = FirstWeekDay("Wednesday")

        /** "Thursday" */
        @JvmField
        val THURSDAY: FirstWeekDay = FirstWeekDay("Thursday")

        /** "Friday" */
        @JvmField
        val FRIDAY: FirstWeekDay = FirstWeekDay("Friday")

        /** "Saturday" */
        @JvmField
        val SATURDAY: FirstWeekDay = FirstWeekDay("Saturday")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<FirstWeekDay> = listOf(
            SUNDAY,
            MONDAY,
            TUESDAY,
            WEDNESDAY,
            THURSDAY,
            FRIDAY,
            SATURDAY
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): FirstWeekDay = entries.firstOrNull { it.value == value } ?: FirstWeekDay(value)

        /** Kotlin spelling of [of]: `FirstWeekDay("x")`. */
        operator fun invoke(value: String): FirstWeekDay = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<FirstWeekDay> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.FirstWeekDay", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: FirstWeekDay) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): FirstWeekDay = of(decoder.decodeString())
    }
}
