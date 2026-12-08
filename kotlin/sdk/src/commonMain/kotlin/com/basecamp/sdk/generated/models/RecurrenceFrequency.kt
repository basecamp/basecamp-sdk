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
 * How often a recurring schedule entry or repeating to-do repeats: the nine
 * values BC3's `RecurrenceSchedule` validates frequency against.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `RecurrenceFrequency("x")` (Kotlin) or `RecurrenceFrequency.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = RecurrenceFrequency.Serializer::class)
class RecurrenceFrequency private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is RecurrenceFrequency && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "every_day" */
        @JvmField
        val EVERY_DAY: RecurrenceFrequency = RecurrenceFrequency("every_day")

        /** "every_weekday" */
        @JvmField
        val EVERY_WEEKDAY: RecurrenceFrequency = RecurrenceFrequency("every_weekday")

        /** "every_week" */
        @JvmField
        val EVERY_WEEK: RecurrenceFrequency = RecurrenceFrequency("every_week")

        /** "every_other_week" */
        @JvmField
        val EVERY_OTHER_WEEK: RecurrenceFrequency = RecurrenceFrequency("every_other_week")

        /** "every_month" */
        @JvmField
        val EVERY_MONTH: RecurrenceFrequency = RecurrenceFrequency("every_month")

        /** "every_day_of_month" */
        @JvmField
        val EVERY_DAY_OF_MONTH: RecurrenceFrequency = RecurrenceFrequency("every_day_of_month")

        /** "every_year" */
        @JvmField
        val EVERY_YEAR: RecurrenceFrequency = RecurrenceFrequency("every_year")

        /** "custom_week" */
        @JvmField
        val CUSTOM_WEEK: RecurrenceFrequency = RecurrenceFrequency("custom_week")

        /** "custom_month" */
        @JvmField
        val CUSTOM_MONTH: RecurrenceFrequency = RecurrenceFrequency("custom_month")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
        val entries: List<RecurrenceFrequency> = listOf(
            EVERY_DAY,
            EVERY_WEEKDAY,
            EVERY_WEEK,
            EVERY_OTHER_WEEK,
            EVERY_MONTH,
            EVERY_DAY_OF_MONTH,
            EVERY_YEAR,
            CUSTOM_WEEK,
            CUSTOM_MONTH
        )

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): RecurrenceFrequency = entries.firstOrNull { it.value == value } ?: RecurrenceFrequency(value)

        /** Kotlin spelling of [of]: `RecurrenceFrequency("x")`. */
        operator fun invoke(value: String): RecurrenceFrequency = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<RecurrenceFrequency> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.RecurrenceFrequency", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: RecurrenceFrequency) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): RecurrenceFrequency = of(decoder.decodeString())
    }
}
