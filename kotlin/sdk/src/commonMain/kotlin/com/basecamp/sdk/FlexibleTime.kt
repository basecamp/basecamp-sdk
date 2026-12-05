package com.basecamp.sdk

import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlin.jvm.JvmStatic
import kotlin.time.Instant

/**
 * A schedule entry bound (`starts_at`, `ends_at`), which the API writes as a
 * calendar date for an all-day entry and as an instant otherwise: the
 * OpenAPI's `x-basecamp-date-or-date-time` (SPEC.md §10, Date/Time Fields).
 *
 * A [Date] or a [DateTime]. Each keeps [wireValue], the string as the API wrote
 * it, and encoding writes that back byte for byte: a model read and written
 * back (a cache, a merge-safe composite's read-modify-write) sends the bound it
 * read, never a re-spelling, and a date never becomes a midnight instant. BC3
 * reads an instant in the account's time zone, so an all-day bound sent back
 * as a timestamp would land on another day west of UTC (#633).
 *
 * A date names a whole day on the account's calendar, not an instant: an
 * all-day entry runs from the start of its `starts_at` day to the end of its
 * `ends_at` day, inclusive (a one-day entry has the same date in both). On the
 * JVM, `instant(zone)` places either form on a timeline: the instant itself,
 * or the start of the day in `zone`.
 *
 * Mirrors Swift's `FlexibleTime`. Decoding is the type's own job
 * ([FlexibleTimeSerializer] is its default serializer): a string that is
 * neither an RFC 3339 full-date nor an RFC 3339 date-time fails the decode.
 */
@Serializable(with = FlexibleTimeSerializer::class)
sealed class FlexibleTime {
    /** The bound as the API wrote it, which encoding writes back unchanged. */
    abstract val wireValue: String

    /** The calendar day, when the bound is a [Date]. */
    val date: CalendarDate? get() = (this as? Date)?.day

    /** The instant, when the bound is a [DateTime]. */
    val instant: Instant? get() = (this as? DateTime)?.at

    /** The wire spelling. */
    override fun toString(): String = wireValue

    /** A calendar day (`2026-06-01`): an all-day entry's bound. */
    class Date(val day: CalendarDate) : FlexibleTime() {
        override val wireValue: String get() = day.toString()

        override fun equals(other: Any?): Boolean = other is Date && day == other.day

        override fun hashCode(): Int = day.hashCode()
    }

    /**
     * An instant (`2026-06-01T09:00:00.000Z`): a timed entry's bound. One
     * built from an [Instant] is spelled as [Instant.toString] spells it; one
     * decoded keeps the API's spelling. Two are equal when both the instant
     * and the spelling are.
     */
    class DateTime private constructor(val at: Instant, override val wireValue: String) : FlexibleTime() {
        constructor(at: Instant) : this(at, at.toString())

        override fun equals(other: Any?): Boolean = other is DateTime && at == other.at && wireValue == other.wireValue

        override fun hashCode(): Int = 31 * at.hashCode() + wireValue.hashCode()

        internal companion object {
            fun parsed(at: Instant, wireValue: String): DateTime = DateTime(at, wireValue)
        }
    }

    companion object {
        /**
         * Parses a full-date (`YYYY-MM-DD`) or an RFC 3339 date-time, keeping
         * the string as given.
         *
         * @throws IllegalArgumentException for anything else.
         */
        @JvmStatic
        fun parse(text: String): FlexibleTime =
            parseOrNull(text)
                ?: throw IllegalArgumentException("Expected an RFC 3339 full-date (YYYY-MM-DD) or date-time, got \"$text\"")

        /** An RFC 3339 date-time's shape; the parser judges the values. */
        private val RFC3339_DATE_TIME =
            Regex("""\d{4}-\d{2}-\d{2}[Tt]\d{2}:\d{2}:\d{2}(\.\d+)?([Zz]|[+-]\d{2}:\d{2})""")

        /** [parse], or null where it would throw. */
        @JvmStatic
        fun parseOrNull(text: String): FlexibleTime? {
            CalendarDate.parseOrNull(text)?.let { return Date(it) }
            // A bare date is the only form Instant.parseOrNull could take that
            // CalendarDate did not; it refuses one, so a value is one form or neither.
            // Instant.parseOrNull also reads an offset with seconds (+02:00:30),
            // which RFC 3339 has no place for and SPEC §10 makes a decode
            // error, so the shape is checked first.
            if (!RFC3339_DATE_TIME.matches(text)) return null
            return Instant.parseOrNull(text)?.let { DateTime.parsed(it, text) }
        }
    }
}

/**
 * The default serializer of [FlexibleTime]: a JSON string, written back as
 * [FlexibleTime.wireValue]. Neither form fails the decode, as a
 * [SerializationException] (SPEC.md §6, malformed body).
 */
object FlexibleTimeSerializer : KSerializer<FlexibleTime> {
    override val descriptor: SerialDescriptor =
        PrimitiveSerialDescriptor("com.basecamp.sdk.FlexibleTime", PrimitiveKind.STRING)

    override fun deserialize(decoder: Decoder): FlexibleTime {
        val text = decoder.decodeString()
        return FlexibleTime.parseOrNull(text)
            ?: throw SerializationException("Expected an RFC 3339 full-date (YYYY-MM-DD) or date-time, got \"$text\"")
    }

    override fun serialize(encoder: Encoder, value: FlexibleTime) {
        encoder.encodeString(value.wireValue)
    }
}
