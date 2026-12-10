package com.basecamp.sdk

import java.time.LocalDate
import java.time.ZoneId
import kotlin.time.Instant
import kotlin.time.toJavaInstant
import kotlin.time.toKotlinInstant

// Region ids only: ZoneId.of also takes offsets and prefixed offsets
// ("+02:00", "UTC+01:00"), which are not IANA zone names, so a name is
// resolved only when the zone database lists it.
internal actual fun calendarZoneOrNull(id: String): CalendarZone? =
    if (id in ZoneId.getAvailableZoneIds()) JavaCalendarZone(ZoneId.of(id)) else null

private class JavaCalendarZone(private val zone: ZoneId) : CalendarZone {
    override fun dateOf(instant: Instant): CalendarDate {
        val local = instant.toJavaInstant().atZone(zone).toLocalDate()
        return CalendarDate(local.year, local.monthValue, local.dayOfMonth)
    }

    // LocalDate.atStartOfDay(ZoneId) answers the first valid time after a gap
    // at midnight, not midnight shifted by the gap's length.
    override fun startOf(day: CalendarDate): Instant =
        LocalDate.of(day.year, day.month, day.day).atStartOfDay(zone).toInstant().toKotlinInstant()
}
