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

/**
 * A calendar day as the API sends it: an RFC 3339 full-date (`2024-02-29`),
 * the OpenAPI `format: date` (SPEC.md §10, Date/Time Fields).
 *
 * Not an instant. A due date has no time and no zone, so it is never an
 * instant at some midnight: `2024-02-29` stays the 29th whatever zone decodes
 * it, and encodes back as the identical `2024-02-29`, which is what lets the
 * merge-safe composites resend a date they read without rewriting it.
 *
 * The SDK owns this type rather than exposing a library's, so the SDK brings
 * no date library to your app. Mirrors Swift's `CalendarDate`.
 *
 * On the JVM, both wire date types convert to `java.time`:
 * - a `format: date` field (this type): `date.toJavaLocalDate()`, and back
 *   with `localDate.toCalendarDate()` (`com.basecamp.sdk`; from Java,
 *   `CalendarDates.toJavaLocalDate(date)`);
 * - a `format: date-time` field (`kotlin.time.Instant`, the stdlib's):
 *   `instant.toJavaInstant()`, and back with `javaInstant.toKotlinInstant()`
 *   (`kotlin.time`, stable since Kotlin 2.3, no opt-in).
 *
 * Decoding is the type's own job ([CalendarDateSerializer] is its default
 * serializer), so any [kotlinx.serialization.json.Json], yours included,
 * decodes it the same way.
 *
 * @property year 0..9999, proleptic Gregorian.
 * @property month 1..12.
 * @property day 1..31, valid for the month and year.
 * @throws IllegalArgumentException when there is no such day (`2023-02-29`)
 *   or the year is outside 0..9999.
 */
@Serializable(with = CalendarDateSerializer::class)
class CalendarDate(val year: Int, val month: Int, val day: Int) : Comparable<CalendarDate> {

    init {
        require(isValid(year, month, day)) {
            "No such calendar date: year=$year, month=$month, day=$day (years 0..9999, proleptic Gregorian)"
        }
    }

    /** `YYYY-MM-DD`, zero-padded: the wire spelling. */
    override fun toString(): String = pad(year, 4) + "-" + pad(month, 2) + "-" + pad(day, 2)

    override fun compareTo(other: CalendarDate): Int = packed.compareTo(other.packed)

    override fun equals(other: Any?): Boolean = other is CalendarDate && packed == other.packed

    override fun hashCode(): Int = packed

    // Orders exactly as (year, month, day) does: month < 100 and day < 100.
    private val packed: Int get() = year * 10_000 + month * 100 + day

    companion object {
        /**
         * Parses exactly `YYYY-MM-DD`, the only spelling the API sends and the
         * only one whose re-encoding is byte-identical.
         *
         * @throws IllegalArgumentException for anything else: a timestamp,
         *   `2024-2-1`, a five-digit year, trailing text, or a day that does
         *   not exist.
         */
        @JvmStatic
        fun parse(text: String): CalendarDate =
            parseOrNull(text) ?: throw IllegalArgumentException("Expected an RFC 3339 full-date (YYYY-MM-DD), got \"$text\"")

        /** [parse], or null where it would throw. */
        @JvmStatic
        fun parseOrNull(text: String): CalendarDate? {
            if (text.length != 10 || text[4] != '-' || text[7] != '-') return null
            val year = digits(text, 0, 4)
            val month = digits(text, 5, 2)
            val day = digits(text, 8, 2)
            return if (year >= 0 && month >= 0 && day >= 0 && isValid(year, month, day)) CalendarDate(year, month, day) else null
        }

        private fun isValid(year: Int, month: Int, day: Int): Boolean =
            year in 0..9999 && month in 1..12 && day >= 1 && day <= daysInMonth(year, month)

        private fun daysInMonth(year: Int, month: Int): Int = when (month) {
            2 -> if (year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)) 29 else 28
            4, 6, 9, 11 -> 30
            else -> 31
        }

        // ASCII digits only: Char.isDigit() would also take '٣' and friends.
        private fun digits(text: String, start: Int, count: Int): Int {
            var value = 0
            for (i in start until start + count) {
                val c = text[i]
                if (c !in '0'..'9') return -1
                value = value * 10 + (c - '0')
            }
            return value
        }

        private fun pad(value: Int, width: Int): String = value.toString().padStart(width, '0')
    }
}

/**
 * The default serializer of [CalendarDate]: a JSON string, exactly
 * `YYYY-MM-DD` both ways. Anything else fails the decode.
 */
object CalendarDateSerializer : KSerializer<CalendarDate> {
    override val descriptor: SerialDescriptor =
        PrimitiveSerialDescriptor("com.basecamp.sdk.CalendarDate", PrimitiveKind.STRING)

    override fun deserialize(decoder: Decoder): CalendarDate {
        val text = decoder.decodeString()
        return CalendarDate.parseOrNull(text)
            ?: throw SerializationException("Expected an RFC 3339 full-date (YYYY-MM-DD), got \"$text\"")
    }

    override fun serialize(encoder: Encoder, value: CalendarDate) {
        encoder.encodeString(value.toString())
    }
}
