package com.basecamp.sdk

import com.basecamp.sdk.generated.models.Project
import kotlinx.serialization.SerializationException
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** SPEC.md §10, Date/Time Fields: the SDK's own calendar date. */
class CalendarDateTest {

    private val plain = Json

    @Test
    fun parseAndFormatRoundTrip() {
        for (wire in listOf("2024-02-29", "2000-02-29", "1900-02-28", "0000-01-01", "0999-12-31", "9999-12-31", "2024-01-01", "2024-10-05")) {
            val d = CalendarDate.parse(wire)
            assertEquals(wire, d.toString())
            assertEquals(d, CalendarDate.parseOrNull(wire))
        }
        val d = CalendarDate.parse("0999-03-07")
        assertEquals(999, d.year)
        assertEquals(3, d.month)
        assertEquals(7, d.day)
        assertEquals("0005-01-09", CalendarDate(5, 1, 9).toString())
    }

    @Test
    fun invalidSpellingsAndDaysAreRefused() {
        val bad = listOf(
            "2023-02-29", // not a leap year
            "1900-02-29", // century, not a leap year
            "2024-02-30", "2024-04-31", "2024-13-01", "2024-00-10", "2024-01-00",
            "2024-2-1", "2024-02-1", "24-02-01", // not zero-padded
            "10000-01-01", "+2024-01-01", "-001-01-01", // year outside four digits
            "2024-02-29T00:00:00Z", "2024-02-29 ", " 2024-02-29", "2024-02-29\n", "2024-02-29x", // trailing/leading junk
            "2024/02/29", "20240229", "2024-02-2a", "２０２４-02-29", "٢٠٢٤-02-29", // not ASCII YYYY-MM-DD
            "",
        )
        for (wire in bad) {
            assertNull(CalendarDate.parseOrNull(wire), wire)
            assertFailsWith<IllegalArgumentException>(wire) { CalendarDate.parse(wire) }
        }
        assertFailsWith<IllegalArgumentException> { CalendarDate(2023, 2, 29) }
        assertFailsWith<IllegalArgumentException> { CalendarDate(10000, 1, 1) }
        assertFailsWith<IllegalArgumentException> { CalendarDate(-1, 1, 1) }
        assertFailsWith<IllegalArgumentException> { CalendarDate(2024, 0, 1) }
        assertFailsWith<IllegalArgumentException> { CalendarDate(2024, 1, 32) }
    }

    @Test
    fun comparesAsTheCalendarDoes() {
        val ordered = listOf("0000-01-01", "0999-12-31", "2023-12-31", "2024-01-01", "2024-01-31", "2024-02-01", "2024-02-29", "2024-12-31", "9999-12-31")
            .map(CalendarDate::parse)
        assertEquals(ordered, ordered.reversed().sorted())
        for ((a, b) in ordered.zipWithNext()) {
            assertTrue(a < b, "$a < $b")
            assertTrue(b > a, "$b > $a")
            assertNotEquals(a, b)
        }
        assertEquals(0, CalendarDate(2024, 2, 29).compareTo(CalendarDate.parse("2024-02-29")))
        assertEquals(CalendarDate(2024, 2, 29), CalendarDate.parse("2024-02-29"))
        assertEquals(CalendarDate(2024, 2, 29).hashCode(), CalendarDate.parse("2024-02-29").hashCode())
        assertEquals(setOf(CalendarDate(2024, 2, 29)), setOf(CalendarDate.parse("2024-02-29"), CalendarDate(2024, 2, 29)))
    }

    @Test
    fun serializesAsTheSameStringItRead() {
        val wire = """["2024-02-29","0999-01-01","9999-12-31"]"""
        val dates = plain.decodeFromString(ListSerializer(CalendarDate.serializer()), wire)
        assertEquals(listOf(CalendarDate(2024, 2, 29), CalendarDate(999, 1, 1), CalendarDate(9999, 12, 31)), dates)
        assertEquals(wire, plain.encodeToString(ListSerializer(CalendarDate.serializer()), dates))
    }

    @Test
    fun serializerFailsOnAnythingButAFullDate() {
        for (wire in listOf("\"2023-02-29\"", "\"2024-2-1\"", "\"10000-01-01\"", "\"2024-02-29T00:00:00Z\"", "\"2024-02-29 \"", "\"\"")) {
            val e = assertFailsWith<SerializationException>(wire) { plain.decodeFromString(CalendarDate.serializer(), wire) }
            assertTrue("YYYY-MM-DD" in e.message.orEmpty(), e.message)
        }
        // Not a string at all.
        assertFailsWith<SerializationException> { plain.decodeFromString(CalendarDate.serializer(), "20240229") }
    }

    @Test
    fun aModelFieldDecodesThroughTheTypesOwnSerializer() {
        fun json(startDate: String) = """{"id":1,"status":"active","created_at":"2022-10-28T08:23:58Z","updated_at":"2022-10-28T08:23:58Z",
            "name":"P","url":"u","app_url":"a","people":{"team":{"count":0,"sample":[]}},"start_date":"$startDate"}"""
        val consumers = Json { ignoreUnknownKeys = true }
        // The same document with a real day decodes, so the failure below is the date's.
        assertEquals(CalendarDate(2024, 2, 29), consumers.decodeFromString(Project.serializer(), json("2024-02-29")).startDate)
        val e = assertFailsWith<SerializationException> { consumers.decodeFromString(Project.serializer(), json("2023-02-29")) }
        assertTrue("2023-02-29" in e.message.orEmpty(), e.message)
    }
}
