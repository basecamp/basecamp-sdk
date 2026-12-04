package com.basecamp.sdk

import java.time.LocalDate
import java.time.temporal.ChronoUnit
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.time.Instant
import kotlin.time.toJavaInstant
import kotlin.time.toKotlinInstant

/** The JVM bridges to java.time: what a java.time app needs from the SDK's date types. */
class CalendarDateJvmTest {

    @Test
    fun calendarDateToJavaLocalDateAndBack() {
        for (wire in listOf("2024-02-29", "0000-01-01", "0999-12-31", "1970-01-01", "9999-12-31")) {
            val d = CalendarDate.parse(wire)
            val j = d.toJavaLocalDate()
            assertEquals(LocalDate.parse(wire), j)
            assertEquals(d, j.toCalendarDate())
            assertEquals(wire, j.toCalendarDate().toString())
        }
    }

    @Test
    fun everyDayOfALeapCenturyMatchesJavaTime() {
        // Leap-year and month-length rules, checked against java.time itself.
        var j = LocalDate.of(1999, 12, 1)
        val end = LocalDate.of(2101, 3, 1)
        var previous: CalendarDate? = null
        while (j <= end) {
            val d = j.toCalendarDate()
            assertEquals(j.toString(), d.toString())
            assertEquals(d, CalendarDate.parse(j.toString()))
            assertEquals(j, d.toJavaLocalDate())
            previous?.let { assertEquals(-1, it.compareTo(d)) }
            previous = d
            j = j.plus(1, ChronoUnit.DAYS)
        }
    }

    @Test
    fun javaLocalDateOutsideFourDigitYearsIsRefused() {
        assertFailsWith<IllegalArgumentException> { LocalDate.of(10000, 1, 1).toCalendarDate() }
        assertFailsWith<IllegalArgumentException> { LocalDate.of(-1, 12, 31).toCalendarDate() }
        assertFailsWith<IllegalArgumentException> { LocalDate.MIN.toCalendarDate() }
    }

    @Test
    fun stdlibInstantConvertsToJavaTimeWithoutOptIn() {
        // No @OptIn here on purpose: these are stable in the stdlib since Kotlin
        // 2.3, so a java.time app needs no kotlinx-datetime and no opt-in.
        val k = Instant.parse("2022-10-28T08:23:58.169Z")
        val j = java.time.Instant.parse("2022-10-28T08:23:58.169Z")
        assertEquals(j, k.toJavaInstant())
        assertEquals(k, j.toKotlinInstant())
        assertEquals(k, k.toJavaInstant().toKotlinInstant())
        // Millisecond precision survives both ways.
        assertEquals(169_000_000, k.toJavaInstant().nano)
        assertEquals(1666945438169L, k.toJavaInstant().toKotlinInstant().toEpochMilliseconds())
        // An offset-spelled instant is the same moment once converted.
        val offset = Instant.parse("2022-10-28T13:53:58.169+05:30")
        assertEquals(j, offset.toJavaInstant())
        assertEquals(java.time.OffsetDateTime.parse("2022-10-28T13:53:58.169+05:30").toInstant().toKotlinInstant(), offset)
        // The offset is gone once converted: only the moment remains.
        val todoTime = java.time.Instant.parse("2022-10-28T02:53:58.169Z")
        assertEquals(todoTime, Instant.parse("2022-10-28T08:23:58.169+05:30").toJavaInstant())
    }
}
