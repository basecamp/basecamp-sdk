package com.basecamp.sdk

import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.time.Instant

/**
 * Schedule entry bounds: a date for an all-day entry, an instant otherwise
 * (SPEC.md §10). The wire string is kept and written back as read, because a
 * composite sends it to BC3 again and BC3 reads a timestamp in the account's
 * time zone.
 */
class FlexibleTimeTest {
    @Serializable
    private data class Holder(val at: FlexibleTime)

    private fun decode(text: String): FlexibleTime = Json.decodeFromString<Holder>("""{"at":"$text"}""").at

    @Test
    fun dateDecodesAsACalendarDayAndReencodesExactly() {
        val bound = decode("2026-06-08")
        assertEquals(FlexibleTime.Date(CalendarDate(2026, 6, 8)), bound)
        assertNull(bound.instant)
        assertEquals("""{"at":"2026-06-08"}""", Json.encodeToString(Holder.serializer(), Holder(bound)))
    }

    @Test
    fun dateTimeDecodesAsAnInstantAndReencodesItsOwnSpelling() {
        for (text in listOf("2026-06-05T06:00:00Z", "2026-06-05T06:00:00.000Z", "2026-06-05T08:00:00+02:00")) {
            val bound = decode(text)
            assertIs<FlexibleTime.DateTime>(bound, text)
            assertEquals(Instant.fromEpochSeconds(1_780_639_200), bound.instant, text)
            assertNull(bound.date, text)
            assertEquals("""{"at":"$text"}""", Json.encodeToString(Holder.serializer(), Holder(bound)), text)
        }
    }

    @Test
    fun neitherFormIsADecodeError() {
        for (text in listOf(
                "", "next tuesday", "2026-02-30", "2026-06-05 06:00", "2026-06-05T06:00:00",
                "2026-06-05T08:00+02:00", "2026-06-05T08:00:00+02:00:30", "2026-06-05T08:00:00+0200",
            )
        ) {
            assertFailsWith<SerializationException>(text) { decode(text) }
            assertNull(FlexibleTime.parseOrNull(text), text)
        }
    }

    @Test
    fun equalityIsValueAndSpelling() {
        assertEquals(decode("2026-06-05T06:00:00Z"), FlexibleTime.DateTime(Instant.fromEpochSeconds(1_780_639_200)))
        // The same instant, spelled two ways, is two wire values.
        assertNotEquals(decode("2026-06-05T06:00:00Z"), decode("2026-06-05T08:00:00+02:00"))
    }
}
